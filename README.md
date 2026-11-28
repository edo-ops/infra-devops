# infra-devops

Objectif : construire un **pipeline DevOps complet et reproductible sur Proxmox** à partir d'un dépôt unique. Principe directeur : tout est décrit en code (IaC), aucun secret ni state n'est versionné, et chaque étape peut être rejouée sur un autre hôte Proxmox.

## Pipeline visé

| Étape | Objectif | Dossier |
|-------|----------|---------|
| **1. Infrastructure** | Préparer VMware Workstation + Proxmox, créer le template Debian 12 (9000) et la VM opérateur | [`operateur/`](./operateur/README.md) |
| **2. Gitea** | Installer et configurer Gitea | [`gitea/`](./gitea/README.md) |
| **3. Déploiement** | Déployer la VM `docker` sur Proxmox avec Terraform (VM, réseau, cloud-init) | [`terraform/`](./terraform/README.md) |
| **4. Provisionnement** | Configurer la VM `docker` avec Ansible (outils, utilisateurs, services) | [`ansible/`](./ansible/) |
| **5. Conteneurs** | Construire les images Docker et déployer les conteneurs de l'application | [`docker/`](./docker/) |

```text
Procédure manuelle     →  VM opérateur
                                  │
                                  ▼
                     Gitea sur la VM opérateur
                                  │
                                  ▼
                        terraform apply  →  VM docker sur Proxmox
                                  │
                                  ▼
                     ansible-playbook  →  VM docker provisionnée
                                  │
                                  ▼
                  docker build / compose  →  images + conteneurs
```

Chaque étape consomme le résultat de la précédente : la procédure opérateur fournit l'environnement de travail, Terraform fournit les VMs à Ansible, Ansible prépare l'hôte qui accueillera les conteneurs.

## Structure du dépôt

```text
infra-devops/
├── operateur/                # étape 1 : Workstation, Proxmox, template 9000, VM opérateur
├── gitea/                    # étape 2 : installation et configuration de Gitea
├── terraform/                # étape 3 : déploiement de la VM docker sur Proxmox
│   ├── envs/dev/             # environnement de référence (VM docker)
│   ├── modules/proxmox-vm/   # module réutilisable de création de VM
│   ├── .gitignore            # state, tfvars, cache et plans exclus
│   └── README.md             # documentation Terraform complète
├── ansible/                  # étape 4 : provisionnement de la VM docker
│   ├── inventory/dev/        # hôtes et variables de l'environnement dev
│   ├── playbooks/            # ping.yml et site.yml
│   ├── roles/                # rôles common, users et docker
│   └── README.md             # documentation Ansible complète
├── docker/                   # étape 5 : images et conteneurs
│   ├── images/               # Dockerfiles des applications
│   └── compose/              # fichiers de déploiement des conteneurs
└── README.md                 # ce fichier
```

## Étape 1 — VM opérateur

La VM opérateur est le point de départ du pipeline. Le dossier [`operateur/`](./operateur/README.md) contient la préparation pas à pas :

1. installer VMware Workstation et gérer les conflits Hyper-V ;
2. créer une VM de 8 vCPU / 20 Go de RAM / 200 Go avec virtualisation imbriquée, en réseau NAT ;
3. installer Proxmox dans cette VM ;
4. créer le template Debian 12 `9000` (disque cloud, Cloud-Init, clé SSH, agent QEMU, réseau statique) ;
5. cloner ce template en VM opérateur, agrandir son disque à 40 Go et la démarrer.

## Étape 2 — Gitea

L'installation et la configuration de **Gitea** sont dans [`gitea/README.md`](./gitea/README.md) : binaire officiel `1.22.1`, utilisateur système `git`, base SQLite, service systemd et port HTTP `3008`. La procédure couvre aussi la première configuration dans le navigateur et le **poussage du dépôt vers le nouveau Gitea**, ainsi qu'un **petit cours Git**.

## Étape 3 — Déploiement Terraform

Le dossier `terraform/` contient un environnement `dev` et un module réutilisable `proxmox-vm` qui clonent un template Debian 12 sur Proxmox avec IP statique et cloud-init.

```bash
cd infra-devops/terraform/envs/dev
cp terraform.tfvars.example terraform.tfvars   # puis éditer selon la cible
export TF_VAR_proxmox_api_token='root@pam!opencode=<secret>'
export TF_VAR_admin_password='<mot de passe cloud-init>'

terraform init
terraform validate
terraform plan
terraform apply
terraform output
```

## Étape 4 — Provisionnement Ansible

Une fois la VM créée, Ansible prend le relais pour la configurer. Le dossier [`ansible/`](./ansible/README.md) contient un environnement `dev`, deux playbooks (`ping.yml`, `site.yml`) et trois rôles structurés :

- `common` : paquets de base et fuseau horaire ;
- `docker` : dépôt officiel Docker, Engine, Compose, Buildx et service ;
- `users` : comptes du TP et clé SSH publique.

L'installation d'Ansible sur la VM opératrice (`sudo apt install ansible ansible-lint`) est décrite dans [`ansible/README.md`](./ansible/README.md#installation-dansible).

```bash
cd infra-devops/ansible
ansible-playbook playbooks/ping.yml
ansible-playbook playbooks/site.yml --check
ansible-playbook playbooks/site.yml
```

Les playbooks sont idempotents et validés avec `ansible-playbook --syntax-check` et `ansible-lint`. L'inventaire sépare les environnements (`inventory/dev`, à copier pour `staging`/`prod`) et ne contient aucun secret : la clé privée SSH reste locale.

## Étape 5 — Images Docker et conteneurs

Dernière étape : construire les images et déployer les conteneurs de l'application.

- `docker/images/` : Dockerfiles, un dossier par image ;
- `docker/compose/` : fichiers Compose décrivant les conteneurs, réseaux et volumes.

Le flux prévu est `docker build` → publication éventuelle vers un registry → `docker compose up` sur la VM `docker` provisionnée à l'étape 4. Cette étape est à écrire.

## Règles transversales

- **Secrets** : uniquement via variables d'environnement (`TF_VAR_*`) ou coffre dédié ; jamais dans les fichiers versionnés.
- **State Terraform** : local et ignoré par Git, propre à chaque cible ; pour un usage partagé, prévoir un backend distant.
- **Reproductibilité** : des valeurs d'exemple commentées (`terraform.tfvars.example`), des modules réutilisables et des rôles Ansible structurés.
- **Qualité** : `terraform fmt/validate`, `ansible-lint` et revue des Dockerfiles avant intégration.

## État d'avancement

- ✅ Étape 1 : procédure manuelle documentée dans `operateur/` (Workstation, Proxmox, template 9000, VM opérateur).
- ✅ Étape 2 : procédure manuelle documentée dans `gitea/` (installation, configuration, push du dépôt et cours Git).
- ✅ Étape 3 : environnement Terraform paramétré et validé (`terraform fmt`/`validate`) ; déploiement de la VM `docker` à appliquer sur la cible.
- ✅ Étape 4 : provisionnement Ansible implémenté (rôles `common`, `docker`, `users` ; environnement `dev` ; playbooks `ping` et `site`).
- ⬜ Étape 5 : dossier créé, contenu à écrire.

## Documentation détaillée

- [Opérateur : Workstation, Proxmox et template Debian 12](./operateur/README.md)
- [Gitea : installation, configuration, push du dépôt et petit cours Git](./gitea/README.md)
- [Terraform : installation, structure, paramètres et sécurité](./terraform/README.md)
- [Ansible : inventaire, rôles, playbooks et exécution](./ansible/README.md)
- [Environnement `dev` : commandes et vérifications](./terraform/envs/dev/README.md)
- [Module `proxmox-vm` : variables et outputs](./terraform/modules/proxmox-vm/README.md)
