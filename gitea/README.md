# Gitea — installation et configuration manuelle

Cette procédure installe et configure **Gitea** sur la VM opérateur Debian 12 issue du template `9000` créé dans [`operateur/`](../operateur/README.md). Il n'y a plus de script d'installation : chaque commande est documentée et rejouable.

## 1. Cloner la VM opérateur

Une fois le template créé, en cloner une VM opérateur (VMID libre à choisir) :

```bash
qm clone 9000 <VMID-OPERATEUR> --name operateur
qm disk resize <VMID-OPERATEUR> scsi0 40G                # VM arrêtée : disque agrandi à 40 Go
qm set <VMID-OPERATEUR> --ipconfig0 ip=IP-OPERATEUR/24,gw=PASSERELLE-NAT
qm start <VMID-OPERATEUR>
```

Le clone hérite du disque du template : on l'agrandit à **40 Go** avant le démarrage (`qm disk resize` exige une VM arrêtée).

Se connecter ensuite à la VM en SSH :

```bash
ssh -i ~/.ssh/devops_key debian@IP-OPERATEUR
```

L'IP est déjà fixée sur la VM par `qm set --ipconfig0` / cloud-init : elle n'est pas configurée ici.

## 2. Installer Gitea (binaire officiel, SQLite, systemd)

Toujours en session `debian`, passer en root et installer les paquets nécessaires à Gitea :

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

## 3. Première configuration dans l'interface web

Ouvrir `http://IP-GITEA:3008` depuis un navigateur :

1. compléter l'assistant d'installation (la base SQLite est déjà déclarée dans `app.ini`) ;
2. créer le compte administrateur — son login servira de `<LOGIN-GITEA>` ci-dessous ;
3. créer le dépôt **`infra-reproductible`** vide (sans README automatique) dans ce compte.

Le mot de passe et le login du compte Gitea ne sont jamais à mettre dans le dépôt.

Revenir ensuite à la session `debian` :

```bash
exit    # quitter le shell root
```

## 4. Pousser `infra-reproductible` vers le nouveau Gitea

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

Git demande le login et le mot de passe (ou un jeton d'accès comme mot de passe) : **ne pas les mettre dans l'URL**, afin de ne pas les enregistrer dans `.git/config` ni dans l'historique du shell. `<LOGIN-GITEA>` est le nom exact du compte créé à l'étape 3, même s'il diffère de celui de l'ancien (`edouard`).

Vérification :

```bash
git remote -v
git ls-remote origin HEAD
```

Si le dépôt a été créé avec un README automatique, le push peut être refusé (*non-fast-forward*) : repartir d'un dépôt vide ou récupérer ce commit avec `git pull --allow-unrelated-histories origin main` avant de pousser.
