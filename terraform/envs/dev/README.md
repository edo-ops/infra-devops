# Environnement `dev`

Déploie la VM `docker` sur Proxmox via le module [`proxmox-vm`](../../modules/proxmox-vm/README.md). Toutes les valeurs propres à la cible sont dans `terraform.tfvars` ; les secrets sont fournis par variables d'environnement.

## Ce qui est créé

Avec la configuration d'exemple :

| Nom | VMID | IP | Rôle |
|-----|------|----|------|
| `docker` | 151 | x.x.x.151/24 | VM qui hébergera les conteneurs |

Le clone complet du template apporte son disque `scsi0` ; cloud-init configure l'utilisateur `debian`, son mot de passe et sa clé SSH, ainsi que le réseau (IP, gateway, DNS).

## 1. Configuration

```bash
cd /home/debian/infra-devops/terraform/envs/dev
cp terraform.tfvars.example terraform.tfvars   # puis adapter à la cible
```

### Accès à Proxmox

| Variable | Exemple | Rôle |
|----------|---------|------|
| `proxmox_host` | `x.x.x.x` | IP ou FQDN du serveur, sans `http://` ni port |
| `proxmox_port` | `8006` | Port de l'API Proxmox |
| `proxmox_scheme` | `https` | `https` ou `http` |
| `proxmox_insecure` | `true` | Certificat auto-signé accepté (`false` si certificat valide) |

L'URL appelée par le provider est construite automatiquement : `https://<proxmox_host>:<proxmox_port>/api2/json`.

### VM et cloud-init

| Variable | Exemple | Rôle |
|----------|---------|------|
| `vm_name` / `vm_id` | `docker` / `151` | Nom et VMID (libres sur la cible). Le nom sert aussi de hostname |
| `ip_address` | `x.x.x.151/24` | IPv4 statique avec masque (validée par `cidrnetmask`) |
| `proxmox_node_name` | `labo` | Nœud Proxmox cible |
| `template_vm_id` | `9000` | Template Debian 12 à cloner |
| `datastore_id` | `""` | Datastore du clone/cloud-init/disque ; vide = celui du template |
| `disk_size_gb` | `0` | `0` = taille du template ; sinon taille de `scsi0` en GiB |
| `description` / `tags` / `pool_id` | voir exemple | Métadonnées Proxmox |
| `admin_username` | `debian` | Utilisateur créé par cloud-init |
| `admin_ssh_public_key_path` | `~/.ssh/id_ed25519.pub` | Clé publique injectée |
| `cores` / `sockets` / `cpu_type` | `2` / `1` / `qemu64` | CPU (`host` possible) |
| `memory_mb` | `4096` | RAM en Mo |
| `bridge` / `vlan_id` / `network_model` | `vmbr0` / `0` / `virtio` | Carte réseau |
| `gateway` / `dns_servers` / `dns_domain` | `x.x.x.254` / `1.1.1.1` / `""` | Réseau cloud-init |
| `qemu_agent_enabled` | `true` | Agent QEMU côté Proxmox |
| `started` / `on_boot` | `false` / `true` | Démarrage à la création / au boot |

`vm_id` et `clone.datastore_id` sont des champs qui forcent la recréation de la VM s'ils changent : à définir correctement avant le premier `apply`.

Secrets — jamais dans `terraform.tfvars` ni dans un fichier versionné :

```bash
export TF_VAR_proxmox_api_token='root@pam!terraform=<secret>'
export TF_VAR_admin_password='<mot de passe cloud-init>'
```

## 2. Déploiement

```bash
terraform init
terraform validate
terraform plan                 # sans -out : évite d'écrire des secrets sur le disque
terraform apply
terraform output
```

Sorties attendues avec l'exemple : `vm_id = 151`, `vm_name = docker`, `vm_ip_address = x.x.x.151/24`, `ssh_user = debian`. Les deux dernières sorties sont prévues pour alimenter l'inventaire Ansible de l'étape 4.

Le state est vierge au départ : le premier `apply` crée uniquement la VM `docker`. Ne jamais copier un `terraform.tfstate` depuis un autre Proxmox.

## 3. Vérification

Remplacer `x.x.x.x`, `NOEUD` et `IP-VM-DOCKER` par les valeurs retenues dans `terraform.tfvars`.

```bash
# sur l'hôte Proxmox
qm status 151

# depuis la machine de déploiement
ping -c 3 IP-VM-DOCKER

# via l'API
export PM_TOKEN="$TF_VAR_proxmox_api_token"
curl -sk -H "Authorization: PVEAPIToken=$PM_TOKEN" \
  "https://x.x.x.x:8006/api2/json/nodes/NOEUD/qemu/151/status/current"
curl -sk -H "Authorization: PVEAPIToken=$PM_TOKEN" \
  "https://x.x.x.x:8006/api2/json/nodes/NOEUD/qemu/151/config"
```

Si `started = false`, démarrer manuellement avec `qm start 151`, ou passer `started = true` dans `terraform.tfvars` puis relancer `terraform apply`.

## 4. Reproduire sur un autre Proxmox

1. Cloner ce dépôt et se placer dans l'environnement : `git clone http://IP-GITEA:3008/LOGIN-GITEA/infra-devops.git && cd infra-devops/terraform/envs/dev`.
2. Copier `terraform.tfvars.example` en `terraform.tfvars` et adapter toutes les valeurs : hôte/port/schéma, TLS, nœud, template, VMID, IP/masque, gateway, DNS, bridge, VLAN, CPU/RAM, disque, tags, démarrage et clé publique.
3. Vérifier sur la cible que le template existe, que le VMID et l'IP sont libres.
4. Exporter les deux secrets via `TF_VAR_*`.
5. Lancer `terraform init`, `terraform validate`, `terraform plan`, `terraform apply`.
6. **Ne pas réutiliser le `terraform.tfstate` d'un autre Proxmox** : chaque cible a son propre state (ou un backend distant dédié).

## Commandes utiles (commentées)

```bash
terraform version                    # vérifier >= 1.5
terraform fmt -check -recursive       # contrôle du formatage
terraform plan -detailed-exitcode     # code 0 = aucune différence
terraform output                     # vm_id, vm_name, vm_ip_address, ssh_user
terraform destroy                    # supprimer la VM gérée par cet environnement
```

## État local

Le state (`terraform.tfstate`), `terraform.tfvars`, `.terraform/` et les plans sont locaux et ignorés par Git. Le lock file `.terraform.lock.hcl` est versionné et fige le provider. Aucun state n'est fourni : il sera créé par le premier `terraform apply`.

**Étape suivante :** [Ansible — provisionnement de la VM `docker`](../../../ansible/README.md)
