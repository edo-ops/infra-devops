# ---------------------------------------------------------------------------
# Accès à Proxmox
# ---------------------------------------------------------------------------

variable "proxmox_host" {
  description = "Adresse IP ou FQDN du serveur Proxmox (sans schéma ni port)"
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9._-]+$", var.proxmox_host))
    error_message = "proxmox_host doit être une IP ou un FQDN, sans http:// ni :port."
  }
}

variable "proxmox_port" {
  description = "Port HTTPS/HTTP de l'API Proxmox"
  type        = number
  default     = 8006

  validation {
    condition     = var.proxmox_port > 0 && var.proxmox_port <= 65535
    error_message = "proxmox_port doit être compris entre 1 et 65535."
  }
}

variable "proxmox_scheme" {
  description = "Schéma utilisé pour joindre l'API Proxmox"
  type        = string
  default     = "https"

  validation {
    condition     = contains(["http", "https"], var.proxmox_scheme)
    error_message = "proxmox_scheme doit être http ou https."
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

# ---------------------------------------------------------------------------
# Utilisateur cloud-init
# ---------------------------------------------------------------------------

variable "admin_username" {
  description = "Utilisateur créé par cloud-init dans la VM"
  type        = string
  default     = "debian"

  validation {
    condition     = length(trimspace(var.admin_username)) > 0
    error_message = "admin_username ne doit pas être vide."
  }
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

# ---------------------------------------------------------------------------
# Identité et emplacement de la VM
# ---------------------------------------------------------------------------

variable "vm_name" {
  description = "Nom de la VM dans Proxmox (également utilisé comme hostname cloud-init)"
  type        = string

  validation {
    condition     = length(trimspace(var.vm_name)) > 0
    error_message = "vm_name ne doit pas être vide."
  }
}

variable "vm_id" {
  description = "VMID Proxmox (doit être libre sur la cible)"
  type        = number

  validation {
    condition     = var.vm_id > 0
    error_message = "vm_id doit être un entier positif."
  }
}

variable "proxmox_node_name" {
  description = "Nœud Proxmox qui héberge la VM"
  type        = string

  validation {
    condition     = length(trimspace(var.proxmox_node_name)) > 0
    error_message = "proxmox_node_name ne doit pas être vide."
  }
}

variable "template_vm_id" {
  description = "VMID du template Debian 12 à cloner"
  type        = number

  validation {
    condition     = var.template_vm_id > 0
    error_message = "template_vm_id doit être un entier positif."
  }
}

variable "datastore_id" {
  description = "Datastore Proxmox pour le clone, le cloud-init et le disque (vide = celui du template)"
  type        = string
  default     = ""
}

variable "description" {
  description = "Description affichée dans Proxmox"
  type        = string
  default     = ""
}

variable "tags" {
  description = "Tags Proxmox appliqués à la VM"
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for tag in var.tags : can(regex("^[a-z0-9_.-]+$", tag))])
    error_message = "tags ne doit contenir que des minuscules, chiffres, _, . ou -."
  }
}

variable "pool_id" {
  description = "Pool Proxmox de la VM (vide = aucun pool)"
  type        = string
  default     = ""
}

# ---------------------------------------------------------------------------
# Réseau
# ---------------------------------------------------------------------------

variable "ip_address" {
  description = "Adresse IPv4 avec masque, injectée par cloud-init"
  type        = string

  validation {
    condition = (
      can(regex("^[0-9]{1,3}(\\.[0-9]{1,3}){3}/[0-9]{1,2}$", var.ip_address)) &&
      can(cidrnetmask(var.ip_address)) &&
      alltrue([for octet in split(".", split("/", var.ip_address)[0]) : tonumber(octet) <= 255])
    )
    error_message = "ip_address doit être une IPv4 CIDR valide, ex : 192.168.10.151/24."
  }
}

variable "gateway" {
  description = "Passerelle réseau"
  type        = string

  validation {
    condition = (
      can(regex("^[0-9]{1,3}(\\.[0-9]{1,3}){3}$", var.gateway)) &&
      can(cidrnetmask("${var.gateway}/32")) &&
      alltrue([for octet in split(".", var.gateway) : tonumber(octet) <= 255])
    )
    error_message = "gateway doit être une IPv4 valide, ex : 192.168.10.254."
  }
}

variable "dns_servers" {
  description = "Serveurs DNS injectés par cloud-init"
  type        = list(string)

  validation {
    condition     = length(var.dns_servers) > 0 && alltrue([for server in var.dns_servers : can(cidrnetmask("${server}/32"))])
    error_message = "dns_servers doit contenir au moins une IPv4 valide."
  }
}

variable "dns_domain" {
  description = "Domaine de recherche DNS injecté par cloud-init (vide = aucun)"
  type        = string
  default     = ""
}

variable "bridge" {
  description = "Bridge réseau Proxmox"
  type        = string

  validation {
    condition     = length(trimspace(var.bridge)) > 0
    error_message = "bridge ne doit pas être vide."
  }
}

variable "vlan_id" {
  description = "VLAN Proxmox (0 si aucun)"
  type        = number
  default     = 0

  validation {
    condition     = var.vlan_id >= 0 && var.vlan_id <= 4094
    error_message = "vlan_id doit être compris entre 0 et 4094."
  }
}

variable "network_model" {
  description = "Modèle de carte réseau VirtIO"
  type        = string
  default     = "virtio"

  validation {
    condition     = contains(["virtio", "e1000", "e1000e", "rtl8139", "vmxnet3"], var.network_model)
    error_message = "network_model doit être virtio, e1000, e1000e, rtl8139 ou vmxnet3."
  }
}

# ---------------------------------------------------------------------------
# Calcul, mémoire, disque et démarrage
# ---------------------------------------------------------------------------

variable "cores" {
  description = "Nombre de cœurs CPU"
  type        = number
  default     = 2

  validation {
    condition     = var.cores > 0
    error_message = "cores doit être supérieur à 0."
  }
}

variable "sockets" {
  description = "Nombre de sockets CPU"
  type        = number
  default     = 1

  validation {
    condition     = var.sockets > 0
    error_message = "sockets doit être supérieur à 0."
  }
}

variable "cpu_type" {
  description = "Type de CPU Proxmox (qemu64 par défaut, host pour récupérer le CPU de l'hôte)"
  type        = string
  default     = "qemu64"

  validation {
    condition     = length(trimspace(var.cpu_type)) > 0
    error_message = "cpu_type ne doit pas être vide."
  }
}

variable "memory_mb" {
  description = "Mémoire RAM en Mo"
  type        = number
  default     = 4096

  validation {
    condition     = var.memory_mb >= 512
    error_message = "memory_mb doit être au moins 512 Mo."
  }
}

variable "disk_size_gb" {
  description = "Taille du disque scsi0 en GiB (0 = conserver la taille du template)"
  type        = number
  default     = 0

  validation {
    condition     = var.disk_size_gb >= 0
    error_message = "disk_size_gb doit être positif ou nul."
  }
}

variable "qemu_agent_enabled" {
  description = "Activer l'agent QEMU côté Proxmox (qemu-guest-agent doit être installé dans le template)"
  type        = bool
  default     = true
}

variable "started" {
  description = "Démarrer la VM juste après sa création"
  type        = bool
  default     = false
}

variable "on_boot" {
  description = "Démarrer la VM au boot de Proxmox"
  type        = bool
  default     = true
}
