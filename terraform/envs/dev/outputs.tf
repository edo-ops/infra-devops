output "vm_id" {
  description = "ID Proxmox de la VM docker"
  value       = module.master.vm_id
}

output "vm_name" {
  description = "Nom de la VM docker"
  value       = module.master.name
}

output "vm_ip_address" {
  description = "Adresse IP de la VM docker"
  value       = module.master.ip_address
}
