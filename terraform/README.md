# Terraform — Déploiement de la VM docker

## Structure

```text
terraform/
├── envs/dev/                         # environnement de référence (paramètres + appel du module)
│   ├── main.tf                       # appel du module proxmox-vm avec les variables
│   ├── provider.tf                   # connexion à l'API Proxmox (endpoint, token, TLS)
│   ├── variables.tf                  # variables d'entrée et leurs validations
│   ├── versions.tf                   # versions Terraform et provider requises
│   ├── outputs.tf                    # vm_id, vm_name, vm_ip_address, ssh_user
│   ├── terraform.tfvars.example      # modèle de valeurs à copier et adapter
│   ├── .terraform.lock.hcl           # version du provider figée après terraform init
│   └── README.md                     # commandes et vérifications de l'environnement
├── modules/proxmox-vm/               # module réutilisable de création de VM
│   ├── main.tf                       # ressource VM, clone, cloud-init, CPU/RAM et réseau
│   ├── variables.tf                  # paramètres du module (VM, IP, CPU, RAM)
│   ├── outputs.tf                    # valeurs renvoyées à l'environnement appelant
│   ├── versions.tf                   # version du provider attendue par le module
│   └── README.md                     # documentation des variables et outputs
├── .gitignore                        # state, tfvars et .terraform/ non versionnés
└── README.md                         # ce fichier
```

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

> Ne pas confondre avec `~/.ssh/devops_key`, créée sur **Proxmox** à l'étape 1 : elle sert aux connexions depuis Proxmox. `id_ed25519` est la clé de la VM opératrice, utilisée ici par Terraform et à l'étape suivante par Ansible.

## Création de la vm docker

Prérequis :

- Terraform `>= 1.5` (le provider `bpg/proxmox ~> 0.78.0` est installé par `terraform init`)
- Un Proxmox accessible en HTTPS/API avec un template Debian 12 à cloner
- Un VMID et une IP libres sur le réseau cible
- Un token API Proxmox (créer un API token avec ID : terraform puis donner lui le role Administrateur)
- un mot de passe cloud-init (mdp debian créer avec le template)


Renseigner les paramètres de la vm docker dans le fichiers des variables :
```bash
cd ~/infra-devops/terraform/envs/dev
cp terraform.tfvars.example terraform.tfvars
nano terraform.tfvars          # puis éditer selon la cible
```

Sécuriser l'enregistrement des clés :
```bash
export TF_VAR_proxmox_api_token='root@pam!terraform=<secret>'
export TF_VAR_admin_password='<mot de passe cloud-init>'
```

Lancer le déploiement :
```bash
terraform init
terraform validate
terraform plan      # sans -out : évite d'écrire des secrets sur le disque
terraform apply
terraform output
```

L'adresse de Proxmox se renseigne avec `proxmox_host` (IP ou FQDN), `proxmox_port` (8006 par défaut) et `proxmox_scheme` (`https` par défaut) dans `terraform.tfvars` ; le provider construit l'URL `https://<host>:<port>/api2/json`.

Le déploiement crée la VM `docker` en clonant le template, avec IP statique, utilisateur `debian`, clé SSH et démarrage contrôlé par `started`/`on_boot`. Les valeurs d'exemple donnent `vm_id = 151`, `vm_name = docker`, `vm_ip_address = x.x.x.151/24`. Les paramètres avancés (datastore, taille de disque, CPU/sockets, agent QEMU, DNS, tags, pool, description) sont documentés dans [`envs/dev/README.md`](./envs/dev/README.md) et [`modules/proxmox-vm/README.md`](./modules/proxmox-vm/README.md).


### Votre VM docker est prête, vous pouvez la démarrer



## Inventaire des fichiers

Les chemins ci-dessous sont relatifs à `terraform/`.

| Fichier | Rôle |
|---------|------|
| `.gitignore` | Exclut state, `terraform.tfvars`, cache `.terraform/`, plans. Le lock file est au contraire versionné. |
| `envs/dev/main.tf` | Appel du module `proxmox-vm` avec les valeurs de `terraform.tfvars`. |
| `envs/dev/provider.tf` | Provider Proxmox configuré par variables (aucun token en dur). |
| `envs/dev/variables.tf` | Déclarations des paramètres (hôte/port/schéma Proxmox, VM, réseau, stockage, CPU, cloud-init) et secrets, avec validations. |
| `envs/dev/versions.tf` | Versions Terraform et provider. |
| `envs/dev/outputs.tf` | Sorties `vm_id`, `vm_name`, `vm_ip_address`. |
| `envs/dev/terraform.tfvars.example` | Valeurs Proxmox d'exemple, commentées, à copier et adapter. |
| `envs/dev/terraform.tfvars` | Valeurs locales de la cible (non versionné). |
| `envs/dev/.terraform.lock.hcl` | Version exacte du provider figée (versionné). |
| `envs/dev/terraform.tfstate` | State local (non versionné), créé au premier `apply` : état de la VM `docker`. |
| `modules/proxmox-vm/main.tf` | Ressource VM : clone, CPU/RAM, réseau, cloud-init, démarrage. |
| `modules/proxmox-vm/variables.tf` | Paramètres du module et valeurs par défaut. |
| `modules/proxmox-vm/outputs.tf` | Sorties du module. |
| `modules/proxmox-vm/versions.tf` | Source du provider `bpg/proxmox` pour le module. |

## Configuration et sécurité

- **Secrets** : uniquement via `TF_VAR_proxmox_api_token` et `TF_VAR_admin_password` ; jamais dans les fichiers versionnés.
- **Valeurs d'environnement** : `terraform.tfvars` est local et ignoré par Git ; l'exemple est versionné et commenté.
- **State** : local à `envs/dev`, non versionné. Ne jamais réutiliser le state d'un autre Proxmox ; pour un usage partagé, configurer un backend distant dédié.
- **Plans** : ne pas utiliser `terraform plan -out=tfplan` sur un poste partagé : même ignoré par Git, un plan stocke les variables sensibles de façon récupérable via `terraform show -json tfplan`.
- **Provider** : `.terraform.lock.hcl` est versionné pour garantir la même version de provider sur toutes les machines ; le module déclare la même contrainte `~> 0.78.0`.
- **Recréation** : `vm_id` et `datastore_id` sont des attributs qui forcent la création d'une nouvelle VM s'ils sont modifiés après le premier `apply`.

**Étape suivante :** [Ansible — provisionnement de la VM `docker`](../ansible/README.md)
