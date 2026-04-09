resource "google_compute_instance" "this" {
  name         = var.vm_name
  machine_type = var.machine_type
  zone         = var.zone
  project      = var.project_id
  tags         = var.tags
  metadata     = var.metadata

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-11"
    }
  }

  network_interface {
    network = "default"
  }

  dynamic "service_account" {
    for_each = var.service_account_email != null ? [1] : []
    content {
      email  = var.service_account_email
      scopes = ["https://www.googleapis.com/auth/cloud-platform"]
    }
  }

  # Ignore perubahan ssh-keys biar gak plan diff terus tiap ada yang SSH
  lifecycle {
    ignore_changes = [metadata["ssh-keys"]]
  }
}