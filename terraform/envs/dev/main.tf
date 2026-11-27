# Environnement de développement : déploiement d'une à cinq VMs sur Proxmox.
# Toutes les valeurs propres à Proxmox sont dans terraform.tfvars (non versionné),
# généré par operateur/setup_operateur.sh ou copié depuis terraform.tfvars.example.

# Compatibilité : si "vms" est vide, on utilise les variables historiques (une seule VM).
locals {
  vms = length(var.vms) > 0 ? var.vms : [{
    name         = var.vm_name
    vm_id        = var.vm_id
    ip_address   = var.ip_address
    gateway      = var.gateway
    dns_servers  = var.dns_servers
    cores        = var.cores
    memory_mb    = var.memory_mb
    disk_size_gb = var.disk_size_gb
  }]
}

module "vm" {
  for_each = { for vm in local.vms : vm.name => vm }
  source   = "../../modules/proxmox-vm"

  name              = each.value.name
  vm_id             = each.value.vm_id
  ip_address        = each.value.ip_address
  node_name         = var.proxmox_node_name
  template_vm_id    = var.template_vm_id
  cores             = each.value.cores
  memory_mb         = each.value.memory_mb
  disk_size_gb      = each.value.disk_size_gb
  disk_datastore_id = var.disk_datastore_id
  bridge            = var.bridge
  vlan_id           = var.vlan_id
  gateway           = each.value.gateway
  dns_servers       = each.value.dns_servers
  admin_username    = var.admin_username
  admin_password    = var.admin_password
  admin_ssh_keys    = [trimspace(file(pathexpand(var.admin_ssh_public_key_path)))]
  started           = var.started
  on_boot           = var.on_boot
}
