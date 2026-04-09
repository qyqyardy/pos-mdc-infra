output "frontend_url" {
  value = module.cloudrun_1.service_uri
}

output "backend_url" {
  value = module.cloudrun_2.service_uri
}

output "vm_internal_ip" {
  value = module.vm_1.instance_ip
}