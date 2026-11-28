# Environnement de développement : VM "docker" pour le nouveau labo DevOps
# Toutes les valeurs propres à Proxmox sont dans terraform.tfvars (voir terraform.tfvars.example)

module "master" {
  source = "../../modules/proxmox-vm"

  name           = var.vm_name
  vm_id          = var.vm_id
  ip_address     = var.ip_address
  node_name      = var.proxmox_node_name
  template_vm_id = var.template_vm_id
  cores          = var.cores
  memory_mb      = var.memory_mb
  bridge         = var.bridge
  vlan_id        = var.vlan_id
  gateway        = var.gateway
  dns_servers    = var.dns_servers
  started        = var.started
  on_boot        = var.on_boot

  admin_password = var.admin_password
  admin_ssh_keys = [trimspace(file(pathexpand(var.admin_ssh_public_key_path)))]
}
