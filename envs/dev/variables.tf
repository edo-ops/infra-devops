variable "proxmox_endpoint" {
  description = "URL de l'API Proxmox cible (voir terraform.tfvars.example)"
  type        = string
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
}

variable "vm_id" {
  description = "VMID Proxmox (doit être libre sur la cible)"
  type        = number
}

variable "ip_address" {
  description = "Adresse IPv4 avec masque"
  type        = string
}

variable "proxmox_node_name" {
  description = "Nœud Proxmox qui héberge la VM"
  type        = string
}

variable "template_vm_id" {
  description = "VMID du template Debian 12 à cloner"
  type        = number
}

variable "cores" {
  description = "Nombre de cœurs CPU"
  type        = number
}

variable "memory_mb" {
  description = "Mémoire RAM en Mo"
  type        = number
}

variable "bridge" {
  description = "Bridge réseau Proxmox"
  type        = string
}

variable "vlan_id" {
  description = "VLAN Proxmox (0 si aucun)"
  type        = number
}

variable "gateway" {
  description = "Passerelle réseau"
  type        = string
}

variable "dns_servers" {
  description = "Serveurs DNS injectés par cloud-init"
  type        = list(string)
}

variable "started" {
  description = "Démarrer la VM juste après sa création"
  type        = bool
}

variable "on_boot" {
  description = "Démarrer la VM au boot de Proxmox"
  type        = bool
}
