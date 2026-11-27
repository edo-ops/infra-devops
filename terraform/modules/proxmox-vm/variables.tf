variable "name" {
  description = "Nom de la VM dans Proxmox"
  type        = string
}

variable "vm_id" {
  description = "ID Proxmox de la VM"
  type        = number
}

variable "ip_address" {
  description = "Adresse IPv4 avec masque (ex : 10.15.3.10/24)"
  type        = string
}

variable "admin_password" {
  description = "Mot de passe du compte admin cloud-init"
  type        = string
  sensitive   = true
}

variable "node_name" {
  description = "Nœud Proxmox cible"
  type        = string
  default     = "labo"
}

variable "template_vm_id" {
  description = "VMID du template Debian 12 à cloner"
  type        = number
  default     = 9000
}

variable "cores" {
  description = "Nombre de cœurs CPU"
  type        = number
  default     = 2
}

variable "sockets" {
  description = "Nombre de sockets CPU"
  type        = number
  default     = 1
}

variable "memory_mb" {
  description = "Mémoire RAM en Mo"
  type        = number
  default     = 4096
}

variable "disk_size_gb" {
  description = "Taille du disque scsi0 en Go (redimensionne le disque cloné)"
  type        = number
  default     = 40

  validation {
    condition     = var.disk_size_gb > 0
    error_message = "disk_size_gb doit etre superieur a 0."
  }
}

variable "disk_datastore_id" {
  description = "Datastore du disque scsi0"
  type        = string
  default     = "local-lvm"
}

variable "bridge" {
  description = "Bridge réseau Proxmox"
  type        = string
  default     = "vmbr1"
}

variable "vlan_id" {
  description = "VLAN Proxmox"
  type        = number
  default     = 3
}

variable "gateway" {
  description = "Passerelle réseau"
  type        = string
  default     = "10.15.3.254"
}

variable "dns_servers" {
  description = "Serveurs DNS injectés par cloud-init"
  type        = list(string)
  default     = ["10.15.3.254"]
}

variable "admin_username" {
  description = "Utilisateur admin créé par cloud-init"
  type        = string
  default     = "debian"
}

variable "admin_ssh_keys" {
  description = "Clés publiques SSH injectées par cloud-init"
  type        = list(string)
  default     = []
}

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
