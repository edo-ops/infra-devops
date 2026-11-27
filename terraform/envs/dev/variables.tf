# =============================================================================
# Variables de l'environnement dev.
#
# Toutes les variables non sensibles ont une valeur par défaut : terraform plan
# ne repose aucune question, même si terraform.tfvars n'est pas (encore) chargé.
# Le bloc `vms` généré par operateur/setup_operateur.sh prend toujours le pas sur
# les variables historiques (une seule VM), conservées pour compatibilité.
#
# Les deux seules variables sans défaut sont les secrets : ils doivent être
# fournis par TF_VAR_proxmox_api_token / TF_VAR_admin_password (voir le fichier
# ~/.config/infra-reproductible/terraform.env généré par le script).
# =============================================================================

variable "proxmox_endpoint" {
  description = "URL de l'API Proxmox cible"
  type        = string
  default     = "https://0.0.0.0:8006/api2/json" # remplacer 0.0.0.0 par la vraie IP

  validation {
    condition     = can(regex("^https?://", var.proxmox_endpoint))
    error_message = "proxmox_endpoint doit commencer par http:// ou https://."
  }
}

variable "proxmox_api_token" {
  description = "Token API Proxmox (root@pam!user=secret), fourni via TF_VAR_proxmox_api_token"
  type        = string
  sensitive   = true
  # Pas de défaut volontaire : secret jamais écrit dans le dépôt.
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
  # Pas de défaut volontaire : secret jamais écrit dans le dépôt.
}

variable "admin_ssh_public_key_path" {
  description = "Chemin de la clé publique SSH à injecter dans les VMs"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "proxmox_node_name" {
  description = "Nœud Proxmox qui héberge les VMs"
  type        = string
  default     = "labo"

  validation {
    condition     = length(trimspace(var.proxmox_node_name)) > 0
    error_message = "proxmox_node_name ne doit pas etre vide."
  }
}

variable "template_vm_id" {
  description = "VMID du template Debian 12 à cloner"
  type        = number
  default     = 9000

  validation {
    condition     = var.template_vm_id > 0
    error_message = "template_vm_id doit etre un entier positif."
  }
}

variable "bridge" {
  description = "Bridge réseau Proxmox"
  type        = string
  default     = "vmbr0"

  validation {
    condition     = length(trimspace(var.bridge)) > 0
    error_message = "bridge ne doit pas etre vide."
  }
}

variable "vlan_id" {
  description = "VLAN Proxmox (0 si aucun)"
  type        = number
  default     = 0

  validation {
    condition     = var.vlan_id >= 0 && var.vlan_id <= 4094
    error_message = "vlan_id doit etre compris entre 0 et 4094."
  }
}

variable "started" {
  description = "Démarrer les VMs juste après leur création"
  type        = bool
  default     = false
}

variable "on_boot" {
  description = "Démarrer les VMs au boot de Proxmox"
  type        = bool
  default     = true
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

# -----------------------------------------------------------------------------
# Format multi-VM (utilisé par défaut dès que la liste est non vide).
# Généré par operateur/setup_operateur.sh dans terraform.tfvars.
# -----------------------------------------------------------------------------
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

# -----------------------------------------------------------------------------
# Variables historiques (une seule VM) : conservées pour compatibilité avec les
# anciens terraform.tfvars. Elles ont désormais des défauts pour ne plus jamais
# déclencher de question interactive. Le bloc `vms` les remplace dès qu'il est
# renseigné ; ces valeurs ne servent que de repli si `vms` est vide.
# -----------------------------------------------------------------------------
variable "vm_name" {
  description = "[déprécié] Nom de la VM unique (repli si vms est vide)"
  type        = string
  default     = "master"

  validation {
    condition     = length(trimspace(var.vm_name)) > 0
    error_message = "vm_name ne doit pas etre vide."
  }
}

variable "vm_id" {
  description = "[déprécié] VMID de la VM unique (repli si vms est vide)"
  type        = number
  default     = 3010

  validation {
    condition     = var.vm_id > 0
    error_message = "vm_id doit etre un entier positif."
  }
}

variable "ip_address" {
  description = "[déprécié] IP avec masque de la VM unique (repli si vms est vide)"
  type        = string
  default     = "10.15.3.10/24"

  validation {
    condition     = can(regex("^[0-9]{1,3}(\\.[0-9]{1,3}){3}/[0-9]{1,2}$", var.ip_address))
    error_message = "ip_address doit etre une IPv4 avec masque, ex : 10.15.3.10/24."
  }
}

variable "cores" {
  description = "[déprécié] vCPU de la VM unique (repli si vms est vide)"
  type        = number
  default     = 2

  validation {
    condition     = var.cores > 0
    error_message = "cores doit etre superieur a 0."
  }
}

variable "memory_mb" {
  description = "[déprécié] RAM en Mo de la VM unique (repli si vms est vide)"
  type        = number
  default     = 4096

  validation {
    condition     = var.memory_mb >= 512
    error_message = "memory_mb doit etre au moins 512 Mo."
  }
}

variable "gateway" {
  description = "[déprécié] Passerelle de la VM unique (repli si vms est vide)"
  type        = string
  default     = "10.15.3.254"

  validation {
    condition     = can(regex("^[0-9]{1,3}(\\.[0-9]{1,3}){3}$", var.gateway))
    error_message = "gateway doit etre une adresse IPv4, ex : 10.15.3.254."
  }
}

variable "dns_servers" {
  description = "[déprécié] DNS de la VM unique (repli si vms est vide)"
  type        = list(string)
  default     = ["10.15.3.254"]

  validation {
    condition     = length(var.dns_servers) > 0
    error_message = "dns_servers doit contenir au moins une adresse."
  }
}

variable "disk_size_gb" {
  description = "[déprécié] Taille du disque de la VM unique (repli si vms est vide)"
  type        = number
  default     = 40
}
