# Module Terraform `proxmox-vm`

Module réutilisable qui clone un template Proxmox et configure réseau/cloud-init d'une VM Debian 12.

## Utilisation

```hcl
module "master" {
  source = "../../modules/proxmox-vm"

  name           = "master"
  vm_id          = 3010
  ip_address     = "10.15.3.10/24"
  admin_password = var.admin_password
}
```

Le provider `proxmox` est déclaré dans l'environnement appelant, pas dans le module.

## Variables principales

| Variable | Défaut | Description |
|----------|--------|-------------|
| `name` | — | Nom de la VM |
| `vm_id` | — | ID Proxmox |
| `ip_address` | — | IPv4 avec masque |
| `admin_password` | — | Mot de passe cloud-init (sensible, à fournir via `TF_VAR_`) |
| `node_name` | `labo` | Nœud Proxmox |
| `template_vm_id` | `9000` | Template Debian 12 |
| `cores` / `sockets` | `2` / `1` | CPU |
| `memory_mb` | `4096` | RAM |
| `bridge` / `vlan_id` | `vmbr1` / `3` | Réseau |
| `gateway` / `dns_servers` | `10.15.3.254` | Réseau |
| `admin_username` | `debian` | Utilisateur cloud-init |
| `admin_ssh_keys` | `[]` | Clés publiques SSH injectées |
| `on_boot` / `started` | `true` / `false` | Démarrage |

## Outputs

`vm_id`, `name`, `ip_address`.

## Environnements utilisateurs

- [`envs/dev`](../../envs/dev/README.md) — VM `master` (3010, 10.15.3.10)
