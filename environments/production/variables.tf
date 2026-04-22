variable "project_id" {
  type = string
}

variable "region" {
  type    = string
  default = "asia-southeast2"
}

variable "zone" {
  type    = string
  default = "asia-southeast2-a"
}

variable "allowed_github_repos" {
  type    = list(string)
  default = ["northstar-app/mdc-kiosk-fe"]
}

# --- Directus Image ---
variable "directus_image" {
  type    = string
  default = "directus/directus:11.13.4"
}

# --- Directus DB ---
variable "directus_db_host" {
  type = string
}

variable "directus_db_port" {
  type    = string
  default = "6432"
}

variable "directus_db_database" {
  type = string
}

variable "directus_db_user" {
  type = string
}

variable "directus_db_password" {
  type      = string
  sensitive = true
}

variable "directus_db_pool_max" {
  type    = string
  default = "5"
}

# --- Directus Auth ---
variable "directus_key" {
  type      = string
  sensitive = true
}

variable "directus_secret" {
  type      = string
  sensitive = true
}

variable "directus_admin_email" {
  type = string
}

variable "directus_admin_password" {
  type      = string
  sensitive = true
}

variable "directus_admin_token" {
  type      = string
  sensitive = true
}

# --- Directus URL ---
variable "directus_public_url" {
  type = string
}

# --- Directus Storage ---
variable "directus_storage_gcs_root" {
  type    = string
  default = "cms/assets"
}

variable "directus_storage_gcs_healthcheck_threshold" {
  type    = string
  default = "750"
}
