# Docker — image nginx et conteneur du TP

Dernière étape du pipeline : construire une image nginx qui embarque une petite page d'accueil, puis la lancer avec Docker Compose sur la VM `docker` provisionnée par Ansible.

> **Cadre TP** : l'objectif est de montrer le passage `docker build` → `docker compose up`, avec un environnement `dev` simple et lisible.

## Structure

```text
docker/
├── .gitignore                      # .env non versionné
├── images/
│   └── nginx/
│       ├── Dockerfile              # FROM nginx:1.27-alpine + copie de la page
│       └── index.html              # page d'accueil du TP
├── compose/
│   └── dev/
│       ├── docker-compose.yml      # service web, volume de logs, réseau, healthcheck
│       └── .env.example            # port HTTP à copier en .env
└── README.md                       # ce fichier
```

## Prérequis

- VM `docker` créée par Terraform et provisionnée par Ansible (Docker Engine, plugin `docker compose`, utilisateur ajouté au groupe `docker`).
- `git` installé sur la VM (rôle Ansible `common`).
- Port `8080` libre sur la VM (modifiable via `WEB_PORT`).

## 1. Construire et tester l'image localement

Facultatif, mais utile pour comprendre le `docker build` depuis la VM opératrice. Ajoute `sudo` si ton utilisateur n'est pas dans le groupe `docker` :

```bash
cd infra-devops
sudo docker build -t tp-nginx:dev docker/images/nginx

sudo docker run --rm -d --name tp-nginx-test -p 8080:80 tp-nginx:dev
curl http://localhost:8080
sudo docker stop tp-nginx-test
```

Sur la VM `docker`, Ansible a déjà ajouté l'utilisateur au groupe `docker` : les commandes `docker` s'y lancent sans `sudo`.

## 2. Déployer sur la VM `docker` depuis Gitea

Le dépôt sert de source unique : on le clone directement sur la VM cible, on y construit l'image et on lance le conteneur.

```bash
ssh debian@IP-VM-DOCKER

git clone http://10.15.3.100:3008/edouard/infra-devops.git
cd infra-devops/docker/compose/dev

cp .env.example .env          # ajuster WEB_PORT si besoin
docker compose up --build -d
docker compose ps
curl http://localhost:8080
```

Depuis ton poste, la page est ensuite accessible sur `http://IP-VM-DOCKER:8080`.

## 3. Vérifications et nettoyage

```bash
docker compose logs -f web                       # logs du conteneur
docker compose exec web wget -qO- http://localhost/   # page servie de l'interieur
docker compose config                            # validation du fichier compose

docker compose down                              # arret et suppression du conteneur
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
docker compose -f compose/staging/docker-compose.yml up --build -d
```

## Secrets et qualité

Aucun secret n'est nécessaire pour ce TP : la page est publique et le port est une valeur locale dans `.env`. Si un registry est ajouté plus tard, ses identifiants devront passer par des variables d'environnement ou un coffre, jamais par le Dockerfile ou le compose versionné.

Avant intégration : relire le Dockerfile, valider le compose avec `docker compose config` et tester le rendu de la page avec `curl`.
