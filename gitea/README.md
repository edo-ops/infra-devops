# Étape 2 — Installation et configuration de Gitea

## Présentation

Cette étape consiste à installer et configurer **Gitea** sur la VM opérateur Debian 12.

Gitea permettra d'héberger localement le dépôt Git du laboratoire et de disposer d'un serveur Git privé pour la suite du TP.

## Objectifs

À la fin de cette étape, vous serez capable de :

- Installer Gitea sur Debian.
- Configurer Gitea comme service système.
- Créer un compte administrateur et un dépôt.
- Synchroniser un dépôt GitHub avec Gitea.
- Utiliser les commandes Git essentielles.

## Architecture

| Élément | Rôle |
|:---|:---|
| VM opérateur | Hébergement de Gitea |
| Gitea | Serveur Git local |
| SQLite | Base de données |
| Git | Gestion et synchronisation du code |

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

### 4. Récupération du dépôt GitHub

Depuis la VM opérateur, récupérer le dépôt du projet :

```bash
git clone https://github.com/edo-ops/infra-devops.git ~/infra-devops
cd ~/infra-devops
```

Le dossier `~/infra-devops` servira de répertoire de travail pour la suite du TP.

### 5. Synchronisation avec Gitea

Ajouter Gitea comme dépôt distant :

```bash
git remote add gitea http://IP-GITEA:3008/LOGIN-GITEA/infra-devops.git
```

Vérifier les dépôts distants et envoyer le code vers Gitea :

```bash
git remote -v
git push -u gitea main
```

Git demandera les identifiants du compte Gitea. Ne pas les intégrer directement dans l'URL.

Le dépôt GitHub et le dépôt Gitea sont maintenant synchronisés.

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

### 7. Sauvegarde de Gitea

Gitea stocke sa configuration, sa base de données et les dépôts. Une sauvegarde minimale peut être réalisée avec la commande suivante :

```bash
sudo install -d -m 0700 /home/debian/sauvegardes

sudo tar czf /home/debian/sauvegardes/gitea-$(date +%F).tar.gz \
  /etc/gitea/app.ini \
  /var/lib/gitea/data/gitea.db \
  /var/lib/gitea/data/repositories \
  /var/lib/gitea/custom

sudo chown debian:debian /home/debian/sauvegardes/gitea-*.tar.gz
```

> La sauvegarde contient des secrets. Elle doit être conservée en dehors du dépôt Git.

---

## Étape suivante

Gitea est maintenant installé et le dépôt du projet est disponible sur le serveur local.

Poursuivre avec le déploiement de la VM Docker à l'aide de Terraform :

**[Étape 3 — Déploiement avec Terraform](../terraform/README.md)**
