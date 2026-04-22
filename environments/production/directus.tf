resource "google_compute_firewall" "allow_directus_to_db" {
  name    = "allow-directus-to-db-prod"
  network = "main-vpc"
  project = var.project_id

  allow {
    protocol = "tcp"
    ports    = ["6432"]
  }

  source_ranges = ["10.0.0.0/8"]
  target_tags   = ["postgres-db"]
}

data "google_storage_bucket" "stg_bucket" {
  name = "directus-stg-pos"
}

resource "google_storage_bucket_iam_member" "directus_bucket_access_prod" {
  bucket = data.google_storage_bucket.stg_bucket.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:sa-vm-pos-staging@${var.project_id}.iam.gserviceaccount.com"
}

resource "google_cloud_run_v2_service" "directus_prod" {
  name     = "directus-production"
  location = var.region
  project  = var.project_id

  template {
    service_account = "sa-vm-pos-staging@${var.project_id}.iam.gserviceaccount.com"

    vpc_access {
      network_interfaces {
        network    = "main-vpc"
        subnetwork = "main-subnet"
      }
      egress = "PRIVATE_RANGES_ONLY"
    }

    containers {
      image = var.directus_image

      ports {
        container_port = 8055
      }

      resources {
        limits = {
          cpu    = "1000m"
          memory = "2Gi"
        }
        startup_cpu_boost = true
      }

      # --- DATABASE CONFIG ---
      env {
        name  = "DB_CLIENT"
        value = "postgres"
      }
      env {
        name  = "DB_HOST"
        value = var.directus_db_host
      }
      env {
        name  = "DB_PORT"
        value = var.directus_db_port
      }
      env {
        name  = "DB_DATABASE"
        value = var.directus_db_database
      }
      env {
        name  = "DB_USER"
        value = var.directus_db_user
      }
      env {
        name  = "DB_PASSWORD"
        value = var.directus_db_password
      }
      env {
        name  = "DB_SSL"
        value = "false"
      }
      env {
        name  = "DB_SSL__REJECT_UNAUTHORIZED"
        value = "false"
      }
      env {
        name  = "DB_POOL_MAX"
        value = var.directus_db_pool_max
      }

      # --- AUTH SECRETS & KEYS ---
      env {
        name  = "KEY"
        value = var.directus_key
      }
      env {
        name  = "SECRET"
        value = var.directus_secret
      }
      env {
        name  = "ADMIN_EMAIL"
        value = var.directus_admin_email
      }
      env {
        name  = "ADMIN_PASSWORD"
        value = var.directus_admin_password
      }
      env {
        name  = "ADMIN_TOKEN"
        value = var.directus_admin_token
      }

      # --- URL CONFIG ---
      env {
        name  = "PUBLIC_URL"
        value = var.directus_public_url
      }

      # --- STORAGE CONFIG ---
      env {
        name  = "STORAGE_LOCATIONS"
        value = "gcs"
      }
      env {
        name  = "STORAGE_GCS_DRIVER"
        value = "gcs"
      }
      env {
        name  = "STORAGE_GCS_BUCKET"
        value = data.google_storage_bucket.stg_bucket.name
      }
      env {
        name  = "STORAGE_GCS_ROOT"
        value = var.directus_storage_gcs_root
      }
      env {
        name  = "STORAGE_GCS_HEALTHCHECK_THRESHOLD"
        value = var.directus_storage_gcs_healthcheck_threshold
      }

      # --- ADDITIONAL SETTINGS ---
      env {
        name  = "ACCEPT_TERMS"
        value = "true"
      }
      env {
        name  = "CORS_ENABLED"
        value = "true"
      }
      env {
        name  = "CORS_ORIGIN"
        value = "true"
      }

      # --- PROBES ---
      startup_probe {
        initial_delay_seconds = 60
        timeout_seconds       = 5
        period_seconds        = 10
        failure_threshold     = 10
        http_get {
          path = "/server/health"
          port = 8055
        }
      }
      liveness_probe {
        initial_delay_seconds = 60
        timeout_seconds       = 5
        period_seconds        = 20
        failure_threshold     = 3
        http_get {
          path = "/server/health"
          port = 8055
        }
      }
    }
  }

  lifecycle {
    ignore_changes = [client, client_version]
  }
}

resource "google_cloud_run_service_iam_member" "directus_public_prod" {
  location = google_cloud_run_v2_service.directus_prod.location
  project  = google_cloud_run_v2_service.directus_prod.project
  service  = google_cloud_run_v2_service.directus_prod.name
  role     = "roles/run.invoker"
  member   = "allUsers"
}

output "directus_prod_url" {
  description = "URL Production Directus"
  value       = google_cloud_run_v2_service.directus_prod.uri
}

# =====================================================================
# --- NEG & BACKEND SERVICE (dikonsumsi oleh shared LB) ---
# =====================================================================

resource "google_compute_region_network_endpoint_group" "directus_neg_prod" {
  name                  = "directus-neg-prod"
  network_endpoint_type = "SERVERLESS"
  region                = var.region
  project               = var.project_id

  cloud_run {
    service = google_cloud_run_v2_service.directus_prod.name
  }
}

resource "google_compute_backend_service" "directus_backend_prod" {
  name                  = "directus-backend-prod"
  protocol              = "HTTP"
  port_name             = "http"
  load_balancing_scheme = "EXTERNAL"
  project               = var.project_id

  backend {
    group = google_compute_region_network_endpoint_group.directus_neg_prod.id
  }
}
