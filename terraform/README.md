# Terraform — déploiement reproductible

Ce dossier contient **tout** le code Terraform du dépôt : un environnement (`envs/dev`) et un module réutilisable (`modules/proxmox-vm`). Le code ne contient **ni secret ni state** : tout ce qui dépend d'un Proxmox donné est regroupé dans `envs/dev/terraform.tfvars` (non versionné), créé à partir de `terraform.tfvars.example`.

- [Environnement `dev` : paramètres, commandes et vérifications](./envs/dev/README.md)
- [Module `proxmox-vm` : utilisation, variables, outputs](./modules/proxmox-vm/README.md)

## Installation de Terraform

À exécuter sur la **VM opérateur Debian 12** (préparée dans [`operateur/`](../operateur/README.md), avec Gitea configuré selon [`gitea/`](../gitea/README.md)).

### 1. Paquets nécessaires

```bash
sudo apt update
sudo apt install -y wget unzip gnupg ca-certificates lsb-release
```

### 2. Dépôt officiel HashiCorp

```bash
wget -qO- https://apt.releases.hashicorp.com/gpg \
  | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg

echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
https://apt.releases.hashicorp.com $(lsb_release -cs) main" \
  | sudo tee /etc/apt/sources.list.d/hashicorp.list

sudo apt update
sudo apt install -y terraform
terraform version
```

La version installée doit être **>= 1.5** (le provider `bpg/proxmox ~> 0.78.0` est téléchargé ensuite par `terraform init`). Pour épingler une version précise, installer le binaire correspondant depuis <https://releases.hashicorp.com/terraform/> dans `/usr/local/bin/terraform` à la place du paquet apt.

### 3. Clé SSH pour cloud-init

Terraform injecte une clé publique dans les VMs via cloud-init. Si elle n'existe pas déjà sur la VM opératrice :

```bash
mkdir -p ~/.ssh && chmod 700 ~/.ssh
ssh-keygen -t ed25519 -N '' -C 'operateur-terraform' -f ~/.ssh/id_ed25519
cat ~/.ssh/id_ed25519.pub >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
cat ~/.ssh/id_ed25519.pub
```

Le chemin par défaut `~/.ssh/id_ed25519.pub` est celui attendu par `admin_ssh_public_key_path` dans `terraform.tfvars.example` : rien à changer si tu conserves ce chemin. **La clé privée ne doit jamais être versionnée.**

## Démarrage rapide

Prérequis :

- Terraform `>= 1.5` (le provider `bpg/proxmox ~> 0.78.0` est installé par `terraform init`)
- Un Proxmox accessible en HTTPS/API avec un template Debian 12 à cloner
- Un VMID et une IP libres sur le réseau cible
- Un token API Proxmox et un mot de passe cloud-init

```bash
git clone http://10.15.3.100:3008/edouard/infra-reproductible.git
cd infra-reproductible/terraform/envs/dev

cp terraform.tfvars.example terraform.tfvars   # puis éditer selon la cible
export TF_VAR_proxmox_api_token='root@pam!opencode=<secret>'
export TF_VAR_admin_password='<mot de passe cloud-init>'

terraform init
terraform validate
terraform plan
terraform apply
terraform output
```

Le déploiement crée la VM `docker` en clonant le template, avec IP statique, utilisateur `debian`, clé SSH et démarrage contrôlé par `started`/`on_boot`. Les valeurs d'exemple donnent `vm_id = 151`, `vm_name = docker`, `vm_ip_address = x.x.x.151/24`.

## Structure

```text
terraform/
├── envs/dev/                 # environnement : paramètres Proxmox + appel du module
│   ├── main.tf
│   ├── provider.tf
│   ├── variables.tf
│   ├── versions.tf
│   ├── outputs.tf
│   ├── terraform.tfvars.example
│   ├── .terraform.lock.hcl
│   └── README.md
├── modules/proxmox-vm/       # module réutilisable de création de VM
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   ├── versions.tf
│   └── README.md
├── .gitignore
└── README.md                 # ce fichier
```

## Inventaire des fichiers

Les chemins ci-dessous sont relatifs à `terraform/`.

| Fichier | Rôle |
|---------|------|
| `.gitignore` | Exclut state, `terraform.tfvars`, cache `.terraform/`, plans. Le lock file est au contraire versionné. |
| `envs/dev/main.tf` | Appel du module `proxmox-vm` avec les valeurs de `terraform.tfvars`. |
| `envs/dev/provider.tf` | Provider Proxmox configuré par variables (aucun token en dur). |
| `envs/dev/variables.tf` | Déclarations des paramètres et secrets, avec validations. |
| `envs/dev/versions.tf` | Versions Terraform et provider. |
| `envs/dev/outputs.tf` | Sorties `vm_id`, `vm_name`, `vm_ip_address`. |
| `envs/dev/terraform.tfvars.example` | Valeurs Proxmox d'exemple, commentées, à copier et adapter. |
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
