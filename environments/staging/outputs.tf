output "vm_staging_ip" {
  description = "IP Internal VM pos-mdc-stg"
  value       = module.vm_staging.instance_ip
}