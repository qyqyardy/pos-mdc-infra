output "vm_prod_internal_ip" {
  description = "IP Internal VM pos-mdc-prod"
  value       = module.vm_production.instance_ip 
}