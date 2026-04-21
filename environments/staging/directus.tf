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

      # --- OTOMATIS GENERATE ENV DARI TFVARS ---
      dynamic "env" {
        for_each = var.directus_env_vars
        content {
          name  = env.key
          value = env.value
        }
      }

      # Khusus GCS Bucket dipisah karena butuh referensi resource name secara dinamis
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
    ignore_changes = [template[0].containers[0].image]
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
# --- LOAD BALANCER COMPONENTS (SHARED FOR FE & API) ---
# =====================================================================

# 1. IP PUBLIC STATIS
resource "google_compute_global_address" "directus_lb_ip" {
  name    = "directus-lb-ip-stg"
  project = var.project_id
}

# 2. SERVERLESS NEG (Directus)
resource "google_compute_region_network_endpoint_group" "directus_neg" {
  name                  = "directus-neg-stg"
  network_endpoint_type = "SERVERLESS"
  region                = "asia-southeast2"
  project               = var.project_id
  cloud_run {
    service = google_cloud_run_v2_service.directus.name
  }
}

# 3. BACKEND SERVICE (Directus)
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

# 4. SERVERLESS NEG (Frontend)
resource "google_compute_region_network_endpoint_group" "frontend_neg" {
  name                  = "frontend-neg-stg"
  network_endpoint_type = "SERVERLESS"
  region                = "asia-southeast2"
  project               = var.project_id
  cloud_run {
    service = google_cloud_run_v2_service.frontend.name
  }
}

# 5. BACKEND SERVICE (Frontend)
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

# 6. URL MAP (Host-Based Routing)
resource "google_compute_url_map" "directus_url_map" {
  name            = "directus-url-map-stg"
  project         = var.project_id
  default_service = google_compute_backend_service.frontend_backend.id

  # Trafik untuk Domain Directus
  host_rule {
    hosts        = ["pos-os-stg-v2.north-star.app"]
    path_matcher = "directus-matcher"
  }

  # Trafik untuk Domain Frontend
  host_rule {
    hosts        = ["mdc-stg.north-star.app"]
    path_matcher = "frontend-matcher"
  }

  path_matcher {
    name            = "directus-matcher"
    default_service = google_compute_backend_service.directus_backend.id
  }

  path_matcher {
    name            = "frontend-matcher"
    default_service = google_compute_backend_service.frontend_backend.id
  }
}

# 7. DUMMY SSL (Untuk Pancingan LB)
resource "google_compute_ssl_certificate" "directus_custom_ssl" {
  name        = "directus-custom-ssl-stg-v2"
  project     = var.project_id
  description = "Sertifikat dummy, bakal ditimpa Ansible Let's Encrypt"
  private_key = file("${path.module}/../../ansible/dummy.key")
  certificate = file("${path.module}/../../ansible/dummy.crt")

  lifecycle {
    create_before_destroy = true
  }
}

# 8. TARGET HTTPS PROXY
resource "google_compute_target_https_proxy" "directus_https_proxy" {
  name             = "directus-https-proxy-stg"
  project          = var.project_id
  url_map          = google_compute_url_map.directus_url_map.id
  ssl_certificates = [google_compute_ssl_certificate.directus_custom_ssl.id]

  lifecycle {
    ignore_changes = [ssl_certificates]
  }
}

# 9. FORWARDING RULE HTTPS (Port 443)
resource "google_compute_global_forwarding_rule" "directus_https_rule" {
  name                  = "directus-https-rule-stg"
  project               = var.project_id
  target                = google_compute_target_https_proxy.directus_https_proxy.id
  port_range            = "443"
  ip_address            = google_compute_global_address.directus_lb_ip.address
  load_balancing_scheme = "EXTERNAL"
}

# 10. URL MAP REDIRECT HTTP TO HTTPS
resource "google_compute_url_map" "http_redirect" {
  name    = "directus-http-redirect-stg"
  project = var.project_id

  default_url_redirect {
    https_redirect         = true
    redirect_response_code = "MOVED_PERMANENTLY_DEFAULT"
    strip_query            = false
  }
}

# 11. TARGET HTTP PROXY
resource "google_compute_target_http_proxy" "http_proxy" {
  name    = "directus-http-proxy-stg"
  project = var.project_id
  url_map = google_compute_url_map.http_redirect.id
}

# 12. FORWARDING RULE HTTP (Port 80)
resource "google_compute_global_forwarding_rule" "http_rule" {
  name                  = "directus-http-rule-stg"
  project               = var.project_id
  target                = google_compute_target_http_proxy.http_proxy.id
  port_range            = "80"
  ip_address            = google_compute_global_address.directus_lb_ip.address
  load_balancing_scheme = "EXTERNAL"
}

# =====================================================================
# --- OUTPUTS ---
# =====================================================================

output "directus_lb_public_ip" {
  value       = google_compute_global_address.directus_lb_ip.address
  description = "A-Record Cloudflare untuk kedua domain harus nembak ke sini"
}

output "directus_url" {
  value = google_cloud_run_v2_service.directus.uri
}

output "directus_bucket_name" {
  value = google_storage_bucket.directus_storage.name
}