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

> Dans la suite, `IP-GITEA` désigne cette adresse (`$VM_IP`, par exemple `192.168.10.100`) : remplace le placeholder par l'IP affichée ci-dessus. C'est cette même URL qui sert au clonage du dépôt dans les étapes 3 à 5.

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
2. créer le compte administrateur — son login servira de `LOGIN-GITEA` ci-dessous ;
3. créer le dépôt **`infra-devops`** vide (sans README automatique) dans ce compte.

Le mot de passe et le login du compte Gitea ne sont jamais à mettre dans le dépôt. Une fois l'assistant terminé, Gitea passe `INSTALL_LOCK = true` dans `/etc/gitea/app.ini` : c'est la valeur attendue, ne pas la remettre à `false`.

Revenir ensuite à la session `debian` :

```bash
exit    # quitter le shell root
```

## 3. Cloner ce dépôt depuis GitHub

Clone ce dépôt depuis GitHub : `git clone https://github.com/edo-ops/infra-devops.git`.

```bash
git clone https://github.com/edo-ops/infra-devops.git ~/infra-devops
cd ~/infra-devops
```

Le dossier `~/infra-devops` est celui que tu utiliseras dans la suite.

## 4. Mettre le dépôt dans ton Gitea

Tu as le code depuis l'étape 3 : ajoute ton Gitea comme distant et pousse la branche `main`.

```bash
cd ~/infra-devops
git remote add gitea http://IP-GITEA:3008/LOGIN-GITEA/infra-devops.git
git remote -v                                # origin = GitHub, gitea = ton labo
git push -u gitea main
```

Si tu n'as pas encore de copie locale, tu peux partir directement de ton Gitea :

```bash
sudo apt install -y git
git clone http://IP-GITEA:3008/LOGIN-GITEA/infra-devops.git ~/infra-devops
cd ~/infra-devops
git status                                   # arbre propre attendu
git log --oneline -3                         # historique récupéré
```

Git demande le login et le mot de passe (ou un jeton d'accès comme mot de passe) : **ne pas les mettre dans l'URL**, afin de ne pas les enregistrer dans `.git/config` ni dans l'historique du shell. `LOGIN-GITEA` est le nom exact du compte créé à l'étape 2.

Vérification :

```bash
git remote -v
git ls-remote gitea HEAD        # ou origin si tu as cloné directement depuis ton Gitea
```

Si le dépôt a été créé avec un README automatique alors que tu pousses un historique existant, le push peut être refusé (*non-fast-forward*) : repartir d'un dépôt vide ou récupérer ce commit avec `git pull --allow-unrelated-histories gitea main` avant de pousser.

## 5. Les commandes essentielles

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
| `git clone <url>` | Récupérer un dépôt distant | `git clone http://IP-GITEA:3008/LOGIN-GITEA/infra-devops.git` |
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

`-u` sur le premier `git push` associe la branche locale à la branche distante : ensuite `git push` sait où envoyer. Après un changement d'URL du distant, `git push -u origin main` réassocie la branche à la nouvelle cible.

### Dans notre procédure

- `origin` : GitHub si tu as cloné à l'étape 3, sinon ton Gitea ; `gitea` : distant ajouté à l'étape 4 pour pousser vers ton labo ;
- le login/mot de passe demandé par Git correspond au compte créé à l'étape 2 (avec un **jeton d'accès** comme mot de passe) ;
- ne jamais mettre les identifiants dans l'URL : ils seraient enregistrés dans `.git/config` et dans l'historique du shell.

## 6. Sauvegarde minimale

Le serveur Gitea stocke trois choses à préserver : la configuration (qui contient `SECRET_KEY` et `INTERNAL_TOKEN`), la base SQLite et les dépôts. Depuis la VM opératrice :

```bash
sudo install -d -m 0700 /home/debian/sauvegardes
sudo tar czf /home/debian/sauvegardes/gitea-$(date +%F).tar.gz \
  /etc/gitea/app.ini \
  /var/lib/gitea/data/gitea.db \
  /var/lib/gitea/data/repositories \
  /var/lib/gitea/custom
sudo chown debian:debian /home/debian/sauvegardes/gitea-*.tar.gz
```

La sauvegarde contient des secrets : la garder hors du dépôt Git et hors du partage web. Pour restaurer, arrêter le service (`sudo systemctl stop gitea`), remettre les fichiers en place en conservant leurs droits (`git:git`), puis redémarrer le service.

## 7. Actions Gitea (non utilisées dans ce TP)

Le pipeline décrit ici ne dépend pas des Actions Gitea. Si un runner est enregistré dans le labo mais renvoie des `500 Internal Server Error` sur `/api/actions/runner.v1.RunnerService/FetchTask` (visible dans `/var/lib/gitea/log/gitea.log`), vérifier sa version et sa configuration : ce bruit n'empêche pas l'interface web de répondre, mais il peut perturber une future étape CI.

**Étape suivante :** [Terraform — déploiement reproductible](../terraform/README.md)
