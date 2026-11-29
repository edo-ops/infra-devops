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

# Déroulement du TP :

## Étape 1 — VM opérateur

1. installer VMware Workstation et gérer les conflits Hyper-V ;
2. créer une VM de 8 vCPU / 10 Go de RAM / 200 Go avec virtualisation imbriquée, en réseau NAT ;
3. installer Proxmox dans cette VM ;
4. créer le template Debian 12 `9000` (disque cloud, Cloud-Init, clé SSH, agent QEMU, réseau statique) ;
5. cloner ce template en VM opérateur, agrandir son disque à 40 Go et la démarrer.

## Étape 2 — Gitea

1. installer gitea
2. creer un compte
3. cloner le dépôt github
4. pousser le dépôt dans gitea
 
## Étape 3 — Terraform

1. installer terraform
2. modifier le fichier de variables
3. déployer la vm docker

## Étape 4 — Ansible

1. installer ansible
2. configurer hosts.ini
3. lancer le playbook

## Étape 5 — Docker

1. construire l'image
2. déployer l'image

## Documentation détaillée

- [Opérateur : Workstation, Proxmox, template et vm](./operateur/README.md)
- [Gitea : installation, configuration, push du dépôt](./gitea/README.md)
- [Terraform : installation, structure, paramètres](./terraform/README.md)
- [Ansible : inventaire, rôles, playbooks et exécution](./ansible/README.md)
- [Docker : image nginx, page web et compose dev](./docker/README.md)

## Licence

Ce dépôt est publié sous licence [MIT](./LICENSE) : tu peux l'utiliser, le modifier et le partager librement (y compris pour un autre TP), à condition de conserver l'avis de copyright dans les copies. L'objectif est que tout le monde puisse reprendre ce pipeline et l'adapter à son labo.
