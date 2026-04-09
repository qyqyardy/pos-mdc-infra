output "instance_id" {
  description = "ID dari Compute Engine instance"
  value       = google_compute_instance.this.id
}

output "instance_ip" {
  description = "Internal IP dari Compute Engine"
  value       = google_compute_instance.this.network_interface.0.network_ip
}