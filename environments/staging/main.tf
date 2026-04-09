# ==========================================
# 1. PANGGIL MODULE CLOUD RUN
# ==========================================
module "cloudrun_1" {
  source         = "../../modules/cloudrun"
  project_id     = var.project_id
  region         = var.region
  service_name   = "mdc-qios-fe-prod"
  client         = "cloud-console"
  image          = "asia-southeast2-docker.pkg.dev/pos-mdc/mdc-qios-fe-repo/mdc-qios-fe-prod@sha256:98209443fc23cf5b757e91e4ce530a60a743493d486a43edaa02858f68acc94c"
  container_name = "mdc-qios-fe-prod-1"
  container_port = 8080
  limit_cpu      = "1000m"
  limit_memory   = "512Mi"
  
  envs = {
    BRANCH_CODE                     = "MDC-001"
    ENV_CODE                        = "production"
    N8N_XENDIT_PASSWORD             = "123generateqr321"
    N8N_XENDIT_USERNAME             = "generate_qr"
    NEXTAUTH_SECRET                 = "6WKvg9yxJf3swidXsoxdG5Cs42CR0g1KPXM91mFYfi8="
    NEXTAUTH_URL                    = "https://mdc-qios-fe-prod-943623285053.asia-southeast2.run.app"
    NEXT_PUBLIC_API_URL             = "https://pos-os-prod-943623285053.asia-southeast2.run.app"
    NEXT_PUBLIC_BASE_API_URL        = "https://mdc-qios-fe-prod-943623285053.asia-southeast2.run.app"
    NEXT_PUBLIC_COUNTDOWN_TIMER     = "300"
    NEXT_PUBLIC_N8N_API_URL         = "https://autoflow.mganikgroup.com"
    NEXT_PUBLIC_OFFLINE_STORE_ID    = "65c02e48-0094-44f3-b61a-336cbd70c40d"
    NEXT_PUBLIC_OMS_URL             = "https://api-affiliate.mganik.com"
    NEXT_PUBLIC_REQUEST_PHONE_TIMER = "50"
    NEXT_PUBLIC_WA_NUMBER           = "6282195277642"
    NEXT_PUBLIC_WA_TEXT             = "Saya ingin PDF hasil D-SCAN dengan kode:"
    NEXT_PUBLIC_WEBHOOK_URL         = "https://autoflow.mganikgroup.com/webhook/d-scan/customer"
    SLEEP_TIMER                     = "1800"
  }
}

module "cloudrun_2" {
  source         = "../../modules/cloudrun"
  project_id     = var.project_id
  region         = var.region
  service_name   = "pos-os-prod"
  client         = "cloud-console"
  image          = "directus/directus:11.13.2"
  container_name = "directus-1"
  container_port = 8055
  limit_cpu      = "1000m"
  limit_memory   = "2Gi"
  vpc_network    = "default"
  vpc_tags       = ["postgres-db"]

  envs = {
    DB_CLIENT                   = "postgres"
    DB_HOST                     = "10.184.0.2"
    DB_PORT                     = "5432"
    DB_DATABASE                 = "mganik_directus_db"
    DB_USER                     = "mganik_directus_usr"
    DB_PASSWORD                 = "SdUAX8LUfUujndxBU5ar"
    DB_SSL__REJECT_UNAUTHORIZED = "false"
    DB_SSL                      = "false"
    KEY                         = "dG2SQZpRBdfqMLDBjJQZTMcByrgckQIp"
    SECRET                      = "dG2SQZpRBdfqMLDBjJQZTMcByrgckQIp"
    ADMIN_EMAIL                 = "tech.support@mganikgroup.com"
    ADMIN_PASSWORD              = "Mg@nik!234"
    ADMIN_TOKEN                 = "mr4IEt3mCjvpbsb4uUTZpDHV95EBFS7DLk8YAFQBp2XSqcQLChcJ6sU44QJG75Jg"
    ACCEPT_TERMS                = "true"
    PUBLIC_URL                  = "https://pos-os-prod-943623285053.asia-southeast2.run.app"
    CORS_ENABLED                = "true"
    CORS_ORIGIN                 = "true"
    MARKETPLACE_TRUST           = "all"
    PRESSURE_LIMITER_ENABLED    = "false"
  }
}

# ==========================================
# 2. PANGGIL MODULE COMPUTE ENGINE (VM)
# ==========================================
module "vm_1" {
  source                = "../../modules/compute"
  project_id            = var.project_id
  zone                  = var.zone
  vm_name               = "vm-pos-mdc"
  machine_type          = "e2-micro"
  tags                  = ["http-server", "https-server", "postgres-db"]
  service_account_email = "943623285053-compute@developer.gserviceaccount.com"
  
  metadata = {
    "enable-osconfig" = "TRUE"
    "managed-by"      = "terraform"
  }
}

# ==========================================
# 3. IMPORT BLOCKS (Buat narik data dari GCP ke lokal)
# ==========================================
import {
  id = "projects/${var.project_id}/locations/${var.region}/services/mdc-qios-fe-prod"
  to = module.cloudrun_1.google_cloud_run_v2_service.this
}

import {
  id = "projects/${var.project_id}/locations/${var.region}/services/pos-os-prod"
  to = module.cloudrun_2.google_cloud_run_v2_service.this
}

import {
  id = "projects/${var.project_id}/zones/${var.zone}/instances/vm-pos-mdc"
  to = module.vm_1.google_compute_instance.this
}