output "network_id" {
  description = "ID dari VPC Network"
  value       = google_compute_network.vpc.id
}

output "network_self_link" {
  description = "Self-link dari VPC Network"
  value       = google_compute_network.vpc.self_link
}