variable "project_id" {
  description = "Project ID GCP"
  type        = string
}

variable "zone" {
  description = "Zone untuk VM"
  type        = string
}

variable "vm_name" {
  description = "Nama instance VM"
  type        = string
}

variable "machine_type" {
  description = "Tipe mesin VM"
  type        = string
}

variable "tags" {
  type    = list(string)
  default = []
}

variable "metadata" {
  type    = map(string)
  default = {}
}

variable "service_account_email" {
  type    = string
  default = null
}

variable "resource_policies" {
  description = "List of resource policies to attach to the instance"
  type        = list(string)
  default     = []
}

variable "network" {
  description = "Nama VPC Network"
  type        = string
  default     = "default"
}

variable "subnetwork" {
  description = "Nama Subnet"
  type        = string
  default     = "default"
}