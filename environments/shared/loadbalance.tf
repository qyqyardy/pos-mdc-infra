# =====================================================================
# --- DATA SOURCES (lookup backend dari staging & production state) ---
# =====================================================================

# --- Staging ---
data "google_compute_backend_service" "directus_stg" {
  name    = "directus-backend-stg"
  project = var.project_id
}

data "google_compute_backend_service" "frontend_stg" {
  name    = "frontend-backend-stg"
  project = var.project_id
}

# --- Production ---
data "google_compute_backend_service" "directus_prod" {
  name    = "directus-backend-prod"
  project = var.project_id
}

data "google_compute_backend_service" "greenlake_prod" {
  name    = "greenlake-backend-prod"
  project = var.project_id
}

data "google_compute_backend_service" "bintaro_prod" {
  name    = "bintaro-backend-prod"
  project = var.project_id
}

# =====================================================================
# --- 1. GLOBAL IP ---
# =====================================================================

resource "google_compute_global_address" "shared_lb_ip" {
  name    = "shared-lb-ip"
  project = var.project_id
}

# =====================================================================
# --- 2. SSL CERTIFICATES (dummy, dirotasi oleh ansible) ---
# =====================================================================

resource "google_compute_ssl_certificate" "ssl_stg" {
  name        = "ssl-stg-dummy"
  project     = var.project_id
  description = "Dummy cert staging, dirotasi oleh Ansible Let's Encrypt"
  private_key = file("${path.module}/dummy/dummy.key")
  certificate = file("${path.module}/dummy/dummy.crt")

  lifecycle {
    create_before_destroy = true
  }
}

resource "google_compute_ssl_certificate" "ssl_prod" {
  name        = "ssl-prod-dummy"
  project     = var.project_id
  description = "Dummy cert production, dirotasi oleh Ansible Let's Encrypt"
  private_key = file("${path.module}/dummy/dummy.key")
  certificate = file("${path.module}/dummy/dummy.crt")

  lifecycle {
    create_before_destroy = true
  }
}

# =====================================================================
# --- 3. URL MAP (host-based routing semua domain) ---
# =====================================================================

resource "google_compute_url_map" "shared_url_map" {
  name            = "shared-url-map"
  project         = var.project_id

  # Default fallback ke frontend staging
  default_service = data.google_compute_backend_service.frontend_stg.id

  # --- Staging ---
  host_rule {
    hosts        = ["pos-os-stg-v2.north-star.app"]
    path_matcher = "directus-stg"
  }

  host_rule {
    hosts        = ["mdc-stg.north-star.app"]
    path_matcher = "frontend-stg"
  }

  # --- Production ---
  host_rule {
    hosts        = ["pos-os-v2.north-star.app"]
    path_matcher = "directus-prod"
  }

  host_rule {
    hosts        = ["mdc-green-lake-city-v2.north-star.app"]
    path_matcher = "greenlake-prod"
  }

  host_rule {
    hosts        = ["mdc-bintaro-v2.north-star.app"]
    path_matcher = "bintaro-prod"
  }

  path_matcher {
    name            = "directus-stg"
    default_service = data.google_compute_backend_service.directus_stg.id
  }

  path_matcher {
    name            = "frontend-stg"
    default_service = data.google_compute_backend_service.frontend_stg.id
  }

  path_matcher {
    name            = "directus-prod"
    default_service = data.google_compute_backend_service.directus_prod.id
  }

  path_matcher {
    name            = "greenlake-prod"
    default_service = data.google_compute_backend_service.greenlake_prod.id
  }

  path_matcher {
    name            = "bintaro-prod"
    default_service = data.google_compute_backend_service.bintaro_prod.id
  }
}

# =====================================================================
# --- 4. HTTPS PROXY ---
# =====================================================================

resource "google_compute_target_https_proxy" "shared_https_proxy" {
  name    = "shared-https-proxy"
  project = var.project_id
  url_map = google_compute_url_map.shared_url_map.id

  # Stg + prod cert sekaligus, GCP pilih via SNI
  ssl_certificates = [
    google_compute_ssl_certificate.ssl_stg.id,
    google_compute_ssl_certificate.ssl_prod.id,
  ]

  lifecycle {
    # Ansible yang rotasi cert, terraform tidak ikut campur
    ignore_changes = [ssl_certificates]
  }
}

# =====================================================================
# --- 5. FORWARDING RULE HTTPS (port 443) ---
# =====================================================================

resource "google_compute_global_forwarding_rule" "shared_https" {
  name                  = "shared-https-forwarding-rule"
  project               = var.project_id
  load_balancing_scheme = "EXTERNAL"
  ip_address            = google_compute_global_address.shared_lb_ip.address
  port_range            = "443"
  target                = google_compute_target_https_proxy.shared_https_proxy.id
}

# =====================================================================
# --- 6. HTTP → HTTPS REDIRECT ---
# =====================================================================

resource "google_compute_url_map" "shared_http_redirect" {
  name    = "shared-http-redirect"
  project = var.project_id

  default_url_redirect {
    https_redirect         = true
    redirect_response_code = "MOVED_PERMANENTLY_DEFAULT"
    strip_query            = false
  }
}

resource "google_compute_target_http_proxy" "shared_http_proxy" {
  name    = "shared-http-proxy"
  project = var.project_id
  url_map = google_compute_url_map.shared_http_redirect.id
}

resource "google_compute_global_forwarding_rule" "shared_http" {
  name                  = "shared-http-forwarding-rule"
  project               = var.project_id
  load_balancing_scheme = "EXTERNAL"
  ip_address            = google_compute_global_address.shared_lb_ip.address
  port_range            = "80"
  target                = google_compute_target_http_proxy.shared_http_proxy.id
}

# =====================================================================
# --- OUTPUTS ---
# =====================================================================

output "shared_lb_ip" {
  description = "IP LB shared — arahkan semua A-Record Cloudflare ke sini"
  value       = google_compute_global_address.shared_lb_ip.address
}
