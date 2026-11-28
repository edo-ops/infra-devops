# Variables du module : aucun secret ni valeur propre à un labo en dur.
# Les valeurs par défaut sont génériques ; l'environnement appelant fournit le contexte.

# --- Identité ---
variable "name" {
  description = "Nom de la VM dans Proxmox (utilisé aussi comme hostname cloud-init)"
  type        = string
}

variable "vm_id" {
  description = "VMID Proxmox de la VM"
  type        = number

  validation {
    condition     = var.vm_id > 0
    error_message = "vm_id doit être un entier positif."
  }
}

variable "node_name" {
  description = "Nœud Proxmox cible"
  type        = string
}

variable "template_vm_id" {
  description = "VMID du template Debian 12 à cloner"
  type        = number

  validation {
    condition     = var.template_vm_id > 0
    error_message = "template_vm_id doit être un entier positif."
  }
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
}

variable "pool_id" {
  description = "Pool Proxmox de la VM (vide = aucun pool)"
  type        = string
  default     = ""
}

# --- Stockage ---
variable "datastore_id" {
  description = "Datastore pour le clone, le cloud-init et le disque (vide = celui du template)"
  type        = string
  default     = ""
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

# --- Réseau ---
variable "ip_address" {
  description = "Adresse IPv4 avec masque (ex : 192.168.10.151/24)"
  type        = string
}

variable "bridge" {
  description = "Bridge réseau Proxmox"
  type        = string
}

variable "gateway" {
  description = "Passerelle réseau"
  type        = string
}

variable "dns_servers" {
  description = "Serveurs DNS injectés par cloud-init"
  type        = list(string)
}

variable "dns_domain" {
  description = "Domaine de recherche DNS injecté par cloud-init"
  type        = string
  default     = ""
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
}

# --- Calcul et mémoire ---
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
  description = "Type de CPU Proxmox (qemu64 ou host)"
  type        = string
  default     = "qemu64"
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

variable "qemu_agent_enabled" {
  description = "Activer l'agent QEMU côté Proxmox"
  type        = bool
  default     = true
}

# --- Cloud-init ---
variable "admin_username" {
  description = "Utilisateur admin créé par cloud-init"
  type        = string
  default     = "debian"
}

variable "admin_password" {
  description = "Mot de passe du compte admin cloud-init"
  type        = string
  sensitive   = true
}

variable "admin_ssh_keys" {
  description = "Clés publiques SSH injectées par cloud-init"
  type        = list(string)
  default     = []
}

# --- Démarrage ---
variable "on_boot" {
  description = "Démarrer la VM au boot de Proxmox"
  type        = bool
  default     = true
}

variable "started" {
  description = "Démarrer la VM juste après sa création"
  type        = bool
  default     = false
}
