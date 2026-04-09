variable "project_id" {
  description = "Project ID GCP"
  type        = string
}

variable "region" {
  description = "Region Cloud Run"
  type        = string
}

variable "service_name" {
  description = "Nama service Cloud Run"
  type        = string
}

variable "image" {
  description = "URL Image Docker"
  type        = string
}

variable "client" {
  description = "Client caller"
  type        = string
  default     = "cloud-console"
}

variable "container_name" {
  description = "Nama container di dalam Cloud Run"
  type        = string
  default     = null
}

variable "container_port" {
  description = "Port yang diexpose container"
  type        = number
  default     = 8080
}

variable "limit_cpu" {
  description = "Limit CPU container"
  type        = string
  default     = "1000m"
}

variable "limit_memory" {
  description = "Limit Memory container"
  type        = string
  default     = "512Mi"
}

variable "envs" {
  description = "Environment Variables"
  type        = map(string)
  default     = {}
}

variable "vpc_network" {
  description = "Nama VPC Network buat egress"
  type        = string
  default     = null
}

variable "vpc_tags" {
  description = "Network tags buat VPC"
  type        = list(string)
  default     = []
}