output "qios_frontend_url" {
  description = "URL buat Cloud Run Frontend"
  value       = module.cloudrun_1.service_uri
}

output "pos_os_backend_url" {
  description = "URL buat Cloud Run Backend (Directus)"
  value       = module.cloudrun_2.service_uri
}

output "vm_internal_ip" {
  description = "IP Internal VM pos-mdc"
  value       = module.vm_1.instance_ip
}