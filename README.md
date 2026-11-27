# infra-reproductible

Dépôt autonome et reproductible pour déployer une VM `master` sur **n'importe quel Proxmox** avec Terraform. Il contient un environnement (`envs/dev`) et un module réutilisable (`modules/proxmox-vm`), sans state ni secret versionné.

- [Documentation de l'environnement `dev` et commandes détaillées](./envs/dev/README.md)
- [Documentation du module `proxmox-vm`](./modules/proxmox-vm/README.md)

## Prérequis

- Terraform `>= 1.5` (provider `bpg/proxmox ~> 0.78.0`)
- Un Proxmox accessible en HTTPS/API, avec un template Debian 12 à cloner
- Un VMID libre et une IP libre sur le réseau cible
- Un token API Proxmox et un mot de passe cloud-init (fournis uniquement par variables d'environnement)

## Rôle de chaque fichier

Les chemins ci-dessous sont relatifs à la racine du dépôt.

| Fichier | Rôle |
|---------|------|
| `.gitignore` | Exclut `.terraform/`, `.terraform.lock.hcl`, `*.tfstate`, `tfplan` et `terraform.tfvars` pour tout le dépôt. |
| `envs/dev/README.md` | Doc complète de la VM `master` : paramètres, secrets via `TF_VAR_*`, commandes commentées, journal de déploiement. |
| `envs/dev/main.tf` | Appel du module `proxmox-vm` avec les valeurs de `terraform.tfvars`. |
| `envs/dev/provider.tf` | Configuration du provider Proxmox à partir de variables (aucun token codé en dur). |
| `envs/dev/variables.tf` | Déclarations : endpoint, token API (sensible), TLS insecure, mot de passe admin (sensible), paramètres VM/réseau, chemin de la clé publique. |
| `envs/dev/terraform.tfvars.example` | Valeurs d'exemple de toute la configuration Proxmox (à copier en `terraform.tfvars` et adapter). |
| `envs/dev/terraform.tfvars` | Valeurs locales de la cible (non versionné). |
| `envs/dev/versions.tf` | Version Terraform `>= 1.5` et provider `bpg/proxmox ~> 0.78.0`. |
| `envs/dev/outputs.tf` | Expose `vm_id`, `vm_name` et `vm_ip_address`. |
| `modules/proxmox-vm/README.md` | Documentation du module réutilisable (variables, defaults, outputs). |
| `modules/proxmox-vm/main.tf` | Ressource VM : clone complet du template, CPU/RAM, réseau, cloud-init, `on_boot`/`started`. |
| `modules/proxmox-vm/variables.tf` | Paramètres du module (nom, VMID, IP, secrets, valeurs par défaut). |
| `modules/proxmox-vm/outputs.tf` | Sorties du module (`vm_id`, `name`, `ip_address`). |
| `modules/proxmox-vm/versions.tf` | Déclare la source `bpg/proxmox` pour le provider utilisé par le module. |
| `envs/dev/terraform.tfstate` | State local (non versionné) : état réel de la VM et valeurs sensibles. |
| `envs/dev/.terraform/` | Cache local des plugins téléchargés (non versionné). |

## Déploiement rapide

```bash
git clone http://10.15.3.100:3008/edouard/infra-reproductible.git
cd infra-reproductible/envs/dev
cp terraform.tfvars.example terraform.tfvars   # puis adapter à la cible Proxmox
export TF_VAR_proxmox_api_token='root@pam!opencode=<secret>'
export TF_VAR_admin_password='<mot de passe cloud-init>'
terraform init
terraform plan
terraform apply
```

⚠️ Ne jamais réutiliser le `terraform.tfstate` d'un autre Proxmox : chaque cible garde son propre state local (ou un backend distant dédié).

Détail complet des commandes, paramètres et vérifications : [README de l'environnement dev](./envs/dev/README.md).
