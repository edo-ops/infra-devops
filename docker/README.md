# Docker — image nginx et conteneur du TP

Dernière étape du pipeline : construire une image nginx qui sert la page d'accueil du TP, puis la lancer avec Docker Compose sur la VM `docker` provisionnée par Ansible. Le code du site (HTML, CSS, JS) est rangé dans `docker/app/`, séparé du Dockerfile.

> **Cadre TP** : l'objectif est de montrer le passage `docker build` → `docker compose up`, avec un environnement `dev` simple et lisible.

## Structure

```text
docker/
├── .gitignore                      # .env non versionné
├── .dockerignore                   # contexte de build limité au nécessaire
├── app/                            # code du site web, à modifier librement
│   ├── index.html                  # page d'accueil
│   └── assets/
│       ├── css/style.css           # mise en forme
│       └── js/app.js               # petit script de demonstration
├── images/
│   └── nginx/
│       └── Dockerfile              # FROM nginx:1.27-alpine + copie de app/
├── compose/
│   └── dev/
│       ├── docker-compose.yml      # service web, volume de logs, réseau, healthcheck
│       └── .env.example            # port HTTP à copier en .env
└── README.md                       # ce fichier
```

Le contexte de build est le dossier `docker/` : le Dockerfile reste dans `images/nginx/`, mais il copie `app/` dans `/usr/share/nginx/html/`. Ajouter un fichier CSS, JS ou une image dans `app/` suffit à l'embarquer dans la prochaine image. `docker/.dockerignore` exclut `compose/`, les fichiers Markdown, `.env` et `.gitignore` du contexte : la configuration locale et la documentation ne sont pas envoyées au daemon.

## Prérequis

- VM `docker` créée par Terraform et provisionnée par Ansible (Docker Engine, plugin `docker compose`, utilisateur ajouté au groupe `docker`).
- `git` installé sur la VM (rôle Ansible `common`).
- Port `8080` libre sur la VM (modifiable via `WEB_PORT`).

## 1. Construire et déployer sur la VM `docker`

Le dépôt Git (Gitea ou GitHub) sert de source unique : on se connecte en SSH à la VM cible, on y clone le dépôt, on construit l'image puis on lance le conteneur. Ansible a déjà ajouté l'utilisateur au groupe `docker` : aucune commande `sudo` n'est nécessaire, à condition d'ouvrir une **nouvelle session SSH** après le passage d'Ansible (une session déjà connectée ne voit pas encore la nouvelle appartenance au groupe ; `newgrp docker` permet de la rafraîchir).

Depuis la VM opératrice :

```bash
ssh debian@IP-VM-DOCKER
```

Puis, **sur la VM `docker`** :

```bash
git clone http://IP-GITEA:3008/LOGIN-GITEA/infra-devops.git
cd infra-devops/docker/compose/dev

cp .env.example .env          # ajuster WEB_PORT si besoin

docker compose build          # construit tp-nginx:dev depuis app/ (contexte docker/)
docker compose up -d          # déploie le conteneur

docker compose ps
curl http://localhost:8080
```

Si tu pars du dépôt GitHub, remplace simplement le clonage par `git clone https://github.com/edo-ops/infra-devops.git` : le dossier créé porte le même nom et toute la suite de la procédure est identique.

Depuis ton poste, la page est ensuite accessible sur `http://IP-VM-DOCKER:8080`.

## 2. Vérifications et nettoyage

```bash
docker logs -f web                               # logs du conteneur (équivalent : docker compose logs -f web avec le plugin v2)
docker exec web wget -qO- http://localhost/       # page servie de l'intérieur
curl -I http://localhost:8080/assets/css/style.css  # CSS bien présent
curl -I http://localhost:8080/assets/js/app.js      # JS bien présent
docker compose config                            # validation du fichier compose

docker compose down                              # arrêt et suppression du conteneur
docker compose down -v                           # ... et du volume de logs
```

Le `healthcheck` du service interroge `http://localhost/` avec le `wget` présent dans l'image Alpine : `docker compose ps` affiche l'état `healthy` une fois la page servie.

## Variables

| Variable | Fichier | Défaut | Rôle |
|----------|---------|--------|------|
| `WEB_PORT` | `.env` (depuis `.env.example`) | `8080` | Port hôte mappé sur le port 80 du conteneur |

Le fichier `.env` est ignoré par Git : chaque environnement garde ses propres valeurs locales.

## Ajouter un environnement

Comme pour Terraform et Ansible, on sépare les cibles par dossier :

```bash
cp -r compose/dev compose/staging
# éditer compose/staging/.env (WEB_PORT)
# remplacer container_name: web par container_name: web-staging dans compose/staging/docker-compose.yml
docker compose -f compose/staging/docker-compose.yml up --build -d
```

`container_name` doit être unique sur un même hôte : sans cette modification, lancer `staging` alors que `dev` tourne déjà échouera avec un conflit de nom.

## Secrets et qualité

Aucun secret n'est nécessaire pour ce TP : la page est publique et le port est une valeur locale dans `.env`. Si un registry est ajouté plus tard, ses identifiants devront passer par des variables d'environnement ou un coffre, jamais par le Dockerfile ou le compose versionné.

Avant intégration : relire le Dockerfile, valider le compose avec `docker compose config` (plugin v2 installé sur la VM `docker` par Ansible) ou `docker-compose config` (v1 disponible sur la VM opératrice de ce labo), et tester le rendu de la page avec `curl`.

**Fin du TP :** [retour au sommaire](../README.md)
