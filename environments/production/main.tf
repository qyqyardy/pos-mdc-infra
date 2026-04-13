data "google_project" "project" {}

data "google_service_account" "staging_sa" {
  account_id = "sa-vm-pos-staging"
  project    = var.project_id
}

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

module "vm_production" {
  source       = "../../modules/compute"
  project_id   = var.project_id
  zone         = var.zone
  vm_name      = "vm-pos-mdc-prod"
  machine_type = "e2-micro"
  tags         = ["postgres-db", "prod-env"]

  service_account_email = data.google_service_account.staging_sa.email
  resource_policies     = [google_compute_resource_policy.prod_vm_schedule.id]

  metadata = {
    "enable-osconfig" = "TRUE"
    "ssh-keys"         = "ubuntu:${file("~/.ssh/id_rsa.pub")}"
  }

  network    = "main-vpc"
  subnetwork = "main-subnet"
}

resource "google_compute_firewall" "allow_iap_ssh_prod" {
  name    = "allow-ssh-from-iap-prod"
  network = "main-vpc" 
  project = var.project_id

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["prod-env"] 
}

resource "null_resource" "run_ansible_prod" {
  depends_on = [module.vm_production, google_compute_firewall.allow_iap_ssh_prod]

  triggers = {
    instance_id = "vm-pos-mdc-prod"
  }
  
  provisioner "local-exec" {
    command = <<EOT
      sleep 40
      ANSIBLE_HOST_KEY_CHECKING=False ansible-playbook \
      -i "vm-pos-mdc-prod," \
      -u ubuntu \
      --ssh-common-args='-o ProxyCommand="gcloud compute start-iap-tunnel vm-pos-mdc-prod 22 --listen-on-stdin --project=${var.project_id} --zone=${var.zone}"' \
      ../../ansible/setup-docker-prod.yml
    EOT
  }
}
