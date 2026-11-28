# Environnement de développement : VM "docker" pour le nouveau labo DevOps.
# Toutes les valeurs propres à Proxmox sont dans terraform.tfvars (voir terraform.tfvars.example).

module "docker" {
  source = "../../modules/proxmox-vm"

  name           = var.vm_name
  vm_id          = var.vm_id
  ip_address     = var.ip_address
  node_name      = var.proxmox_node_name
  template_vm_id = var.template_vm_id
  datastore_id   = var.datastore_id
  description    = var.description
  tags           = var.tags
  pool_id        = var.pool_id

  bridge        = var.bridge
  vlan_id       = var.vlan_id
  network_model = var.network_model
  gateway       = var.gateway
  dns_servers   = var.dns_servers
  dns_domain    = var.dns_domain

  cores              = var.cores
  sockets            = var.sockets
  cpu_type           = var.cpu_type
  memory_mb          = var.memory_mb
  disk_size_gb       = var.disk_size_gb
  qemu_agent_enabled = var.qemu_agent_enabled

  admin_username = var.admin_username
  admin_password = var.admin_password
  admin_ssh_keys = [trimspace(file(pathexpand(var.admin_ssh_public_key_path)))]

  started = var.started
  on_boot = var.on_boot
}
