# L'URL de l'API est construite à partir de l'adresse, du port et du schéma,
# afin que l'hôte Proxmox soit une variable simple à renseigner.
provider "proxmox" {
  endpoint  = "${var.proxmox_scheme}://${var.proxmox_host}:${var.proxmox_port}/api2/json"
  api_token = var.proxmox_api_token
  insecure  = var.proxmox_insecure
}
