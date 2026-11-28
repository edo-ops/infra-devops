# Module Terraform `proxmox-vm`

Module réutilisable qui **clone un template Proxmox** et configure une VM Debian 12 (CPU, RAM, réseau, cloud-init, métadonnées). Il ne contient pas de configuration de provider : celle-ci est déclarée dans l'environnement appelant. Aucune valeur propre à un labo n'est figée dans les defaults.

## Utilisation

```hcl
module "docker" {
  source = "../../modules/proxmox-vm"

  name           = "docker"
  vm_id          = 151
  ip_address     = "192.168.10.151/24"
  node_name      = "labo"
  template_vm_id = 9000
  bridge         = "vmbr0"
  gateway        = "192.168.10.254"
  dns_servers    = ["1.1.1.1"]

  admin_password = var.admin_password                              # variable sensible de l'appelant
  admin_ssh_keys = [trimspace(file(pathexpand("~/.ssh/id_ed25519.pub")))]
}
```

Le clone complet conserve le `scsi0` du template. `disk_size_gb > 0` redéclare ce disque pour l'agrandir ; **l'agrandissement du filesystem dans le guest n'est pas automatisé** : à faire manuellement (`growpart` puis `resize2fs`) si cette option est utilisée. `datastore_id` vide signifie « conserver le datastore du template » ; le modifier force la recréation de la VM.

## Entrées

### Obligatoires

| Variable | Type | Description |
|----------|------|-------------|
| `name` | `string` | Nom de la VM dans Proxmox (hostname cloud-init) |
| `vm_id` | `number` | VMID Proxmox (doit être libre) |
| `node_name` | `string` | Nœud Proxmox cible |
| `template_vm_id` | `number` | Template Debian 12 à cloner |
| `ip_address` | `string` | IPv4 avec masque |
| `bridge` | `string` | Bridge réseau Proxmox |
| `gateway` | `string` | Passerelle réseau |
| `dns_servers` | `list(string)` | Serveurs DNS cloud-init |
| `admin_password` | `string` | Mot de passe cloud-init (sensible) |

### Optionnelles

| Variable | Défaut | Description |
|----------|--------|-------------|
| `datastore_id` | `""` | Datastore du clone, du cloud-init et du disque |
| `disk_size_gb` | `0` | Taille de `scsi0` en GiB (`0` = inchangé) |
| `description` | `""` | Description Proxmox |
| `tags` | `[]` | Tags Proxmox |
| `pool_id` | `""` | Pool Proxmox |
| `cores` / `sockets` | `2` / `1` | CPU |
| `cpu_type` | `qemu64` | Type de CPU (`host` possible) |
| `memory_mb` | `4096` | RAM en Mo |
| `vlan_id` | `0` | VLAN Proxmox (`0` = aucun) |
| `network_model` | `virtio` | Modèle de carte réseau |
| `dns_domain` | `""` | Domaine de recherche DNS |
| `qemu_agent_enabled` | `true` | Agent QEMU côté Proxmox |
| `admin_username` | `debian` | Utilisateur cloud-init |
| `admin_ssh_keys` | `[]` | Clés publiques SSH injectées |
| `on_boot` / `started` | `true` / `false` | Démarrage au boot / à la création |

## Sorties

| Output | Description |
|--------|-------------|
| `vm_id` | VMID de la VM créée |
| `name` | Nom de la VM |
| `ip_address` | Adresse IP configurée par cloud-init |

## Utilisateur

[`envs/dev`](../../envs/dev/README.md) — environnement de référence qui déploie `docker` (151, `x.x.x.151/24`).

**Étape suivante :** [Ansible — provisionnement de la VM `docker`](../../../ansible/README.md)
