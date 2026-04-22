# =====================================================================
# --- BUCKET STORAGE UNTUK ASSETS DIRECTUS ---
# =====================================================================

resource "google_storage_bucket" "directus_storage" {
  name          = "directus-stg-pos"
  location      = "ASIA-SOUTHEAST2"
  project       = var.project_id
  force_destroy = false

  public_access_prevention    = "enforced"
  uniform_bucket_level_access = true
}

resource "google_storage_bucket_iam_member" "directus_bucket_access" {
  bucket = google_storage_bucket.directus_storage.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.vm_staging_sa.email}"
}

# =====================================================================
# --- CLOUD RUN SERVICE (DIRECTUS) ---
# =====================================================================

resource "google_cloud_run_v2_service" "directus" {
  name     = "directus-staging"
  location = "asia-southeast2"
  project  = var.project_id

  template {
    service_account = google_service_account.vm_staging_sa.email

    vpc_access {
      network_interfaces {
        network    = "main-vpc"
        subnetwork = "main-subnet"
      }
      egress = "PRIVATE_RANGES_ONLY"
    }

    containers {
      image = "directus/directus:11.17.3"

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

      dynamic "env" {
        for_each = var.directus_env_vars
        content {
          name  = env.key
          value = env.value
        }
      }

      env {
        name  = "STORAGE_GCS_BUCKET"
        value = google_storage_bucket.directus_storage.name
      }

      startup_probe {
        initial_delay_seconds = 20
        timeout_seconds       = 2
        period_seconds        = 10
        failure_threshold     = 6
        http_get {
          path = "/server/health"
          port = 8055
        }
      }

      liveness_probe {
        initial_delay_seconds = 30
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
    ignore_changes = [client, client_version, template[0].containers[0].image]
  }
}

resource "google_cloud_run_service_iam_member" "directus_public" {
  location = google_cloud_run_v2_service.directus.location
  project  = google_cloud_run_v2_service.directus.project
  service  = google_cloud_run_v2_service.directus.name
  role     = "roles/run.invoker"
  member   = "allUsers"
}

# =====================================================================
# --- NEG & BACKEND SERVICE (dikonsumsi oleh shared LB) ---
# =====================================================================

resource "google_compute_region_network_endpoint_group" "directus_neg" {
  name                  = "directus-neg-stg"
  network_endpoint_type = "SERVERLESS"
  region                = var.region
  project               = var.project_id

  cloud_run {
    service = google_cloud_run_v2_service.directus.name
  }
}

resource "google_compute_backend_service" "directus_backend" {
  name                  = "directus-backend-stg"
  protocol              = "HTTP"
  port_name             = "http"
  load_balancing_scheme = "EXTERNAL"
  project               = var.project_id

  backend {
    group = google_compute_region_network_endpoint_group.directus_neg.id
  }
}

# =====================================================================
# --- OUTPUTS ---
# =====================================================================

output "directus_url" {
  value       = google_cloud_run_v2_service.directus.uri
  description = "URL asli Cloud Run Directus Staging"
}

output "directus_bucket_name" {
  value       = google_storage_bucket.directus_storage.name
  description = "Nama bucket storage Directus Staging"
}
