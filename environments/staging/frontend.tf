# =====================================================================
# --- ARTIFACT REGISTRY ---
# =====================================================================

resource "google_artifact_registry_repository" "frontend_repo" {
  location      = "asia-southeast2"
  repository_id = "mdc-qios-fe-stg"
  description   = "Docker repository for MDC Qios Frontend Staging"
  format        = "DOCKER"
  project       = var.project_id
}

# =====================================================================
# --- CLOUD RUN SERVICE (FRONTEND) ---
# =====================================================================

resource "google_cloud_run_v2_service" "frontend" {
  name     = "mdc-qios-fe-stg"
  location = "asia-southeast2"
  project  = var.project_id

  template {
    service_account = google_service_account.vm_staging_sa.email

    containers {
      image = "us-docker.pkg.dev/cloudrun/container/hello"

      ports {
        container_port = 3000
      }

      resources {
        limits = {
          cpu    = "1000m"
          memory = "1Gi"
        }
      }
    }
  }

  lifecycle {
    ignore_changes = [
      client,
      client_version,
      template[0].labels,
      template[0].containers[0].image,
      template[0].containers[0].env,
    ]
  }
}

resource "google_cloud_run_service_iam_member" "frontend_public" {
  location = google_cloud_run_v2_service.frontend.location
  project  = google_cloud_run_v2_service.frontend.project
  service  = google_cloud_run_v2_service.frontend.name
  role     = "roles/run.invoker"
  member   = "allUsers"
}

# =====================================================================
# --- NEG & BACKEND SERVICE (dikonsumsi oleh shared LB) ---
# =====================================================================

resource "google_compute_region_network_endpoint_group" "frontend_neg" {
  name                  = "frontend-neg-stg"
  network_endpoint_type = "SERVERLESS"
  region                = var.region
  project               = var.project_id

  cloud_run {
    service = google_cloud_run_v2_service.frontend.name
  }
}

resource "google_compute_backend_service" "frontend_backend" {
  name                  = "frontend-backend-stg"
  protocol              = "HTTP"
  port_name             = "http"
  load_balancing_scheme = "EXTERNAL"
  project               = var.project_id

  backend {
    group = google_compute_region_network_endpoint_group.frontend_neg.id
  }
}

# =====================================================================
# --- OUTPUTS ---
# =====================================================================

output "frontend_staging_url" {
  value       = google_cloud_run_v2_service.frontend.uri
  description = "URL asli Cloud Run Frontend Staging"
}
