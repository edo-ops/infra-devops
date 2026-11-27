# Module réutilisable : VM Debian clonée depuis un template Proxmox

resource "proxmox_virtual_environment_vm" "this" {
  name      = var.name
  node_name = var.node_name
  vm_id     = var.vm_id

  clone {
    vm_id = var.template_vm_id
    full  = true
  }

  cpu {
    cores   = var.cores
    sockets = var.sockets
  }

  memory {
    dedicated = var.memory_mb
  }

  network_device {
    bridge  = var.bridge
    vlan_id = var.vlan_id
    model   = "virtio"
  }

  initialization {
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
    }
  }

  on_boot = var.on_boot
  started = var.started
}
