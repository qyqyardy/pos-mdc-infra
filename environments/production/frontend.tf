resource "google_artifact_registry_repository" "frontend_repo" {
  location      = "asia-southeast2"
  repository_id = "mdc-qios-fe-prod"
  description   = "Docker repository for MDC Qios Frontend Production"
  format        = "DOCKER"
  project       = var.project_id
}
