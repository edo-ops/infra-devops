# infra-reproductible

Dépôt Terraform **autonome et reproductible** pour déployer une VM `master` sur n'importe quel Proxmox.

Tout le code Terraform — environnement `dev`, module réutilisable `proxmox-vm`, règles Git et documentation détaillée — se trouve dans le dossier [`terraform/`](./terraform/README.md).

## Structure

```text
infra-reproductible/
├── terraform/                # tout le déploiement Terraform
│   ├── envs/dev/             # environnement de référence (VM master)
│   ├── modules/proxmox-vm/   # module réutilisable de création de VM
│   ├── .gitignore            # state, tfvars, cache et plans exclus
│   └── README.md             # documentation complète
└── README.md                 # ce fichier
```

## Démarrage rapide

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

Avec la configuration d'exemple, le déploiement crée `master` (VMID `3010`, `10.15.3.10/24`). Aucun secret ni state n'est versionné.

## Documentation

- [Terraform : structure, paramètres, sécurité et inventaire des fichiers](./terraform/README.md)
- [Environnement `dev` : commandes et vérifications](./terraform/envs/dev/README.md)
- [Module `proxmox-vm` : variables et outputs](./terraform/modules/proxmox-vm/README.md)
