# Gitea — installation et configuration manuelle

Cette procédure installe et configure **Gitea** sur la VM opérateur Debian 12 déjà créée (voir [`operateur/README.md`](../operateur/README.md)).

## 1. Installer Gitea (binaire officiel, SQLite, systemd)

En session `debian` sur la VM opérateur, passer en root et installer les paquets nécessaires à Gitea :

```bash
sudo -i
apt update
apt install -y curl wget openssl ca-certificates
```

Renseigner ensuite les valeurs locales :

```bash
VM_IP="$(ip -4 -o route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p' | head -n1 || hostname -I | awk '{print $1}')"
echo "IP utilisée pour Gitea : $VM_IP"

GITEA_PORT=3008
GITEA_VERSION=1.22.1
GITEA_USER=git
GITEA_HOME=/home/git
GITEA_ARCH="$(dpkg --print-architecture)"   # amd64 ou arm64
```

> Dans la suite, `IP-GITEA` désigne cette adresse (`$VM_IP`) : remplace le placeholder par l'IP affichée ci-dessus. L'URL de clonage de l'**ancien** Gitea (`10.15.3.100:3008`) reste inchangée.

Créer l'utilisateur système et les répertoires :

```bash
adduser --system --shell /bin/bash --gecos 'Gitea' \
        --group --disabled-password --home "$GITEA_HOME" "$GITEA_USER"

mkdir -p /opt/gitea /var/lib/gitea/{custom,data,log} /etc/gitea
chown -R "$GITEA_USER":"$GITEA_USER" /var/lib/gitea /etc/gitea /opt/gitea
chmod 750 /etc/gitea
```

Télécharger le binaire :

```bash
wget -qO /tmp/gitea \
  "https://dl.gitea.com/gitea/${GITEA_VERSION}/gitea-${GITEA_VERSION}-linux-${GITEA_ARCH}"
install -m 0755 /tmp/gitea /usr/local/bin/gitea
rm -f /tmp/gitea
gitea --version
```

Écrire la configuration. **Le fichier `/etc/gitea/app.ini` contient des secrets générés localement : ne jamais le versionner.** Si le fichier existe déjà, ne pas l'écraser (sa configuration est conservée).

```bash
if [ ! -f /etc/gitea/app.ini ]; then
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
fi
```

Créer le service systemd et démarrer Gitea :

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

Vérification : `curl -I http://127.0.0.1:3008/` doit répondre. Si Gitea avait été installé avec une autre IP, corriger `DOMAIN` et `ROOT_URL` dans `/etc/gitea/app.ini`, puis `sudo systemctl restart gitea`.

## 2. Première configuration dans l'interface web

Ouvrir `http://IP-GITEA:3008` depuis un navigateur :

1. compléter l'assistant d'installation (la base SQLite est déjà déclarée dans `app.ini`) ;
2. créer le compte administrateur — son login servira de `<LOGIN-GITEA>` ci-dessous ;
3. créer le dépôt **`infra-reproductible`** vide (sans README automatique) dans ce compte.

Le mot de passe et le login du compte Gitea ne sont jamais à mettre dans le dépôt.

Revenir ensuite à la session `debian` :

```bash
exit    # quitter le shell root
```

## 3. Pousser `infra-reproductible` vers le nouveau Gitea

Cloner d'abord le dépôt depuis l'ancien Gitea, puis rediriger `origin` vers le nouveau :

```bash
sudo apt install -y git
git clone http://10.15.3.100:3008/edouard/infra-reproductible ~/infra-reproductible
cd ~/infra-reproductible

git status                                   # committer d'abord les éventuelles modifications
git remote -v                                # origin = ancien Gitea

git remote rename origin ancien-gitea         # garder l'ancien comme sauvegarde
git remote add origin http://IP-GITEA:3008/<LOGIN-GITEA>/infra-reproductible.git
git remote set-url origin http://IP-GITEA:3008/<LOGIN-GITEA>/infra-reproductible.git  # force la cible vers le nouveau Gitea
git push -u origin main
```

Le `git remote set-url origin` garantit que `origin` pointe bien vers le nouveau Gitea.

Git demande le login et le mot de passe (ou un jeton d'accès comme mot de passe) : **ne pas les mettre dans l'URL**, afin de ne pas les enregistrer dans `.git/config` ni dans l'historique du shell. `<LOGIN-GITEA>` est le nom exact du compte créé à l'étape 2, même s'il diffère de celui de l'ancien (`edouard`).

Vérification :

```bash
git remote -v
git ls-remote origin HEAD
```

Si le dépôt a été créé avec un README automatique, le push peut être refusé (*non-fast-forward*) : repartir d'un dépôt vide ou récupérer ce commit avec `git pull --allow-unrelated-histories origin main` avant de pousser.

## 4. Petit cours Git — les commandes essentielles

### Les quatre zones d'un dépôt

```text
fichiers locaux  --git add-->  index (staging)  --git commit-->  dépôt local  --git push-->  Gitea
        ^                                                                        |
        |----------------------------- git pull ---------------------------------|
```

- **Index / staging** : les modifications sélectionnées pour le prochain commit.
- **Dépôt local** : l'historique complet, présent même sans réseau.
- **Remote** : la copie distante ici hébergée par Gitea.

### Configuration initiale (une seule fois)

```bash
git config --global user.name "Prénom Nom"
git config --global user.email "prenom.nom@example.com"
git config --global init.defaultBranch main
```

### Commandes courantes

| Commande | Rôle | Exemple |
|----------|------|---------|
| `git clone <url>` | Récupérer un dépôt distant | `git clone http://IP-GITEA:3008/<LOGIN>/infra-reproductible.git` |
| `git status` | Voir les fichiers modifiés / non suivis | `git status` |
| `git diff` | Voir les modifications non indexées | `git diff` |
| `git add` | Ajouter au staging | `git add README.md` ou `git add -A` (tout) |
| `git commit` | Enregistrer le staging dans l'historique local | `git commit -m "fix: correction du README"` |
| `git log` | Consulter l'historique | `git log --oneline -5` |
| `git remote -v` | Liste des dépôts distants | `git remote -v` |
| `git remote add` | Ajouter un distant | `git remote add origin <url>` |
| `git remote set-url` | Corriger l'URL d'un distant | `git remote set-url origin <url>` |
| `git fetch` | Récupérer sans fusionner | `git fetch origin` |
| `git pull` | `fetch` + fusion dans la branche courante | `git pull origin main` |
| `git push` | Envoyer les commits locaux vers le distant | `git push -u origin main` |
| `git branch` | Lister / créer des branches | `git switch -c feature/mon-test` |
| `git merge` | Fusionner une branche | `git merge feature/mon-test` |

### Cycle de travail quotidien

```bash
git status                         # 1. regarder ce qui a changé
git add -A                         # 2. sélectionner les modifications
git commit -m "descriptif court"   # 3. créer un commit local
git pull --rebase origin main       # 4. récupérer les changements distants
git push origin main                # 5. envoyer vers Gitea
```

`-u` sur le premier `git push` associe la branche locale à la branche distante : ensuite `git push` sait où envoyer. Après un changement d'URL, utilise `git push -u origin main` pour repartir sur la bonne cible.

### Dans notre procédure

- `ancien-gitea` : l'ancien dépôt, gardé comme sauvegarde ;
- `origin` : le nouveau Gitea (`IP-GITEA`), cible des pushes ;
- le login/mot de passe demandé par Git correspond au compte créé à l'étape 2 (avec un **jeton d'accès** comme mot de passe) ;
- ne jamais mettre les identifiants dans l'URL : ils seraient enregistrés dans `.git/config` et dans l'historique du shell.
