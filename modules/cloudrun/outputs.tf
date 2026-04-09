output "service_id" {
  description = "ID dari Cloud Run service"
  value       = google_cloud_run_v2_service.this.id
}

output "service_uri" {
  description = "URL dari Cloud Run service"
  value       = google_cloud_run_v2_service.this.uri
}