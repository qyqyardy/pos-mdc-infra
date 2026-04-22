moved {
  from = null_resource.run_ansible_prod
  to   = null_resource.run_ansible_prod_ssl
}

data "google_project" "project" {}

# Data Service Account Staging (yang bakal jalanin certbot)
data "google_service_account" "staging_sa" {
  account_id = "sa-vm-pos-staging"
  project    = var.project_id
}

# --- 1. BUCKET PRODUCTION ---
resource "google_storage_bucket" "prod_cert_bucket" {
  name          = "pos-mdc-certs-prod"
  location      = "ASIA-SOUTHEAST2"
  project       = var.project_id
  force_destroy = false
  uniform_bucket_level_access = true
}

# Akses agar VM Staging bisa nulis ke bucket Prod ini
resource "google_storage_bucket_iam_member" "vm_staging_to_prod_bucket" {
  bucket = google_storage_bucket.prod_cert_bucket.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:sa-vm-pos-staging@${var.project_id}.iam.gserviceaccount.com"
}

# --- 2. SCHEDULE POLICY (CRON) ---
resource "google_compute_resource_policy" "prod_vm_schedule" {
  name    = "prod-vm-schedule"
  region  = var.region
  project = var.project_id

  instance_schedule_policy {
    vm_start_schedule { schedule = "0 9 * * *" }
    vm_stop_schedule  { schedule = "0 18 * * *" }
    time_zone = "Asia/Jakarta"
  }
}

# --- 3. VM PRODUCTION ---
module "vm_production" {
  source       = "../../modules/compute"
  project_id   = var.project_id
  zone         = var.zone
  vm_name      = "vm-pos-mdc-prod"
  machine_type = "e2-micro"
  tags         = ["postgres-db", "prod-env"]

  service_account_email = data.google_service_account.staging_sa.email
  
  # Cron/Schedule yang tadi ilang udah balik di sini
  resource_policies     = [google_compute_resource_policy.prod_vm_schedule.id]

  metadata = {
    "enable-osconfig" = "TRUE"
    "ssh-keys"         = "ubuntu:${file("~/.ssh/id_rsa.pub")}"
  }

  network    = "main-vpc"
  subnetwork = "main-subnet"
}

# --- 4. FIREWALL IAP ---
resource "google_compute_firewall" "allow_iap_ssh_prod" {
  name    = "allow-ssh-from-iap-prod"
  network = "main-vpc" 
  project = var.project_id

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = ["35.235.240.0/20"]
  # Dibuka untuk tag prod dan staging biar ansible bisa tembus
  target_tags   = ["prod-env", "staging-env"] 
}

# --- 5. ANSIBLE SSL SAN (Dijalankan di VM Staging) ---
# Docker setup di-skip (dihapus) sesuai request lu
resource "null_resource" "run_ansible_prod_ssl" {
  depends_on = [google_storage_bucket.prod_cert_bucket, module.vm_production]

  triggers = {
    # Update ke v1.4 kalau mau paksa jalan ulang
    version = "1.4"
  }

  provisioner "local-exec" {
    on_failure = continue
    command = <<EOT
      echo "⏳ Menunggu jalur IAP VM Staging siap..."
      sleep 20
      
      echo "🚀 Menjalankan Setup SSL Multi-Domain di VM STAGING untuk Production..."
      ANSIBLE_HOST_KEY_CHECKING=False ansible-playbook \
      -i "vm-pos-mdc-stg," \
      -u ubuntu \
      --ssh-common-args='-o ProxyCommand="gcloud compute start-iap-tunnel vm-pos-mdc-stg 22 --listen-on-stdin --project=${var.project_id} --zone=${var.zone}"' \
      ../../ansible/prod/setup-ssl.yml \
      --vault-password-file ../../ansible/.vault_pass.txt
    EOT
  }
}