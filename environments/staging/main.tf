data "google_project" "project" {}

resource "google_service_account" "vm_staging_sa" {
  account_id   = "sa-vm-pos-staging"
  display_name = "Service Account for Staging VM"
  project      = var.project_id
}

resource "google_project_iam_member" "vm_staging_logging" {
  project = var.project_id
  role    = "roles/logging.logWriter"
  member  = "serviceAccount:${google_service_account.vm_staging_sa.email}"
}

resource "google_project_iam_member" "vm_staging_monitoring" {
  project = var.project_id
  role    = "roles/monitoring.metricWriter"
  member  = "serviceAccount:${google_service_account.vm_staging_sa.email}"
}

resource "google_project_iam_member" "compute_agent_schedule" {
  project = var.project_id
  role    = "roles/compute.instanceAdmin.v1"
  member  = "serviceAccount:service-${data.google_project.project.number}@compute-system.iam.gserviceaccount.com"
}

resource "google_project_iam_member" "vm_lb_admin" {
  project = var.project_id
  role    = "roles/compute.loadBalancerAdmin"
  member  = "serviceAccount:${google_service_account.vm_staging_sa.email}"
}

resource "google_compute_resource_policy" "staging_vm_schedule" {
  name    = "staging-vm-schedule"
  region  = var.region
  project = var.project_id

  instance_schedule_policy {
    vm_start_schedule {
      schedule = "0 9 * * *"
    }
    vm_stop_schedule {
      schedule = "0 18 * * *"
    }
    time_zone = "Asia/Jakarta"
  }
}

resource "google_compute_router" "router" {
  name    = "pos-mdc-router-stg"
  network = "main-vpc"
  region  = var.region
  project = var.project_id
}

resource "google_compute_router_nat" "nat" {
  name                               = "pos-mdc-nat-stg"
  router                             = google_compute_router.router.name
  region                             = google_compute_router.router.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"
  project                            = var.project_id
}

module "vm_staging" {
  source       = "../../modules/compute"
  project_id   = var.project_id
  zone         = var.zone
  vm_name      = "vm-pos-mdc-stg"
  machine_type = "e2-medium"
  tags         = ["http-server", "https-server", "postgres-db", "staging-env"]

  service_account_email = google_service_account.vm_staging_sa.email
  resource_policies     = [google_compute_resource_policy.staging_vm_schedule.id]

  metadata = {
    "enable-osconfig" = "TRUE"
    "ssh-keys"        = "ubuntu:${file("~/.ssh/id_rsa.pub")}"
  }

  network    = "main-vpc"
  subnetwork = "main-subnet"
}

resource "google_compute_firewall" "allow_iap_ssh" {
  name    = "allow-ssh-from-iap"
  network = "main-vpc" 
  project = var.project_id

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["staging-env"] 
}

resource "null_resource" "run_ansible" {
  depends_on = [module.vm_staging, google_compute_router_nat.nat, google_project_iam_member.vm_lb_admin]

  triggers = {
    instance_name = "vm-pos-mdc-stg"
    ssl_update    = "v4" 
  }
  
  provisioner "local-exec" {
      command = <<EOT
        echo "⏳ Membuka IAP Tunnel di port 9999..."
        # Gunakan --local-host-port sesuai saran error gcloud
        gcloud compute start-iap-tunnel vm-pos-mdc-stg 22 \
          --local-host-port=localhost:9999 \
          --project=${var.project_id} \
          --zone=${var.zone} &
        TUNNEL_PID=$!
        
        echo "⏳ Menunggu tunnel siap..."
        sleep 10
        
        echo "🚀 Menjalankan Ansible via Localhost:9999..."
        ANSIBLE_HOST_KEY_CHECKING=False ansible-playbook -i "localhost," -u ubuntu \
          -e "ansible_port=9999" \
          ../../ansible/setup-ssl.yml \
          --vault-password-file ../../ansible/.vault_pass.txt
        
        echo "✅ Selesai, mematikan tunnel (PID: $TUNNEL_PID)..."
        kill $TUNNEL_PID
      EOT
  }
}

resource "google_storage_bucket" "cert_storage" {
  name          = "pos-mdc-certs-stg"
  location      = "ASIA-SOUTHEAST2"
  project       = var.project_id
  force_destroy = false

  public_access_prevention    = "enforced"
  uniform_bucket_level_access = true
}

resource "google_storage_bucket_iam_member" "vm_cert_storage_access" {
  bucket = google_storage_bucket.cert_storage.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${google_service_account.vm_staging_sa.email}"
}