# Étape 5 — Installation de Gitea et configuration du pipeline CI/CD

## Présentation

Cette étape consiste à installer et configurer **Gitea** sur la VM opérateur Debian 12.

Gitea permettra d'héberger localement le dépôt Git du laboratoire et de disposer d'un serveur Git privé pour la suite du TP: Gitea Actions et act_runner.


## Objectifs

À la fin de cette étape, vous serez capable de :

- Installer Gitea sur Debian.
- Configurer Gitea comme service système.
- Créer un compte administrateur et un dépôt.
- Importer une seule fois le dépôt GitHub dans Gitea.
- Utiliser les commandes Git essentielles.
- Installer `act_runner` et exécuter un pipeline Gitea Actions.

## Architecture

| Élément | Rôle |
|:---|:---|
| VM opérateur | Hébergement de Gitea |
| Gitea | Serveur Git local et moteur Gitea Actions |
| SQLite | Base de données |
| Git | Gestion du code source |
| act_runner | Exécution des jobs sur la VM Docker |
| VM Docker | Cible du déploiement Docker Compose |

---

## Déroulement de l'installation

### 1. Installation de Gitea

Les commandes suivantes sont à exécuter depuis la VM opérateur, avec les droits administrateur.

Passer en root et installer les paquets nécessaires :

```bash
sudo -i
apt update
apt install -y curl wget openssl ca-certificates
```

Définir les paramètres de l'installation :

```bash
VM_IP="$(ip -4 -o route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p' | head -n1 || hostname -I | awk '{print $1}')"
echo "IP utilisée pour Gitea : $VM_IP"

GITEA_PORT=3008
GITEA_VERSION=1.22.1
GITEA_USER=git
GITEA_HOME=/home/git
GITEA_ARCH="$(dpkg --print-architecture)"
```

L'adresse affichée correspond à l'adresse IP utilisée pour accéder à Gitea.

Créer l'utilisateur système et les répertoires :

```bash
adduser --system --shell /bin/bash --gecos 'Gitea' \
        --group --disabled-password --home "$GITEA_HOME" "$GITEA_USER"

mkdir -p /opt/gitea /var/lib/gitea/{custom,data,log} /etc/gitea
chown -R "$GITEA_USER":"$GITEA_USER" /var/lib/gitea /etc/gitea /opt/gitea
chmod 750 /etc/gitea
```

Télécharger et installer le binaire officiel :

```bash
wget -qO /tmp/gitea \
  "https://dl.gitea.com/gitea/${GITEA_VERSION}/gitea-${GITEA_VERSION}-linux-${GITEA_ARCH}"

install -m 0755 /tmp/gitea /usr/local/bin/gitea
rm -f /tmp/gitea

gitea --version
```

### 2. Configuration du service Gitea

Créer le fichier de configuration `/etc/gitea/app.ini` :

```bash
cat > /etc/gitea/app.ini <<EOF
APP_NAME = Gitea - DevOps Lab
RUN_USER = ${GITEA_USER}
RUN_MODE = prod

[server]
DOMAIN           = ${VM_IP}
HTTP_PORT        = ${GITEA_PORT}
ROOT_URL         = http://${VM_IP}:${GITEA_PORT}/
DISABLE_SSH      = false
SSH_PORT         = 22
SSH_LISTEN_PORT  = 22
OFFLINE_MODE     = false

[database]
DB_TYPE  = sqlite3
PATH     = /var/lib/gitea/data/gitea.db

[repository]
ROOT = /var/lib/gitea/data/repositories

[log]
MODE      = file
LEVEL     = Info
ROOT_PATH = /var/lib/gitea/log

[security]
INSTALL_LOCK   = false
SECRET_KEY     = $(openssl rand -hex 32)
INTERNAL_TOKEN = $(openssl rand -hex 32)

[service]
DISABLE_REGISTRATION              = false
REQUIRE_SIGNIN_VIEW               = false
REGISTER_EMAIL_CONFIRM            = false
ENABLE_NOTIFY_MAIL                = false
ALLOW_ONLY_EXTERNAL_REGISTRATION  = false
ENABLE_CAPTCHA                    = false
DEFAULT_KEEP_EMAIL_PRIVATE        = false
DEFAULT_ALLOW_CREATE_ORGANIZATION = true
DEFAULT_ENABLE_TIMETRACKING       = true

[mailer]
ENABLED = false

[session]
PROVIDER = file

[picture]
DISABLE_GRAVATAR = true
EOF

chown "$GITEA_USER":"$GITEA_USER" /etc/gitea/app.ini
chmod 640 /etc/gitea/app.ini
```

> Le fichier `app.ini` contient des secrets générés localement. Il ne doit jamais être publié dans Git.

Créer le service systemd :

```bash
cat > /etc/systemd/system/gitea.service <<EOF
[Unit]
Description=Gitea (Git with a cup of tea)
After=network.target

[Service]
RestartSec=2s
Type=simple
User=${GITEA_USER}
Group=${GITEA_USER}
WorkingDirectory=/var/lib/gitea/
ExecStart=/usr/local/bin/gitea web --config /etc/gitea/app.ini
Restart=always
Environment=USER=${GITEA_USER} HOME=${GITEA_HOME} GITEA_WORK_DIR=/var/lib/gitea

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now gitea
systemctl status gitea --no-pager
```

Vérifier que le service répond :

```bash
curl -I http://127.0.0.1:3008/
```

### 3. Première configuration de Gitea

Depuis un navigateur, accéder à l'adresse :

`http://IP-GITEA:3008`

Compléter l'assistant d'installation :

1. Vérifier la configuration de la base SQLite.
2. Créer le compte administrateur.
3. Créer un dépôt vide nommé **`infra-devops`**, sans README automatique.

Le nom du compte administrateur sera utilisé dans les commandes suivantes sous le nom `LOGIN-GITEA`.

Une fois la configuration terminée, Gitea verrouille automatiquement son installation.

Revenir ensuite à la session Debian :

```bash
exit
```

### 4. Récupération du dépôt GitHub si besoin

Depuis la VM opérateur, récupérer le dépôt du projet :

```bash
git clone https://github.com/edo-ops/infra-devops.git ~/infra-devops
cd ~/infra-devops
```

Le dossier `~/infra-devops` servira de répertoire de travail pour la suite du TP.

### 5. Import initial dans Gitea

Ajouter Gitea comme dépôt distant :

```bash
git config --global --add safe.directory /home/debian/infra-devops
sudo git remote add gitea http://IP-GITEA:3008/LOGIN-GITEA/infra-devops.git
```

Vérifier les dépôts distants et envoyer le code vers Gitea :

```bash
sudo chown -R $USER:$USER .git
git remote -v
git push -u gitea main
```

Git demandera les identifiants du compte Gitea. Ne pas les intégrer directement dans l'URL.

Le dépôt Gitea contient désormais l'état initial du dépôt GitHub. À partir de cet import, Gitea devient la forge de référence du laboratoire : aucun miroir ni synchronisation automatique n'est configuré.

### 6. Commandes Git essentielles

Les commandes suivantes seront utilisées régulièrement pendant le TP.

| Commande | Rôle |
|:---|:---|
| `git status` | Consulter l'état du dépôt |
| `git add -A` | Ajouter les modifications |
| `git commit -m "message"` | Enregistrer les modifications |
| `git pull` | Récupérer les modifications distantes |
| `git push` | Envoyer les modifications |
| `git log --oneline` | Consulter l'historique |
| `git remote -v` | Afficher les dépôts distants |

Configurer son identité Git une première fois :

```bash
git config --global user.name "Prénom Nom"
git config --global user.email "prenom.nom@example.com"
git config --global init.defaultBranch main
```

Exemple de cycle de travail :

```bash
git status
git add -A
git commit -m "mise à jour du projet"
git pull --rebase origin main
git push origin main
```

Dans cette procédure, `origin` correspond à GitHub et `gitea` au serveur local.

### 7. Gitea Actions et act_runner

Le pipeline est décrit dans ce chapitre : le fichier à créer est `.gitea/workflows/deploy.yml` dans le dépôt. À chaque push sur `main`, il reconstruit l'image Nginx et redémarre le conteneur avec Docker Compose sur la VM Docker.

#### 7.1 Activation des Actions

Vérifier que les Actions sont activées au niveau du serveur dans `/etc/gitea/app.ini` :

```ini
[actions]
ENABLED = true
```

Puis, dans l'interface Gitea, ouvrir le dépôt → **Paramètres** → cocher **Activer les Actions du dépôt**. Si la configuration du serveur a été modifiée, redémarrer Gitea :

```bash
sudo systemctl restart gitea
```

#### 7.2 Installation de `act_runner` sur la VM Docker

Se connecter à la VM Docker, puis installer le binaire du runner :

```bash
ssh debian@IP-VM-DOCKER

sudo apt update
sudo apt install -y curl

mkdir -p ~/act_runner
cd ~/act_runner

ACT_RUNNER_VERSION=0.2.13
GITEA_ARCH="$(dpkg --print-architecture)"

curl -fsSL -o act_runner \
  "https://dl.gitea.com/act_runner/${ACT_RUNNER_VERSION}/act_runner-${ACT_RUNNER_VERSION}-linux-${GITEA_ARCH}"
chmod +x act_runner
./act_runner --version
```

> La version `0.2.13` est compatible avec Gitea 1.22. Le binaire reste nommé `act_runner` même si le projet a été renommé ensuite.

#### 7.3 Enregistrement du runner

Récupérer un token d'enregistrement **global** depuis la VM opérateur :

```bash
sudo -u git gitea --config /etc/gitea/app.ini actions generate-runner-token
```

> Gitea refuse de s'exécuter en root : l'utilisateur `git` est donc obligatoire. Pour ce TP, préférer un token global à un token limité au dépôt : avec Gitea 1.22, un token « dépôt » peut laisser le job en attente.

Enregistrer le runner sur la VM Docker avec le label `docker` :

```bash
cd ~/act_runner
./act_runner register --no-interactive \
  --instance http://IP-GITEA:3008 \
  --token 'TOKEN_D_ENREGISTREMENT' \
  --name docker-runner \
  --labels docker:host
```

Le label `docker:host` correspond à `runs-on: docker` dans le workflow et indique que les jobs s'exécutent directement sur l'hôte, avec accès au groupe `docker`. Le fichier `.runner` créé contient des secrets : il ne doit jamais être commité.

#### 7.4 Service systemd

Créer le service sur la VM Docker :

```bash
sudo tee /etc/systemd/system/act_runner.service >/dev/null <<EOF
[Unit]
Description=Gitea Actions Runner (VM Docker)
After=network.target docker.service
Requires=docker.service

[Service]
Type=simple
User=debian
Group=debian
WorkingDirectory=/home/debian/act_runner
ExecStart=/home/debian/act_runner/act_runner daemon
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now act_runner
systemctl status act_runner --no-pager
```

Le runner doit apparaître comme **inactif/idle** dans la page **Actions → Runners** de Gitea.

#### 7.5 Création du workflow

Créer le fichier `.gitea/workflows/deploy.yml` dans le dépôt avec le contenu suivant :

```yaml
name: Deploy application

on:
  push:
    branches:
      - main
  workflow_dispatch:

jobs:
  deploy:
    runs-on: docker
    steps:
      - name: Récupération du dépôt Gitea
        uses: actions/checkout@v4

      - name: Préparation du fichier .env
        working-directory: docker/compose/dev
        run: cp -n .env.example .env

      - name: Construction et démarrage du conteneur
        working-directory: docker/compose/dev
        run: |
          docker compose build
          docker compose up -d

      - name: Vérification du service
        working-directory: docker/compose/dev
        run: |
          docker compose ps
          curl -fsS http://localhost:8080/
```

| Étape | Action |
|:---|:---|
| Checkout | Récupère le code depuis Gitea avec `actions/checkout@v4` |
| `.env` | Copie `.env.example` vers `.env` si nécessaire |
| Build | `docker compose build` depuis `docker/compose/dev` |
| Deploy | `docker compose up -d` |
| Vérification | `docker compose ps` et `curl http://localhost:8080/` |

La VM Docker doit appartenir au groupe `docker` (déjà prévu par le rôle Ansible `docker`). Comme le runner travaille en mode `host`, l'action `actions/checkout@v4` a besoin de **Node.js 20** sur cette machine :

```bash
curl -fsSL https://nodejs.org/dist/v20.20.2/node-v20.20.2-linux-x64.tar.xz -o /tmp/node.tar.xz && \
sudo mkdir -p /opt/node && \
sudo tar -xJf /tmp/node.tar.xz -C /opt/node --strip-components=1 && \
sudo ln -sf /opt/node/bin/node /usr/local/bin/node && \
sudo ln -sf /opt/node/bin/npm /usr/local/bin/npm && \
sudo ln -sf /opt/node/bin/npx /usr/local/bin/npx && \
node --version && npm --version && npx --version
cd ~/infra-devops  exit 1
```

> Avec un runner en mode `docker`, l'image de l'action fournit déjà Node : cette installation n'est alors pas nécessaire.

#### 7.6 Test du pipeline

Depuis la VM opérateur, pousser une modification quelconque vers Gitea :

```bash
# 1. Corriger les droits (sans espaces autour du ":")
sudo chown -R $USER:$(id -gn) .

# 2. Ajouter le commentaire HTML (avec des guillemets pour éviter l'erreur de redirection "<")
echo "<!-- test CI -->" >> docker/app/index.html

# 3. Préparer et valider le commit (avec des guillemets autour du message)
git add -A
git commit -m "test pipeline Gitea Actions"

# 4. Récupérer les modifications distantes et envoyer votre code
git pull --rebase gitea main
git push -u gitea main
```

Ouvrir ensuite l'onglet **Actions** du dépôt Gitea pour suivre l'exécution. Sur la VM Docker, vérifier le résultat :

```bash
cd ~/infra-devops/docker/compose/dev
docker compose ps
curl http://localhost:8080/
```

### 8. Sauvegarde de Gitea

Gitea stocke sa configuration, sa base de données et les dépôts. Une sauvegarde minimale peut être réalisée avec la commande suivante :

```bash
sudo install -d -m 0700 /home/debian/sauvegardes

sudo tar czf /home/debian/sauvegardes/gitea-$(date +%F).tar.gz \
  /etc/gitea/app.ini \
  /opt/gitea/gitea.db \
  /var/lib/gitea/data/repositories \
  /var/lib/gitea/custom

sudo chown debian:debian /home/debian/sauvegardes/gitea-*.tar.gz
```

> La sauvegarde contient des secrets. Elle doit être conservée en dehors du dépôt Git.

## TP terminé

Le laboratoire est complet : l'infrastructure est provisionnée par Terraform, configurée par Ansible, l'application est déployée avec Docker Compose et les mises à jour passent par le pipeline Gitea Actions exécuté sur la VM Docker.

---
