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
  location = "asia-southeast2"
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
      image = "directus/directus:11.13.4"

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
        value = "10.0.0.4"
      }
      env {
        name  = "DB_PORT"
        value = "6432"
      }
      env {
        name  = "DB_DATABASE"
        value = "mganik_directus_db"
      }
      env {
        name  = "DB_USER"
        value = "mganik_directus_usr"
      }
      env {
        name  = "DB_PASSWORD"
        value = "jnzndSMYdPFWLQEJu4Uwp3np"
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
        value = "5"
      }

      # --- AUTH SECRETS & KEYS ---
      env {
        name  = "KEY"
        value = "dG2SQZpRBdfqMLDBjJQZTMcByrgckQIp"
      }
      env {
        name  = "SECRET"
        value = "dG2SQZpRBdfqMLDBjJQZTMcByrgckQIp"
      }
      env {
        name  = "ADMIN_EMAIL"
        value = "tech.support@mganikgroup.com"
      }
      env {
        name  = "ADMIN_PASSWORD"
        value = "Mg@nik!234"
      }
      env {
        name  = "ADMIN_TOKEN"
        value = "mr4IEt3mCjvpbsb4uUTZpDHV95EBFS7DLk8YAFQBp2XSqcQLChcJ6sU44QJG75Jg"
      }

      # --- URL CONFIG ---
      env {
        name  = "PUBLIC_URL"
        value = "https://pos-os.north-star.app"
      }

      # --- STORAGE CONFIG (MENGGUNAKAN BUCKET STAGING) ---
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
        value = "cms/assets" 
      }
      env {
        name  = "STORAGE_GCS_HEALTHCHECK_THRESHOLD"
        value = "750"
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