# Environnement `dev`

Déploie **une à cinq VMs** sur Proxmox via le module [`proxmox-vm`](../../modules/proxmox-vm/README.md). Toutes les valeurs propres à la cible sont dans `terraform.tfvars` ; les secrets sont fournis par variables d'environnement. Ce fichier est **généré automatiquement** par [`operateur/setup_operateur.sh`](../../operateur/setup_operateur.sh), ou copié depuis `terraform.tfvars.example`.

## Ce qui est créé

Avec la configuration d'exemple :

| Nom | VMID | IP | Rôle |
|-----|------|----|------|
| `master` | 3010 | 10.15.3.10/24 | VM de test du labo |

Le bloc `vms` accepte jusqu'à 5 entrées ; chaque VM a sa propre passerelle, ses DNS, son CPU, sa RAM et sa taille de disque.

## 1. Configuration

```bash
cd /home/debian/infra-reproductible/terraform/envs/dev
cp terraform.tfvars.example terraform.tfvars   # ou laisser le script la générer
```

| Variable | Exemple | Rôle |
|----------|---------|------|
| `proxmox_endpoint` | `https://0.0.0.0:8006/api2/json` | URL de l'API Proxmox (remplacer `0.0.0.0` par la vraie IP) |
| `proxmox_insecure` | `true` | Certificat auto-signé accepté (`false` si certificat valide) |
| `proxmox_node_name` | `labo` | Nœud Proxmox cible |
| `template_vm_id` | `9000` | Template Debian 12 à cloner |
| `bridge` / `vlan_id` | `vmbr0` / `0` | Réseau (`0` si pas de VLAN) |
| `disk_datastore_id` | `local-lvm` | Datastore des disques `scsi0` |
| `admin_username` | `debian` | Utilisateur cloud-init |
| `admin_ssh_public_key_path` | `~/.ssh/id_ed25519.pub` | Clé publique injectée |
| `started` / `on_boot` | `false` / `true` | Démarrage à la création / au boot |
| `vms` | voir `terraform.tfvars.example` | Liste des VMs (1 à 5) |

Chaque élément de `vms` :

```hcl
{
  name         = "worker-1"
  vm_id        = 3011
  ip_address   = "10.15.3.11/24"
  gateway      = "10.15.3.254"
  dns_servers  = ["10.15.3.254"]
  cores        = 2
  memory_mb    = 4096
  disk_size_gb = 40
}
```

Les variables sont validées par Terraform (VMID positif et unique, IPv4 avec masque, VLAN 0-4094, etc.). Le format historique (variables `vm_name`, `vm_id`, `ip_address`, `cores`, `memory_mb`, `gateway`, `dns_servers`) reste accepté lorsque `vms` est vide. **Toutes ces variables ont désormais une valeur par défaut** : `terraform plan` ne repose aucune question sur des valeurs déjà saisies dans le script. Seuls les deux secrets ci-dessous restent obligatoires.

Secrets — jamais dans `terraform.tfvars` ni dans un fichier versionné. Le script les écrit dans `~/.config/infra-reproductible/terraform.env` (droits `600`) :

```bash
source ~/.config/infra-reproductible/terraform.env
# ou manuellement :
export TF_VAR_proxmox_api_token='root@pam!opencode=<secret>'
export TF_VAR_admin_password='<mot de passe cloud-init>'
```

## 2. Déploiement

```bash
terraform init
terraform validate
terraform plan -input=false -out=tfplan
terraform apply tfplan
terraform output vms
```

`-input=false` transforme une éventuelle question en erreur explicite : si Terraform réclame une variable, c'est que `terraform.tfvars` n'est pas dans ce répertoire ou que le fichier de secrets n'a pas été sourcé. Avec les fichiers générés par le script, aucune question n'est posée.

Sortie attendue avec l'exemple : une map indexée par nom, contenant `vm_id`, `name` et `ip_address` pour chaque VM. Les sorties historiques `vm_id`, `vm_name` et `vm_ip_address` renvoient la première VM.

## 3. Vérification

```bash
# sur l'hôte Proxmox
qm status 3010

# depuis la machine de déploiement
ping -c 3 10.15.3.10

# via l'API (exemple avec la configuration de référence)
export PM_TOKEN="$TF_VAR_proxmox_api_token"
curl -sk -H "Authorization: PVEAPIToken=$PM_TOKEN" \
  'https://0.0.0.0:8006/api2/json/nodes/labo/qemu/3010/status/current'
```

Si `started = false`, démarrer manuellement avec `qm start <VMID>`, ou passer `started = true` dans `terraform.tfvars` puis relancer `terraform apply`.

Le fichier d'inventaire Ansible généré par le script se trouve dans [`ansible/inventory/hosts.ini`](../../ansible/inventory/hosts.ini):

```bash
ansible -i ../../ansible/inventory/hosts.ini proxmox_vms -m ping
```

## 4. Reproduire sur un autre Proxmox

1. Cloner ce dépôt et se placer dans l'environnement : `git clone http://10.15.3.100:3008/edouard/infra-reproductible.git && cd infra-reproductible/terraform/envs/dev`.
2. Laisser `setup_operateur.sh` générer `terraform.tfvars`, ou copier l'exemple et adapter toutes les valeurs.
3. Vérifier sur la cible que le template existe, que les VMID et les IP sont libres.
4. Sourcer le fichier de secrets (ou exporter les deux `TF_VAR_*`).
5. Lancer `terraform init && terraform plan && terraform apply`.
6. **Ne pas réutiliser le `terraform.tfstate` d'un autre Proxmox** : chaque cible a son propre state.

⚠️ Le passage du module unique (`module.master`) au `for_each` (`module.vm["<nom>"]`) change les adresses de ressources dans le state : si une VM avait déjà été créée avec l'ancienne version, prévoir `terraform state mv` ou un recreate.

## Commandes utiles (commentées)

```bash
terraform version                    # vérifier >= 1.5
terraform fmt -check                 # contrôle du formatage
terraform plan -detailed-exitcode    # code 0 = aucune différence
terraform output vms                 # toutes les VMs deployees
terraform destroy                    # supprimer les VMs gérées par cet environnement
```

## État et journal

Le state (`terraform.tfstate`), `terraform.tfvars`, `.terraform/` et les plans sont locaux et ignorés par Git. Le lock file `.terraform.lock.hcl` est versionné et fige le provider.

- **2026-11-27** : déploiement de référence de `master` (3010, `10.15.3.10/24`) sur le nœud `labo` : clone du template 9000, 2 vCPU / 4 Go RAM, cloud-init `debian` + clé SSH, VM laissée arrêtée (`started = false`) et vérifiée via l'API Proxmox.
