resource "google_artifact_registry_repository" "frontend_repo" {
  location      = "asia-southeast2"
  repository_id = "mdc-qios-fe-prod"
  description   = "Docker repository for MDC Qios Frontend Production"
  format        = "DOCKER"
  project       = var.project_id
}

# =====================================================================
# --- NEG & BACKEND SERVICE GREENLAKE (dikonsumsi oleh shared LB) ---
# =====================================================================

resource "google_compute_region_network_endpoint_group" "greenlake_neg_prod" {
  name                  = "greenlake-neg-prod"
  network_endpoint_type = "SERVERLESS"
  region                = var.region
  project               = var.project_id

  cloud_run {
    service = "mdc-qios-fe-prod-greenlake"
  }
}

resource "google_compute_backend_service" "greenlake_backend_prod" {
  name                  = "greenlake-backend-prod"
  protocol              = "HTTP"
  port_name             = "http"
  load_balancing_scheme = "EXTERNAL"
  project               = var.project_id

  backend {
    group = google_compute_region_network_endpoint_group.greenlake_neg_prod.id
  }
}

# =====================================================================
# --- NEG & BACKEND SERVICE BINTARO (dikonsumsi oleh shared LB) ---
# =====================================================================

resource "google_compute_region_network_endpoint_group" "bintaro_neg_prod" {
  name                  = "bintaro-neg-prod"
  network_endpoint_type = "SERVERLESS"
  region                = var.region
  project               = var.project_id

  cloud_run {
    service = "mdc-qios-fe-prod-bintaro"
  }
}

resource "google_compute_backend_service" "bintaro_backend_prod" {
  name                  = "bintaro-backend-prod"
  protocol              = "HTTP"
  port_name             = "http"
  load_balancing_scheme = "EXTERNAL"
  project               = var.project_id

  backend {
    group = google_compute_region_network_endpoint_group.bintaro_neg_prod.id
  }
}
