# Infra DevOps — De la virtualisation au déploiement d'une application

## Présentation du projet

Ce projet est un laboratoire pédagogique destiné à découvrir les fondamentaux du **DevOps**, à travers la mise en place progressive d'une infrastructure virtualisée et le déploiement d'une application web conteneurisée.

L'objectif est de comprendre comment automatiser le cycle de vie d'une infrastructure, depuis la création des machines virtuelles jusqu'au déploiement d'une application.

Le projet s'appuie sur plusieurs technologies complémentaires :

- **Proxmox VE** : virtualisation et gestion des machines virtuelles.
- **Terraform** : provisionnement de l'infrastructure (*Infrastructure as Code*).
- **Ansible** : configuration et automatisation des machines.
- **Gitea** : hébergement Git privé et gestion du code source.
- **Docker** : conteneurisation de l'application.
- **Docker Compose** : orchestration des conteneurs.
- **Nginx** : serveur web permettant d'exposer l'application.

Ce laboratoire privilégie la compréhension des mécanismes fondamentaux plutôt que la complexité d'une plateforme de production.

---

## Objectifs pédagogiques

À la fin de ce TP, vous serez capable de :

- Comprendre le fonctionnement d'un hyperviseur et des machines virtuelles.
- Créer et gérer des VM avec Proxmox.
- Utiliser Terraform pour automatiser le provisionnement.
- Organiser et exécuter des playbooks Ansible.
- Administrer un dépôt Git avec Gitea.
- Construire une image Docker personnalisée.
- Déployer une application avec Docker Compose.
- Comprendre les interactions entre les différentes briques d'une infrastructure DevOps.

---

## Architecture du laboratoire

Le laboratoire repose sur une infrastructure virtualisée hébergeant deux machines Debian 12.

| Machine | Rôle | Services |
|:---|:---|:---|
| **VM Opérateur** | Poste d'administration | Terraform, Ansible, Gitea |
| **VM Docker** | Serveur applicatif | Docker Engine, Docker Compose, Nginx |

L'hyperviseur Proxmox héberge les machines virtuelles. Terraform permet leur création et Ansible assure leur configuration.

Gitea centralise le code source, tandis que Docker permet de construire et de déployer l'application web.

>  **Principe :** chaque technologie intervient à une étape précise du cycle de vie de l'infrastructure.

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
│   ├── app/                  # site web : index.html, css/, js/
│   ├── images/nginx/         # Dockerfile (copie app/ dans l'image)
│   ├── compose/dev/          # docker-compose.yml et .env.example
│   └── README.md             # documentation Docker complète
├── LICENSE                   # licence MIT (partage et réutilisation libres)
└── README.md                 # ce fichier
```
## Valeurs à renseigner

Toutes les valeurs dépendant du labo sont regroupées ici : aucun placeholder ne doit rester tel quel dans les fichiers de configuration. Les valeurs sont écrites en majuscules **sans chevrons** dans les commandes, pour ne pas être interprétées comme des redirections par le shell.

| Placeholder / valeur | À remplacer par | Où le renseigner | Où le récupérer |
|----------------------|-----------------|------------------|-----------------|
| `ADRESSE-RESEAU`, `MASQUE`, `PASSERELLE-NAT` | Paramètres du réseau NAT VMware | `operateur/README.md` §4 | VMware Workstation, Virtual Network Editor |
| `ADRESSE-IP` | IP libre pour le template `9000` | `operateur/README.md` §6.6 | Choix dans le réseau du labo |
| `VMID-OPERATEUR`, `IP-OPERATEUR` | VMID et IP de la VM opératrice | `operateur/README.md` §7 | Proxmox (`qm list`) et réseau |
| `IP-GITEA`, `LOGIN-GITEA` | Adresse de Gitea et compte administrateur | `gitea/README.md` §2-4 | `ip route get 1.1.1.1` et assistant web (ex : `192.168.10.100`) |
| `x.x.x.x`, `x.x.x.151`, `x.x.x.254`, `NOEUD` | Proxmox, VM docker, passerelle, nœud | `terraform/envs/dev/terraform.tfvars` | Proxmox, `qm list` et réseau |
| `TF_VAR_proxmox_api_token`, `TF_VAR_admin_password` | Jeton et mot de passe (jamais versionnés) | variables d'environnement | Proxmox et choix du labo |
| `IP-VM-DOCKER` | IP de la VM créée par Terraform | `ansible/inventory/dev/hosts.ini`, commandes SSH | `terraform output -raw vm_ip_address` |
| `WEB_PORT` | Port HTTP publié (défaut `8080`) | `docker/compose/dev/.env` | Choix local |

## Étape 1 — VM opérateur

La VM opérateur est le point de départ du pipeline. Le dossier [`operateur/`](./operateur/README.md) contient la préparation pas à pas :

1. installer VMware Workstation et gérer les conflits Hyper-V ;
2. créer une VM de 8 vCPU / 10 Go de RAM / 200 Go avec virtualisation imbriquée, en réseau NAT ;
3. installer Proxmox dans cette VM ;
4. créer le template Debian 12 `9000` (disque cloud, Cloud-Init, clé SSH, agent QEMU, réseau statique) ;
5. cloner ce template en VM opérateur, agrandir son disque à 40 Go et la démarrer.

## Étape 2 — Gitea

L'installation et la configuration de **Gitea** sont dans [`gitea/README.md`](./gitea/README.md) : binaire officiel `1.22.1`, utilisateur système `git`, base SQLite, service systemd et port HTTP `3008`. La procédure couvre aussi la première configuration dans le navigateur et le **poussage du dépôt vers Gitea**, 

## Étape 3 — Déploiement Terraform

Le dossier `terraform/` contient un environnement `dev` et un module réutilisable `proxmox-vm` qui clonent un template Debian 12 sur Proxmox avec IP statique et cloud-init.

```bash
cd infra-devops/terraform/envs/dev
cp terraform.tfvars.example terraform.tfvars   # puis éditer selon la cible
export TF_VAR_proxmox_api_token='root@pam!terraform=<secret>'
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

Dernière étape : construire une image **nginx** qui sert une petite page d'accueil, puis la déployer avec Compose sur la VM `docker` provisionnée à l'étape 4. Le dossier [`docker/`](./docker/README.md) contient :

- `app/` : la page `index.html` et ses assets (`assets/css/style.css`, `assets/js/app.js`) ;
- `images/nginx/` : le Dockerfile (`nginx:1.27-alpine`) qui copie `app/` dans l'image ;
- `compose/dev/` : le `docker-compose.yml` (port, volume de logs, réseau, healthcheck) et `.env.example`.

```bash
# depuis la VM opératrice
ssh debian@IP-VM-DOCKER

# puis sur la VM docker, après avoir cloné le dépôt depuis Gitea
cd infra-devops/docker/compose/dev
cp .env.example .env
docker compose build
docker compose up -d
curl http://localhost:8080
```

Le flux est `docker compose build` puis `docker compose up -d` directement sur la cible ; une publication vers un registry pourra être ajoutée plus tard si besoin.

## Règles transversales

- **Secrets** : uniquement via variables d'environnement (`TF_VAR_*`) ou coffre dédié ; jamais dans les fichiers versionnés.
- **State Terraform** : local et ignoré par Git, propre à chaque cible ; pour un usage partagé, prévoir un backend distant.
- **Reproductibilité** : des valeurs d'exemple commentées (`terraform.tfvars.example`), des modules réutilisables et des rôles Ansible structurés.
- **Qualité** : `terraform fmt/validate`, `ansible-lint`, `docker compose config` (ou `docker-compose config` avec la v1) et revue des Dockerfiles avant intégration.

## État d'avancement

- ✅ Étape 1 : procédure manuelle documentée dans `operateur/` (Workstation, Proxmox, template 9000, VM opérateur).
- ✅ Étape 2 : procédure manuelle documentée dans `gitea/` (installation, configuration, push du dépôt et cours Git).
- ✅ Étape 3 : environnement Terraform appliqué sur la cible (VM `docker` créée) et validé avec `terraform fmt`/`validate`.
- ✅ Étape 4 : provisionnement Ansible implémenté (rôles `common`, `docker`, `users` ; environnement `dev` ; playbooks `ping` et `site`) et exécuté avec succès sur la VM `docker`.
- ✅ Étape 5 : image nginx (page web embarquée) et compose `dev` implémentés et contrôlés (`docker build`, `docker-compose config`) ; déploiement via SSH sur la VM `docker` documenté dans [`docker/README.md`](./docker/README.md#1-construire-et-déployer-sur-la-vm-docker).

## Licence

Ce dépôt est publié sous licence [MIT](./LICENSE) : tu peux l'utiliser, le modifier et le partager librement (y compris pour un autre TP), à condition de conserver l'avis de copyright dans les copies. L'objectif est que tout le monde puisse reprendre ce pipeline et l'adapter à son labo.

## Documentation détaillée

- [Opérateur : Workstation, Proxmox et template Debian 12](./operateur/README.md)
- [Gitea : installation, configuration, push du dépôt et petit cours Git](./gitea/README.md)
- [Terraform : installation, structure, paramètres et sécurité](./terraform/README.md)
- [Ansible : inventaire, rôles, playbooks et exécution](./ansible/README.md)
- [Docker : image nginx, page web et compose dev](./docker/README.md)
- [Environnement `dev` : commandes et vérifications](./terraform/envs/dev/README.md)
- [Module `proxmox-vm` : variables et outputs](./terraform/modules/proxmox-vm/README.md)
