locals {
  deployed_vms = {
    for name, vm in module.vm : name => {
      vm_id      = vm.vm_id
      name       = vm.name
      ip_address = vm.ip_address
    }
  }
}

output "vms" {
  description = "VMs déployées, indexées par nom"
  value       = local.deployed_vms
}

# Sorties historiques (première VM), conservées pour les scripts existants.
output "vm_id" {
  description = "ID Proxmox de la première VM"
  value       = values(local.deployed_vms)[0].vm_id
}

output "vm_name" {
  description = "Nom de la première VM"
  value       = values(local.deployed_vms)[0].name
}

output "vm_ip_address" {
  description = "Adresse IP de la première VM"
  value       = values(local.deployed_vms)[0].ip_address
}
