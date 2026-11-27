output "vm_id" {
  description = "ID Proxmox de la VM créée"
  value       = proxmox_virtual_environment_vm.this.vm_id
}

output "name" {
  description = "Nom de la VM créée"
  value       = proxmox_virtual_environment_vm.this.name
}

output "ip_address" {
  description = "Adresse IP configurée par cloud-init"
  value       = var.ip_address
}
