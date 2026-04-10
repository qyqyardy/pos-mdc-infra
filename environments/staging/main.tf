# ==========================================
# VM STAGING (Buat Docker + Postgres)
# ==========================================
module "vm_staging" {
  source                = "../../modules/compute"
  project_id            = var.project_id
  zone                  = var.zone
  vm_name               = "vm-pos-staging" 
  machine_type          = "e2-medium"      
  tags                  = ["http-server", "https-server", "postgres-db"]
  service_account_email = "943623285053-compute@developer.gserviceaccount.com"

  metadata = {
    "enable-osconfig" = "TRUE"
    "managed-by"      = "terraform"
  }
}