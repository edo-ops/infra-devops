variable "proxmox_endpoint" {
  description = "URL de l'API Proxmox cible (voir terraform.tfvars.example)"
  type        = string

  validation {
    condition     = can(regex("^https?://", var.proxmox_endpoint))
    error_message = "proxmox_endpoint doit commencer par http:// ou https://."
  }
}

variable "proxmox_api_token" {
  description = "Token API Proxmox (root@pam!user=secret), fourni via TF_VAR_proxmox_api_token"
  type        = string
  sensitive   = true
}

variable "proxmox_insecure" {
  description = "Accepter le certificat auto-signé de Proxmox (à passer à false avec un certificat valide)"
  type        = bool
  default     = true
}

variable "admin_password" {
  description = "Mot de passe du compte cloud-init, fourni via TF_VAR_admin_password"
  type        = string
  sensitive   = true
}

variable "admin_ssh_public_key_path" {
  description = "Chemin de la clé publique SSH à injecter dans la VM"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "vm_name" {
  description = "Nom de la VM dans Proxmox"
  type        = string

  validation {
    condition     = length(trimspace(var.vm_name)) > 0
    error_message = "vm_name ne doit pas etre vide."
  }
}

variable "vm_id" {
  description = "VMID Proxmox (doit être libre sur la cible)"
  type        = number

  validation {
    condition     = var.vm_id > 0
    error_message = "vm_id doit etre un entier positif."
  }
}

variable "ip_address" {
  description = "Adresse IPv4 avec masque"
  type        = string

  validation {
    condition     = can(regex("^[0-9]{1,3}(\\.[0-9]{1,3}){3}/[0-9]{1,2}$", var.ip_address))
    error_message = "ip_address doit etre une IPv4 avec masque, ex : 10.15.3.10/24."
  }
}

variable "proxmox_node_name" {
  description = "Nœud Proxmox qui héberge la VM"
  type        = string

  validation {
    condition     = length(trimspace(var.proxmox_node_name)) > 0
    error_message = "proxmox_node_name ne doit pas etre vide."
  }
}

variable "template_vm_id" {
  description = "VMID du template Debian 12 à cloner"
  type        = number

  validation {
    condition     = var.template_vm_id > 0
    error_message = "template_vm_id doit etre un entier positif."
  }
}

variable "cores" {
  description = "Nombre de cœurs CPU"
  type        = number

  validation {
    condition     = var.cores > 0
    error_message = "cores doit etre superieur a 0."
  }
}

variable "memory_mb" {
  description = "Mémoire RAM en Mo"
  type        = number

  validation {
    condition     = var.memory_mb >= 512
    error_message = "memory_mb doit etre au moins 512 Mo."
  }
}

variable "bridge" {
  description = "Bridge réseau Proxmox"
  type        = string

  validation {
    condition     = length(trimspace(var.bridge)) > 0
    error_message = "bridge ne doit pas etre vide."
  }
}

variable "vlan_id" {
  description = "VLAN Proxmox (0 si aucun)"
  type        = number

  validation {
    condition     = var.vlan_id >= 0 && var.vlan_id <= 4094
    error_message = "vlan_id doit etre compris entre 0 et 4094."
  }
}

variable "gateway" {
  description = "Passerelle réseau"
  type        = string

  validation {
    condition     = can(regex("^[0-9]{1,3}(\\.[0-9]{1,3}){3}$", var.gateway))
    error_message = "gateway doit etre une adresse IPv4, ex : 10.15.3.254."
  }
}

variable "dns_servers" {
  description = "Serveurs DNS injectés par cloud-init"
  type        = list(string)

  validation {
    condition     = length(var.dns_servers) > 0
    error_message = "dns_servers doit contenir au moins une adresse."
  }
}

variable "started" {
  description = "Démarrer la VM juste après sa création"
  type        = bool
}

variable "on_boot" {
  description = "Démarrer la VM au boot de Proxmox"
  type        = bool
}

variable "admin_username" {
  description = "Utilisateur admin créé par cloud-init"
  type        = string
  default     = "debian"
}

variable "disk_datastore_id" {
  description = "Datastore des disques scsi0"
  type        = string
  default     = "local-lvm"
}

variable "disk_size_gb" {
  description = "Taille du disque pour la VM unique (format historique, sans bloc vms)"
  type        = number
  default     = 40
}

# Format multi-VM généré par operateur/setup_operateur.sh.
# Si la liste est vide, les variables historiques (vm_name, vm_id, ...) sont utilisées.
variable "vms" {
  description = "Liste des VMs à créer (1 à 5)"
  type = list(object({
    name         = string
    vm_id        = number
    ip_address   = string
    gateway      = string
    dns_servers  = list(string)
    cores        = number
    memory_mb    = number
    disk_size_gb = number
  }))
  default = []

  validation {
    condition     = length(var.vms) <= 5
    error_message = "Le nombre de VMs est limite a 5."
  }
}
