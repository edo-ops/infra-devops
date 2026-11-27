# Terraform - Environnement `dev`

Environnement autonome du dépôt `infra-reproductible`. Il déploie une VM `master` sur Proxmox via le module réutilisable [`modules/proxmox-vm`](../../modules/proxmox-vm/README.md).

Toutes les valeurs propres à un Proxmox donné (endpoint, nœud, template, VMID, réseau, taille) sont regroupées dans `terraform.tfvars.example` : copier ce fichier en `terraform.tfvars` et l'adapter à la cible. Les secrets ne sont jamais écrits dans les fichiers.

## Ressource déployée

| Nom | VMID | IP | Rôle |
|-----|------|----|------|
| `master` | 3010 | 10.15.3.10/24 | VM d'entraînement du nouveau labo |

Ces valeurs sont celles de l'environnement de référence ; elles sont définies dans `terraform.tfvars.example` et peuvent être changées pour une autre cible.

## Configuration

```bash
cd /home/debian/infra-reproductible/envs/dev
cp terraform.tfvars.example terraform.tfvars   # puis éditer terraform.tfvars selon la cible
```

| Variable | Valeur d'exemple | Rôle |
|----------|------------------|------|
| `proxmox_endpoint` | `https://10.15.1.200:8006/api2/json` | URL de l'API Proxmox cible |
| `proxmox_insecure` | `true` | Accepter le certificat auto-signé (passer à `false` avec un certificat valide) |
| `vm_name` | `master` | Nom de la VM |
| `vm_id` | `3010` | VMID Proxmox (doit être libre) |
| `ip_address` | `10.15.3.10/24` | IPv4 statique configurée par cloud-init |
| `proxmox_node_name` | `labo` | Nœud Proxmox qui héberge la VM |
| `template_vm_id` | `9000` | Template Debian 12 à cloner |
| `cores` / `memory_mb` | `2` / `4096` | CPU et RAM |
| `bridge` / `vlan_id` | `vmbr1` / `3` | Réseau Proxmox (`0` si pas de VLAN) |
| `gateway` / `dns_servers` | `10.15.3.254` | Passerelle et DNS |
| `started` / `on_boot` | `false` / `true` | Démarrage à la création / au boot de Proxmox |
| `admin_ssh_public_key_path` | `~/.ssh/id_ed25519.pub` | Clé publique injectée dans le compte cloud-init |

Secrets (jamais dans `terraform.tfvars` ni dans un fichier versionné) :

```bash
export TF_VAR_proxmox_api_token='root@pam!opencode=<secret>'
export TF_VAR_admin_password='<mot de passe cloud-init>'
```

## Déploiement

```bash
cd /home/debian/infra-reproductible/envs/dev
terraform init
terraform fmt -check
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
terraform output
```

Sorties attendues : `vm_id = 3010`, `vm_name = master`, `vm_ip_address = 10.15.3.10/24` (avec la configuration d'exemple).

## Reproduire sur un autre Proxmox

1. Cloner ce dépôt (module `modules/proxmox-vm` + environnement `envs/dev`).
2. Dans `envs/dev`, copier `terraform.tfvars.example` en `terraform.tfvars` et adapter **toutes** les valeurs : endpoint, `proxmox_insecure`, nœud, VMID du template, VMID cible, IP/masque, gateway, DNS, bridge, VLAN, CPU/RAM, `started`/`on_boot` et chemin de la clé publique.
3. Vérifier sur la cible que le template existe, que le VMID choisi est libre et que l'IP n'est pas déjà utilisée.
4. Exporter les deux secrets via `TF_VAR_proxmox_api_token` et `TF_VAR_admin_password`.
5. Lancer `terraform init && terraform plan && terraform apply`.
6. **Ne pas réutiliser le `terraform.tfstate` d'un autre Proxmox** : chaque cible garde son propre state local (ou un backend distant dédié).

Prérequis logiciels : Terraform `>= 1.5` et provider `bpg/proxmox ~> 0.78.0`.

## Vérification

```bash
# depuis l'hôte Proxmox
qm status 3010

# depuis la machine d'automatisation
ping -c 3 10.15.3.10

# via l'API Proxmox (token réutilisé sans l'afficher)
export PM_TOKEN="$TF_VAR_proxmox_api_token"
curl -sk -H "Authorization: PVEAPIToken=$PM_TOKEN" \
  'https://10.15.1.200:8006/api2/json/nodes/labo/qemu/3010/status/current'
curl -sk -H "Authorization: PVEAPIToken=$PM_TOKEN" \
  'https://10.15.1.200:8006/api2/json/nodes/labo/qemu/3010/config'
```

Démarrage manuel si `started = false` : `qm start 3010` sur Proxmox (ou passer `started = true` dans `terraform.tfvars` puis `terraform apply`).

## État

Le state est local à ce dossier (`terraform.tfstate`, ignoré par Git), tout comme `terraform.tfvars`, le cache `.terraform/` et les plans. Pour un usage partagé, migrer vers un backend distant dédié à l'environnement.

## Commandes de référence (commentées)

### 1. Contrôles avant déploiement

```bash
terraform version                    # vérifier la version (>= 1.5)
ping -c 1 -W 1 10.15.3.10            # vérifier que l'IP cible est libre
qm list                              # sur Proxmox : vérifier que le VMID est libre
```

### 2. Configuration et secrets

```bash
cp terraform.tfvars.example terraform.tfvars          # valeurs propres à la cible
export TF_VAR_proxmox_api_token='root@pam!opencode=<secret>'
export TF_VAR_admin_password='<mot de passe cloud-init>'
```

### 3. Initialisation et validation

```bash
cd /home/debian/infra-reproductible/envs/dev
terraform init -no-color             # installe bpg/proxmox et charge le module local
terraform fmt -check -no-color       # contrôle du formatage
terraform validate -no-color         # valide le HCL
```

### 4. Planification, apply et contrôle d'idempotence

```bash
terraform plan -out=tfplan -no-color           # 1 ressource à créer : VM 3010
terraform apply -auto-approve -no-color tfplan
terraform output -no-color                     # vm_id=3010, vm_name=master, vm_ip=10.15.3.10/24
terraform plan -detailed-exitcode -no-color    # code 0 : aucune différence
```

### 5. Récupération du code sur une autre machine

```bash
git clone http://10.15.3.100:3008/edouard/infra-reproductible.git
cd infra-reproductible/envs/dev
# puis : copier/adapter terraform.tfvars, exporter les secrets, terraform init/plan/apply
```

## Journal de déploiement

- **2026-11-27** : déploiement de la VM `master` (VMID 3010, `10.15.3.10/24`) sur le nœud `labo` via `terraform apply`. Clone complet du template 9000, 2 vCPU / 4 Go RAM, cloud-init `debian` avec clé SSH, VM laissée arrêtée (`started = false`) et vérifiée via l'API Proxmox.
