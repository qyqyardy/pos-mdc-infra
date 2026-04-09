variable "project_id" {
  description = "ID dari project GCP"
  type        = string
}

variable "region" {
  description = "Region default buat resource GCP"
  type        = string
  default     = "asia-southeast2" # Jakarta
}

variable "zone" {
  description = "Zone default buat resource GCP (kayak VM)"
  type        = string
  default     = "asia-southeast2-a"
}