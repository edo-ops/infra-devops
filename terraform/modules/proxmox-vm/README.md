# Module Terraform `proxmox-vm`

Module réutilisable qui **clone un template Proxmox** et configure une VM Debian 12 (CPU, RAM, disque, réseau, cloud-init). Il ne contient pas de provider : celui-ci est déclaré dans l'environnement appelant.

## Utilisation

```hcl
module "master" {
  source = "../../modules/proxmox-vm"

  name           = "master"
  vm_id          = 3010
  ip_address     = "10.15.3.10/24"
  node_name      = "labo"
  template_vm_id = 9000

  admin_password = var.admin_password                              # variable sensible de l'appelant
  admin_ssh_keys = [trimspace(file(pathexpand("~/.ssh/id_ed25519.pub")))]
}
```

Le clone complet conserve le `scsi0` du template ; le module redéclare ce disque uniquement pour appliquer `disk_size_gb` (et `disk_datastore_id`).

## Entrées

### Obligatoires

| Variable | Type | Description |
|----------|------|-------------|
| `name` | `string` | Nom de la VM dans Proxmox |
| `vm_id` | `number` | VMID Proxmox (doit être libre) |
| `ip_address` | `string` | IPv4 avec masque, ex. `10.15.3.10/24` |
| `admin_password` | `string` | Mot de passe cloud-init (sensible) |

### Optionnelles (valeurs par défaut du labo)

| Variable | Défaut | Description |
|----------|--------|-------------|
| `node_name` | `labo` | Nœud Proxmox |
| `template_vm_id` | `9000` | Template Debian 12 |
| `cores` / `sockets` | `2` / `1` | CPU |
| `memory_mb` | `4096` | RAM |
| `disk_size_gb` | `40` | Taille du disque `scsi0` en Go |
| `disk_datastore_id` | `local-lvm` | Datastore du disque |
| `bridge` / `vlan_id` | `vmbr1` / `3` | Réseau |
| `gateway` / `dns_servers` | `10.15.3.254` | Passerelle et DNS |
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

[`envs/dev`](../../envs/dev/README.md) — environnement de référence qui déploie une à cinq VMs via un `for_each` sur le bloc `vms`.
