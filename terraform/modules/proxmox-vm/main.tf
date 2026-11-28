# Module réutilisable : VM Debian clonée depuis un template Proxmox.
# Toutes les valeurs sensibles/variables sont fournies par l'environnement appelant.

resource "proxmox_virtual_environment_vm" "this" {
  name        = var.name
  node_name   = var.node_name
  vm_id       = var.vm_id
  description = var.description
  tags        = var.tags
  pool_id     = var.pool_id != "" ? var.pool_id : null
  on_boot     = var.on_boot
  started     = var.started

  clone {
    vm_id        = var.template_vm_id
    full         = true
    datastore_id = var.datastore_id != "" ? var.datastore_id : null
  }

  cpu {
    cores   = var.cores
    sockets = var.sockets
    type    = var.cpu_type
  }

  memory {
    dedicated = var.memory_mb
  }

  # Le clone apporte déjà scsi0 : on ne le redéclare que pour en changer la taille.
  dynamic "disk" {
    for_each = var.disk_size_gb > 0 ? [1] : []
    content {
      interface    = "scsi0"
      size         = var.disk_size_gb
      datastore_id = var.datastore_id != "" ? var.datastore_id : null
    }
  }

  network_device {
    bridge  = var.bridge
    vlan_id = var.vlan_id
    model   = var.network_model
  }

  agent {
    enabled = var.qemu_agent_enabled
  }

  initialization {
    datastore_id = var.datastore_id != "" ? var.datastore_id : null

    ip_config {
      ipv4 {
        address = var.ip_address
        gateway = var.gateway
      }
    }

    user_account {
      username = var.admin_username
      password = var.admin_password
      keys     = var.admin_ssh_keys
    }

    dns {
      servers = var.dns_servers
      domain  = var.dns_domain
    }
  }
}
