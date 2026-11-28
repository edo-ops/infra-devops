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
cd /home/debian/infra-reproductible/terraform/envs/dev
cp terraform.tfvars.example terraform.tfvars   # puis adapter à la cible
```

| Variable | Exemple | Rôle |
|----------|---------|------|
| `proxmox_endpoint` | `https://x.x.x.x:8006/api2/json` | URL de l'API Proxmox |
| `proxmox_insecure` | `true` | Certificat auto-signé accepté (`false` si certificat valide) |
| `vm_name` / `vm_id` | `docker` / `151` | Nom et VMID (libre sur la cible) |
| `ip_address` | `x.x.x.151/24` | IPv4 statique |
| `proxmox_node_name` | `labo` | Nœud Proxmox cible |
| `template_vm_id` | `9000` | Template Debian 12 à cloner |
| `cores` / `memory_mb` | `2` / `4096` | CPU et RAM |
| `bridge` / `vlan_id` | `vmbr0` / `0` | Réseau (`0` si pas de VLAN) |
| `gateway` / `dns_servers` | `x.x.x.254` / `1.1.1.1` | Passerelle et DNS |
| `started` / `on_boot` | `false` / `true` | Démarrage à la création / au boot |
| `admin_ssh_public_key_path` | `~/.ssh/id_ed25519.pub` | Clé publique injectée |

Les variables sont validées par Terraform (VMID positif, IPv4 avec masque, VLAN 0-4094, etc.) : une valeur invalide est signalée avant le `apply`.

Secrets — jamais dans `terraform.tfvars` ni dans un fichier versionné :

```bash
export TF_VAR_proxmox_api_token='root@pam!opencode=<secret>'
export TF_VAR_admin_password='<mot de passe cloud-init>'
```

## 2. Déploiement

```bash
terraform init
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
terraform output
```

Sorties attendues avec l'exemple : `vm_id = 151`, `vm_name = docker`, `vm_ip_address = x.x.x.151/24`.

## 3. Vérification

Remplacer `x.x.x.x`, `<NOEUD>` et `IP-VM-DOCKER` par les valeurs retenues dans `terraform.tfvars`.

```bash
# sur l'hôte Proxmox
qm status 151

# depuis la machine de déploiement
ping -c 3 IP-VM-DOCKER

# via l'API
export PM_TOKEN="$TF_VAR_proxmox_api_token"
curl -sk -H "Authorization: PVEAPIToken=$PM_TOKEN" \
  'https://x.x.x.x:8006/api2/json/nodes/<NOEUD>/qemu/151/status/current'
curl -sk -H "Authorization: PVEAPIToken=$PM_TOKEN" \
  'https://x.x.x.x:8006/api2/json/nodes/<NOEUD>/qemu/151/config'
```

Si `started = false`, démarrer manuellement avec `qm start 151`, ou passer `started = true` dans `terraform.tfvars` puis relancer `terraform apply`.

## 4. Reproduire sur un autre Proxmox

1. Cloner ce dépôt et se placer dans l'environnement : `git clone http://10.15.3.100:3008/edouard/infra-reproductible.git && cd infra-reproductible/terraform/envs/dev`.
2. Copier `terraform.tfvars.example` en `terraform.tfvars` et adapter **toutes** les valeurs : endpoint, TLS, nœud, template, VMID, IP/masque, gateway, DNS, bridge, VLAN, CPU/RAM, démarrage et clé publique.
3. Vérifier sur la cible que le template existe, que le VMID et l'IP sont libres.
4. Exporter les deux secrets via `TF_VAR_*`.
5. Lancer `terraform init && terraform plan && terraform apply`.
6. **Ne pas réutiliser le `terraform.tfstate` d'un autre Proxmox** : chaque cible a son propre state (ou un backend distant dédié).

## Commandes utiles (commentées)

```bash
terraform version                    # vérifier >= 1.5
terraform fmt -check                 # contrôle du formatage
terraform plan -detailed-exitcode    # code 0 = aucune différence
terraform output                     # afficher vm_id / vm_name / vm_ip_address
terraform destroy                    # supprimer la VM gérée par cet environnement
```

## État et journal

Le state (`terraform.tfstate`), `terraform.tfvars`, `.terraform/` et les plans sont locaux et ignorés par Git. Le lock file `.terraform.lock.hcl` est versionné et fige le provider.

- **2026-11-27** : déploiement de référence historique de `master` (3010, `10.15.3.10/24`) sur le nœud `labo` : clone du template 9000, 2 vCPU / 4 Go RAM, cloud-init `debian` + clé SSH, VM laissée arrêtée (`started = false`) et vérifiée via l'API Proxmox.
- **À faire** : déploiement de `docker` (151, `x.x.x.151/24`) avec les valeurs de `terraform.tfvars`, puis vérification via l'API Proxmox.
