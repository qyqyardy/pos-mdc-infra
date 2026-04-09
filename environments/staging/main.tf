# ==========================================
# 1. PANGGIL MODULE CLOUD RUN
# ==========================================
module "cloudrun_1" {
  source       = "../../modules/cloudrun"
  project_id   = var.project_id
  region       = var.region
  service_name = "mdc-qios-fe-prod" # <--- GANTI NAMA ASLINYA DI SINI
}

module "cloudrun_2" {
  source       = "../../modules/cloudrun"
  project_id   = var.project_id
  region       = var.region
  service_name = "pos-os-prod" # <--- GANTI NAMA ASLINYA DI SINI
}

# ==========================================
# 2. PANGGIL MODULE COMPUTE ENGINE (VM)
# ==========================================
module "vm_1" {
  source       = "../../modules/compute"
  project_id   = var.project_id
  zone         = var.zone
  vm_name      = "vm-pos-mdc"       # <--- GANTI NAMA ASLINYA DI SINI
  machine_type = "e2-micro"           # <--- GANTI TIPE MESIN ASLINYA (misal: e2-medium)
}

# Kalo ada VM ke-2, copy paste block module "vm_1" di atas ganti namanya jadi "vm_2" dst.

# ==========================================
# 3. IMPORT BLOCKS (Buat narik data dari GCP ke lokal)
# ==========================================
import {
  id = "projects/${var.project_id}/locations/${var.region}/services/mdc-qios-fe-prod" # <--- GANTI NAMANYA
  to = module.cloudrun_1.google_cloud_run_v2_service.this
}

import {
  id = "projects/${var.project_id}/locations/${var.region}/services/pos-os-prod" # <--- GANTI NAMANYA
  to = module.cloudrun_2.google_cloud_run_v2_service.this
}

import {
  id = "projects/${var.project_id}/zones/${var.zone}/instances/vm-pos-mdc" # <--- GANTI NAMANYA
  to = module.vm_1.google_compute_instance.this
}