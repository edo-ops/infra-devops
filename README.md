# infra-reproductible

Objectif : construire un **pipeline DevOps complet et reproductible sur Proxmox** à partir d'un dépôt unique. Principe directeur : tout est décrit en code (IaC), aucun secret ni state n'est versionné, et chaque étape peut être rejouée sur un autre hôte Proxmox.

## Pipeline visé

| Étape | Objectif | Dossier | État |
|-------|----------|---------|------|
| **1. VM opérateur** | Préparer VMware Workstation + Proxmox, créer le template Debian 12 (9000), puis installer Terraform, Ansible et Gitea | [`operateur/`](./operateur/README.md) | procédure et script disponibles |
| **2. Déploiement** | Déployer les VMs sur Proxmox avec Terraform (VMs, réseau, cloud-init) | [`terraform/`](./terraform/README.md) | ✅ opérationnel |
| **3. Provisionnement** | Configurer les VMs déployées avec Ansible (outils, utilisateurs, services) | [`ansible/`](./ansible/README.md) | inventaire généré par le script, playbooks à écrire |
| **4. Conteneurs** | Construire les images Docker et déployer les conteneurs de l'application | [`docker/`](./docker/) | dossier créé, images à écrire |

```text
Script d'installation  →  VM opérateur (Terraform + Ansible + Gitea)
                                  │
                                  ▼
                        terraform apply  →  VMs sur Proxmox
                                  │
                                  ▼
                     ansible-playbook  →  VMs provisionnées
                                  │
                                  ▼
                  docker build / compose  →  images + conteneurs
```

Chaque étape consomme le résultat de la précédente : le script fournit l'environnement de travail, Terraform fournit les VMs à Ansible, Ansible prépare l'hôte qui accueillera les conteneurs.

## Structure du dépôt

```text
infra-reproductible/
├── operateur/                # étape 1 : Workstation, Proxmox, template 9000, script d'installation
├── terraform/                # étape 2 : déploiement des VMs sur Proxmox
│   ├── envs/dev/             # environnement de référence (VM master)
│   ├── modules/proxmox-vm/   # module réutilisable de création de VM
│   ├── .gitignore            # state, tfvars, cache et plans exclus
│   └── README.md             # documentation Terraform complète
├── ansible/                  # étape 3 : provisionnement des VMs
│   ├── inventory/            # hôtes et groupes cibles
│   ├── playbooks/            # scénarios de configuration
│   └── roles/                # rôles réutilisables
├── docker/                   # étape 4 : images et conteneurs
│   ├── images/               # Dockerfiles des applications
│   └── compose/              # fichiers de déploiement des conteneurs
└── README.md                 # ce fichier
```

## Étape 1 — VM opérateur

La VM opérateur est le point de départ du pipeline. Le dossier [`operateur/`](./operateur/README.md) contient la procédure pas à pas :

1. installer VMware Workstation et gérer les conflits Hyper-V ;
2. créer une VM de 8 vCPU / 20 Go de RAM / 200 Go avec virtualisation imbriquée, en réseau NAT ;
3. installer Proxmox dans cette VM ;
4. créer le template Debian 12 `9000` (disque cloud, Cloud-Init, clé SSH, agent QEMU, réseau statique).

Ensuite, le script [`setup_operateur.sh`](./operateur/setup_operateur.sh) installe et configure :

- **Terraform** pour déployer les VMs ;
- **Ansible** pour le provisionnement ;
- **Gitea** pour héberger le code et servir de point de synchronisation.

Le script est idempotent (rejouable sans casser l'existant), **demande ses paramètres au démarrage** (`INTERACTIVE=0` pour une exécution sans question) et documente les ports, les chemins de configuration et les vérifications post-installation. La procédure recommandée est de **cloner le dépôt en SSH puis de lancer le script depuis le clone** ; le script ne clone que si le dépôt n'est pas déjà présent. Il génère la **clé SSH `ed25519`** attendue par Terraform dans `~/.ssh/id_ed25519`, le **`terraform.tfvars` multi-VM** (1 à 5 VMs) et l'**inventaire Ansible** ; les secrets restent dans `~/.config/infra-reproductible/terraform.env` (hors du dépôt). Le login Gitea est adaptable (`REPO_OWNER`, ou détection via `GITEA_TOKEN`) et la procédure de **poussage du dépôt vers le nouveau Gitea** est décrite dans [`operateur/README.md`](./operateur/README.md#71-pousser-infra-reproductible-vers-le-nouveau-gitea).

## Étape 2 — Déploiement Terraform

C'est la seule étape déjà implémentée. Le dossier `terraform/` contient un environnement `dev` et un module réutilisable `proxmox-vm` qui clonent un template Debian 12 sur Proxmox avec IP statique, clé SSH, disque redimensionné et cloud-init — pour **une à cinq VMs** définies dans le bloc `vms` de `terraform.tfvars` (généré par le script de l'étape 1).

```bash
cd infra-reproductible/terraform/envs/dev
source ~/.config/infra-reproductible/terraform.env   # généré par setup_operateur.sh
# ou, sans le script : cp terraform.tfvars.example terraform.tfvars && exporter les 2 secrets ci-dessous

terraform init
terraform validate
terraform plan -input=false
terraform apply
terraform output vms
```

`terraform.tfvars` est généré par le script avec une entrée par VM (1 à 5) et les réglages Proxmox ; toutes les variables non sensibles ont un défaut, donc **aucune question n'est reposée**. Avec la configuration d'exemple : `master` (VMID `3010`, `10.15.3.10/24`). Voir le [README Terraform](./terraform/README.md) et celui de l'[environnement dev](./terraform/envs/dev/README.md).

## Étape 3 — Provisionnement Ansible

Une fois les VMs créées, Ansible prend le relais pour les configurer :

- `ansible/inventory/` : inventaire des VMs (groupes, adresses, utilisateur SSH) ;
- `ansible/playbooks/` : scénarios par rôle (opérateur, nœuds applicatifs, registry…) ;
- `ansible/roles/` : rôles réutilisables structurés (tâches, templates, fichiers, variables).

Les playbooks devront être idempotents et validés avec `ansible-lint` avant d'être appliqués. Cette étape est à écrire.

## Étape 4 — Images Docker et conteneurs

Dernière étape : construire les images et déployer les conteneurs de l'application.

- `docker/images/` : Dockerfiles, un dossier par image ;
- `docker/compose/` : fichiers Compose décrivant les conteneurs, réseaux et volumes.

Le flux prévu est `docker build` → publication éventuelle vers un registry → `docker compose up` sur l'hôte cible provisionné à l'étape 3. Cette étape est à écrire.

## Règles transversales

- **Secrets** : uniquement via variables d'environnement (`TF_VAR_*`) ou coffre dédié ; jamais dans les fichiers versionnés.
- **State Terraform** : local et ignoré par Git, propre à chaque cible ; pour un usage partagé, prévoir un backend distant.
- **Reproductibilité** : des valeurs d'exemple commentées (`terraform.tfvars.example`), des modules réutilisables et des rôles Ansible structurés.
- **Qualité** : `terraform fmt/validate`, `ansible-lint` et revue des Dockerfiles avant intégration.

## État d'avancement

- ✅ Étape 1 : procédure documentée dans `operateur/` et script `setup_operateur.sh` disponibles.
- ✅ Étape 2 : environnement Terraform opérationnel et testé.
- ⬜ Étapes 3 et 4 : dossiers créés, contenu à écrire.

## Documentation détaillée

- [Opérateur : Workstation, Proxmox et template Debian 12](./operateur/README.md)
- [Terraform : structure, paramètres et sécurité](./terraform/README.md)
- [Environnement `dev` : commandes et vérifications](./terraform/envs/dev/README.md)
- [Module `proxmox-vm` : variables et outputs](./terraform/modules/proxmox-vm/README.md)
