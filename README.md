# Infra DevOps — De la virtualisation au déploiement d'une application

## Présentation du projet

Ce projet est un laboratoire pédagogique destiné à découvrir les fondamentaux du **DevOps**, à travers la mise en place progressive d'une infrastructure virtualisée et le déploiement d'une application web conteneurisée.

L'objectif est de comprendre comment automatiser le cycle de vie d'une infrastructure, depuis la création des machines virtuelles jusqu'au déploiement d'une application.

Le projet s'appuie sur plusieurs technologies complémentaires :

- **VMware Workstation** et **Proxmox VE** : virtualisation et hébergement des machines virtuelles.
- **Terraform** : provisionnement de l'infrastructure (*Infrastructure as Code*).
- **Ansible** : configuration et automatisation des machines.
- **Docker** et **Docker Compose** : construction et déploiement de l'application.
- **Gitea** : forge Git privée installée en fin de parcours.
- **Gitea Actions** et **act_runner** : exécution d'un pipeline CI/CD.

GitHub héberge le dépôt public de départ du TP. Le dépôt est cloné une fois sur la VM opérateur pour les premières étapes. À la fin du parcours, il est importé dans Gitea. À partir de cet import, Gitea devient la forge de référence du laboratoire : il n'y a pas de synchronisation automatique avec GitHub.

Ce laboratoire privilégie la compréhension des mécanismes fondamentaux plutôt que la complexité d'une plateforme de production.

---

## Objectifs pédagogiques

À la fin de ce TP, vous serez capable de :

- Comprendre le fonctionnement d'un hyperviseur et des machines virtuelles.
- Créer et gérer des VM avec Proxmox.
- Utiliser Terraform pour automatiser le provisionnement.
- Organiser et exécuter des playbooks Ansible.
- Construire une image Docker personnalisée et déployer une application avec Docker Compose.
- Installer une forge Git privée avec Gitea.
- Mettre en place un runner Gitea Actions et exécuter un pipeline de déploiement.
- Comprendre les interactions entre les différentes briques d'une infrastructure DevOps.

---

## Architecture du laboratoire

Le laboratoire repose sur une infrastructure virtualisée hébergeant deux machines Debian 12.

| Machine | Rôle | Services |
|:---|:---|:---|
| **VM Opérateur** | Poste d'administration | Terraform, Ansible, Gitea |
| **VM Dev** | Environnement de développement | Docker Engine, Docker Compose, act_runner, Nginx |
| **VM Prod** | Environnement de production | Docker Engine, Docker Compose, act_runner, Nginx |
| **VM Registry** | Dépot pour les images docker | Docker Registry |

L'hyperviseur Proxmox héberge les machines virtuelles. Terraform crée les VM et Ansible les configurent. Pendant les premières étapes, la VM opérateur conserve le clone de travail du dépôt public GitHub et transfère les fichiers nécessaires aux VM. Gitea est installé à la fin sur la VM opérateur. Le runner Gitea Actions est exécuté sur la VM Docker afin que le pipeline puisse construire et mettre à jour l'application avec Docker Compose sur cette machine.

> **Flux Git retenu :** GitHub → import initial dans Gitea → développement et pipelines depuis Gitea. Aucun miroir ni synchronisation permanente GitHub/Gitea n'est configuré.

## Déroulement du TP :

### Étape 1 — [Préparation de l'opérateur](./operateur/README.md)

1. installer VMware Workstation et gérer les conflits Hyper-V ;
2. créer une VM et installer Proxmox ;
3. créer le template ;
4. créer la VM opérateur.

### Étape 2 — [Provisionnement avec Terraform](./terraform/README.md)

1. installer Terraform ;
2. cloner le dépôt GitHub sur la VM opérateur ;
3. configurer les variables pour le déploiement ;
4. déployer les VM.

### Étape 3 — [Configuration avec Ansible](./ansible/README.md)

1. installer Ansible ;
2. configurer l'inventaire ;
3. vérifier la connexion SSH ;
4. installer Docker Engine et Docker Compose sur la VM Dov.

### Étape 4 — [Déploiement de l'application avec Docker](./docker/README.md)

1. transférer les fichiers de l'application depuis la VM opérateur vers la VM Dev ;
2. construire l'image ;
3. déployer l'application avec Docker Compose ;
4. vérifier l'accès à l'application.

### Étape 5 — [Installation de Gitea et du pipeline CI/CD](./gitea/README.md)

1. installer Gitea sur la VM opérateur ;
2. créer le compte administrateur et le dépôt ;
3. importer une seule fois le dépôt public GitHub dans Gitea ;
4. configurer Gitea Actions et le runner `act_runner` sur la VM Docker ;
5. pousser une modification dans Gitea et observer le pipeline de déploiement.

## Structure du dépôt

```text
infra-devops/
├── operateur/                # étape 1 : Workstation, Proxmox, template et VM opérateur
├── terraform/                # étape 2 : déploiement de la VM Docker
├── ansible/                  # étape 3 : configuration de la VM Docker
├── docker/                   # étape 4 : application, image Nginx et Compose
├── gitea/                    # étape 5 : Gitea, Gitea Actions et act_runner (workflow documenté dans son README)
├── LICENSE                   # licence MIT
└── README.md                 # ce fichier
```

## Règles de fonctionnement Git

- `origin` désigne GitHub uniquement pendant la phase initiale du TP.
- Le dépôt Gitea est créé et alimenté à la dernière étape.
- Après l'import, Gitea devient le dépôt distant de référence. Les commandes de travail et les pipelines utilisent Gitea.
- La VM Docker ne clone pas manuellement GitHub : elle reçoit les fichiers pour le déploiement manuel, puis le runner récupère les révisions depuis Gitea lors des exécutions CI/CD.
- Aucun identifiant, token, fichier `.env`, état Terraform ou clé privée ne doit être commité.

## Licence

Ce dépôt est publié sous licence [MIT](./LICENSE) : tu peux l'utiliser, le modifier et le partager librement (y compris pour un autre TP), à condition de conserver l'avis de copyright dans les copies.
