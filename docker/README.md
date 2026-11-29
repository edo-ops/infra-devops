# Étape 5 — Déploiement de l'application avec Docker

## Présentation

Cette dernière étape consiste à construire une image Docker basée sur Nginx et à déployer une petite application web à l'aide de Docker Compose.

L'application sera hébergée sur la VM Docker préparée lors des étapes précédentes.

## Objectifs

À la fin de cette étape, vous serez capable de :

- Comprendre le fonctionnement d'un Dockerfile.
- Construire une image Docker personnalisée.
- Déployer un conteneur avec Docker Compose.
- Accéder à une application web hébergée dans un conteneur.

## Architecture

| Élément | Rôle |
|:---|:---|
| Dockerfile | Construction de l'image Nginx |
| Nginx | Serveur web |
| Docker Compose | Déploiement du conteneur |
| Application web | Page HTML, CSS et JavaScript |
| VM Docker | Hébergement du conteneur |

---

## Déroulement du déploiement

### 1. Connexion à la VM Docker

Depuis la VM opérateur, se connecter à la machine créée avec Terraform et configurée avec Ansible :

```bash
ssh debian@IP-VM-DOCKER
```

### 2. Récupération du projet

Si le dépôt n'est pas encore présent sur la VM Docker, le récupérer depuis Gitea :

```bash
git clone https://github.com/edo-ops/infra-devops.git ~/infra-devops
```

Se placer ensuite dans le répertoire du projet :

```bash
cd infra-devops/docker
```

### 3. Préparation de Docker Compose

Se placer dans le répertoire de l'environnement de développement :

```bash
cd compose/dev
```

Créer le fichier de configuration :

```bash
cp .env.example .env
```

Le port d'accès à l'application est défini par la variable `WEB_PORT` (8080 par défaut).

### 4. Construction et déploiement

Construire l'image Docker :

```bash
docker compose build
```

Démarrer le conteneur en arrière-plan :

```bash
docker compose up -d
```

Vérifier que le conteneur fonctionne :

```bash
docker compose ps
```

### 5. Accès à l'application

Depuis la VM Docker, tester l'application :

```bash
curl http://localhost:8080
```

Depuis un navigateur sur le poste physique, accéder à l'adresse :

`http://IP-VM-DOCKER:8080`

La page d'accueil du laboratoire DevOps doit maintenant s'afficher.

---

## Commandes utiles

| Commande | Rôle |
|:---|:---|
| `docker compose ps` | Afficher les conteneurs |
| `docker compose logs -f` | Consulter les journaux |
| `docker compose restart` | Redémarrer les services |
| `docker compose down` | Arrêter et supprimer les conteneurs |

---

## Structure du projet

```text
docker/
│
├── .gitignore                       # Exclut le fichier .env contenant la configuration locale
│
├── .dockerignore                    # Exclut les fichiers inutiles du contexte de build Docker
│
├── app/                              # Contient le code source du site web
│   ├── index.html                    # Définit la page d'accueil du site
│   │
│   └── assets/                       # Regroupe les ressources statiques du site
│       ├── css/
│       │   └── style.css             # Définit la mise en forme de la page
│       │
│       └── js/
│           └── app.js                # Contient le script JavaScript de démonstration
│
├── images/
│   └── nginx/
│       └── Dockerfile                # Construit l'image Nginx et copie les fichiers de app/
│
├── compose/
│   └── dev/                          # Configuration Docker Compose de l'environnement dev
│       ├── docker-compose.yml        # Définit le service web, le réseau, le volume de logs et le healthcheck
│       └── .env.example              # Fournit un exemple de configuration du port HTTP
│
└── README.md                         # Présente les étapes de construction et de déploiement
```

## Fin du TP

L'application web est maintenant déployée sur la VM Docker.

Le laboratoire a permis de parcourir les principales étapes d'un environnement DevOps :

1. Préparation de l'infrastructure avec Proxmox.
2. Installation de Gitea pour gérer le code source.
3. Création d'une VM avec Terraform.
4. Configuration de la VM avec Ansible.
5. Construction et déploiement d'une application avec Docker.

**[Retour au README principal](../README.md)**
