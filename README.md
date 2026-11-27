# infra-reproductible

Dépôt Terraform **autonome et reproductible** pour déployer une VM `master` sur n'importe quel Proxmox.

Principe : le code ne contient **ni secret ni state**. Tout ce qui dépend d'un Proxmox donné est regroupé dans `envs/dev/terraform.tfvars` (non versionné), créé à partir de `terraform.tfvars.example`.

## Démarrage rapide

Prérequis :

- Terraform `>= 1.5` (le provider `bpg/proxmox ~> 0.78.0` est installé par `terraform init`)
- Un Proxmox accessible en HTTPS/API avec un template Debian 12 à cloner
- Un VMID et une IP libres sur le réseau cible
- Un token API Proxmox et un mot de passe cloud-init

```bash
git clone http://10.15.3.100:3008/edouard/infra-reproductible.git
cd infra-reproductible/envs/dev

cp terraform.tfvars.example terraform.tfvars   # puis éditer selon la cible
export TF_VAR_proxmox_api_token='root@pam!opencode=<secret>'
export TF_VAR_admin_password='<mot de passe cloud-init>'

terraform init
terraform validate
terraform plan
terraform apply
terraform output
```

Le déploiement crée une VM clonée depuis le template, avec IP statique, utilisateur `debian`, clé SSH et démarrage contrôlé par `started`/`on_boot`. Les valeurs d'exemple donnent `vm_id = 3010`, `vm_name = master`, `vm_ip_address = 10.15.3.10/24`.

## Structure

```text
.
├── envs/dev/                 # environnement : paramètres Proxmox + appel du module
│   ├── main.tf
│   ├── provider.tf
│   ├── variables.tf
│   ├── versions.tf
│   ├── outputs.tf
│   ├── terraform.tfvars.example
│   └── README.md
├── modules/proxmox-vm/       # module réutilisable de création de VM
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   ├── versions.tf
│   └── README.md
├── .gitignore
└── README.md
```

## Inventaire des fichiers

| Fichier | Rôle |
|---------|------|
| `.gitignore` | Exclut state, `terraform.tfvars`, cache `.terraform/`, plans. Le lock file est au contraire versionné. |
| `envs/dev/main.tf` | Appel du module `proxmox-vm` avec les valeurs de `terraform.tfvars`. |
| `envs/dev/provider.tf` | Provider Proxmox configuré par variables (aucun token en dur). |
| `envs/dev/variables.tf` | Déclarations des paramètres et secrets, avec validations. |
| `envs/dev/versions.tf` | Versions Terraform et provider. |
| `envs/dev/outputs.tf` | Sorties `vm_id`, `vm_name`, `vm_ip_address`. |
| `envs/dev/terraform.tfvars.example` | Valeurs Proxmox d'example, commentées, à copier et adapter. |
| `envs/dev/terraform.tfvars` | Valeurs locales de la cible (non versionné). |
| `envs/dev/.terraform.lock.hcl` | Version exacte du provider figée (versionné). |
| `envs/dev/terraform.tfstate` | State local (non versionné) : état réel de la VM et valeurs sensibles. |
| `modules/proxmox-vm/main.tf` | Ressource VM : clone, CPU/RAM, réseau, cloud-init, démarrage. |
| `modules/proxmox-vm/variables.tf` | Paramètres du module et valeurs par défaut. |
| `modules/proxmox-vm/outputs.tf` | Sorties du module. |
| `modules/proxmox-vm/versions.tf` | Source du provider `bpg/proxmox` pour le module. |

## Configuration et sécurité

- **Secrets** : uniquement via `TF_VAR_proxmox_api_token` et `TF_VAR_admin_password` ; jamais dans les fichiers versionnés.
- **Valeurs d'environnement** : `terraform.tfvars` est local et ignoré par Git ; l'exemple est versionné et commenté.
- **State** : local à `envs/dev`, non versionné. Ne jamais réutiliser le state d'un autre Proxmox ; pour un usage partagé, configurer un backend distant dédié.
- **Provider** : `.terraform.lock.hcl` est versionné pour garantir la même version de provider sur toutes les machines.

## Documentation détaillée

- [Environnement `dev` : paramètres, commandes et vérifications](./envs/dev/README.md)
- [Module `proxmox-vm` : utilisation, variables, outputs](./modules/proxmox-vm/README.md)
