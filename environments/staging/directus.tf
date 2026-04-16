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

      # --- DATABASE CONFIG (Nembak ke VM Staging) ---
      env {
        name  = "DB_CLIENT"
        value = "postgres"
      }
      env {
        name  = "DB_HOST"
        value = "10.0.0.2"
      }
      env {
        name  = "DB_PORT"
        value = "5432"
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

      # --- DIRECTUS AUTH SECRETS ---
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

      # --- STORAGE CONFIG (GCS Otomatis) ---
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
        value = google_storage_bucket.directus_storage.name
      }
      env {
        name  = "STORAGE_GCS_ROOT"
        value = "cms/assets"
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
      env {
        name  = "MARKETPLACE_TRUST"
        value = "all"
      }
      env {
        name  = "EXTENSIONS_LOCATION"
        value = "gcs"
      }
      env {
        name  = "PRESSURE_LIMITER_ENABLED"
        value = "false"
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
}

resource "google_cloud_run_service_iam_member" "directus_public" {
  location = google_cloud_run_v2_service.directus.location
  project  = google_cloud_run_v2_service.directus.project
  service  = google_cloud_run_v2_service.directus.name
  role     = "roles/run.invoker"
  member   = "allUsers"
}

output "directus_url" {
  description = "URL bawaan untuk mengakses Directus Staging"
  value       = google_cloud_run_v2_service.directus.uri
}

output "directus_bucket_name" {
  value       = google_storage_bucket.directus_storage.name
}

# =====================================================================
# --- LOAD BALANCER & SSL CONFIGURATION ---
# =====================================================================

# 1. IP PUBLIC
resource "google_compute_global_address" "directus_lb_ip" {
  name    = "directus-lb-ip-stg"
  project = var.project_id
}

# 2. SERVERLESS NEG
resource "google_compute_region_network_endpoint_group" "directus_neg" {
  name                  = "directus-neg-stg"
  network_endpoint_type = "SERVERLESS"
  region                = "asia-southeast2"
  project               = var.project_id

  cloud_run {
    service = google_cloud_run_v2_service.directus.name
  }
}

# 3. BACKEND SERVICE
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

# 4. URL MAP UNTUK HTTPS (Routing Utama)
resource "google_compute_url_map" "directus_url_map" {
  name            = "directus-url-map-stg"
  project         = var.project_id
  default_service = google_compute_backend_service.directus_backend.id
}

# 5. GOOGLE MANAGED SSL CERTIFICATE
resource "google_compute_managed_ssl_certificate" "directus_ssl" {
  name    = "directus-ssl-stg"
  project = var.project_id

  managed {
    domains = ["api-stg.pos-mdc.com"]
  }
}

# 6. TARGET HTTPS PROXY (Untuk Port 443)
resource "google_compute_target_https_proxy" "directus_https_proxy" {
  name             = "directus-https-proxy-stg"
  project          = var.project_id
  url_map          = google_compute_url_map.directus_url_map.id
  ssl_certificates = [google_compute_managed_ssl_certificate.directus_ssl.id]
}

# 7. FORWARDING RULE HTTPS (Pintu Masuk Utama Port 443)
resource "google_compute_global_forwarding_rule" "directus_https_rule" {
  name                  = "directus-https-rule-stg"
  project               = var.project_id
  target                = google_compute_target_https_proxy.directus_https_proxy.id
  port_range            = "443"
  ip_address            = google_compute_global_address.directus_lb_ip.address
  load_balancing_scheme = "EXTERNAL"
}

# =====================================================================
# --- HTTP TO HTTPS REDIRECT CONFIGURATION ---
# =====================================================================

# 8. URL MAP UNTUK REDIRECT HTTP
resource "google_compute_url_map" "http_redirect" {
  name    = "directus-http-redirect-stg"
  project = var.project_id

  default_url_redirect {
    https_redirect         = true
    redirect_response_code = "MOVED_PERMANENTLY_DEFAULT"
    strip_query            = false
  }
}

# 9. TARGET HTTP PROXY (Untuk Port 80)
resource "google_compute_target_http_proxy" "http_proxy" {
  name    = "directus-http-proxy-stg"
  project = var.project_id
  url_map = google_compute_url_map.http_redirect.id
}

# 10. FORWARDING RULE HTTP (Pintu Masuk Port 80, diarahkan ke Redirect URL Map)
resource "google_compute_global_forwarding_rule" "http_rule" {
  name                  = "directus-http-rule-stg"
  project               = var.project_id
  target                = google_compute_target_http_proxy.http_proxy.id
  port_range            = "80"
  # Menggunakan IP Public yang sama dengan HTTPS
  ip_address            = google_compute_global_address.directus_lb_ip.address
  load_balancing_scheme = "EXTERNAL"
}

# =====================================================================
# --- OUTPUTS ---
# =====================================================================

output "directus_lb_public_ip" {
  value       = google_compute_global_address.directus_lb_ip.address
  description = "Arahin A-Record domain staging (api-stg.pos-mdc.com) lu ke IP ini"
}