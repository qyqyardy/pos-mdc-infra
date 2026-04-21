variable "project_id" {
  description = "ID dari project GCP"
  type        = string
}

variable "region" {
  description = "Region default buat resource GCP"
  type        = string
  default     = "asia-southeast2"
}

variable "zone" {
  description = "Zone default buat resource GCP (kayak VM)"
  type        = string
  default     = "asia-southeast2-a"
}

variable "allowed_github_repos" {
  description = "Daftar repo GitHub yang diizinkan deploy lewat WIF"
  type        = list(string)
  default = [
    "northstar-app/mdc-kiosk-fe"
  ]
}

variable "directus_env_vars" {
  type = map(string)
}