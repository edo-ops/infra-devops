output "vm_id" {
  description = "ID Proxmox de la VM docker"
  value       = module.docker.vm_id
}

output "vm_name" {
  description = "Nom de la VM docker (également hostname cloud-init)"
  value       = module.docker.name
}

output "vm_ip_address" {
  description = "Adresse IP de la VM docker, à réutiliser dans l'inventaire Ansible"
  value       = module.docker.ip_address
}

output "ssh_user" {
  description = "Utilisateur SSH créé par cloud-init, à réutiliser dans l'inventaire Ansible"
  value       = var.admin_username
}
