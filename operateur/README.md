# Environnement opérateur — VMware Workstation + Proxmox

Ce dossier documente la **première étape du pipeline DevOps** : préparer une machine « opérateur » hébergeant Proxmox, puis créer dans Proxmox le template Debian 12 `VMID 9000` utilisé par le module Terraform [`proxmox-vm`](../terraform/modules/proxmox-vm/README.md).

> Cette page décrit la préparation en amont (Workstation, Proxmox, template `9000`). L'installation de Terraform, Ansible et Gitea sur la VM opérateur est désormais **manuelle** et décrite en section 7. Il n'y a plus de script d'installation.

## Prérequis sur la machine physique

- Assez de CPU et de RAM pour allouer **8 vCPU** et **20 Go** à la VM sans pénaliser l'hôte.
- Processeur avec virtualisation matérielle (Intel VT-x / AMD-V), activée dans le BIOS/UEFI.
- Droits administrateur pour installer VMware Workstation et, si nécessaire, désactiver Hyper-V.

## 1. Installation de VMware Workstation

Récupérer l'installateur `workstation` depuis l'emplacement fourni, puis lancer l'installation en suivant l'assistant.

## 2. Gestion des conflits Hyper-V

VMware Workstation et Hyper-V ne peuvent pas fonctionner simultanément. Si Workstation refuse de démarrer les VMs, utiliser le script **« nettoyage hyper-v »**, puis **redémarrer la machine physique** pour appliquer les changements.

## 3. Préparation de la machine virtuelle

Créer une nouvelle VM dans VMware Workstation avec :

| Ressource | Valeur |
|-----------|--------|
| vCPU | 8 |
| RAM | 20 Go |
| Disque dur | 200 Go |

Dans les **paramètres du processeur** de la VM, activer la **virtualisation imbriquée** (*Virtualize Intel VT-x/EPT* ou *Virtualize AMD-V/RVI*). Proxmox tournera en effet à l'intérieur de cette VM.

⚠️ Les 8 vCPU et les 20 Go de RAM doivent être réellement disponibles sur la machine physique, et la virtualisation doit être active dans le BIOS/UEFI.

## 4. Configuration réseau

Placer la VM en mode **NAT** dans VMware Workstation, puis noter les informations du réseau NAT :

| Information | Valeur à relever |
|-------------|------------------|
| Adresse réseau | `ADRESSE-RESEAU` |
| Masque | `MASQUE` |
| Passerelle NAT | `PASSERELLE-NAT` |

Ces valeurs serviront à configurer l'IP statique du template à l'étape 6.6.

## 5. Installation de Proxmox

Télécharger l'ISO depuis <https://www.proxmox.com/en/downloads>, monter l'ISO sur la VM et démarrer l'installation.

L'installation se déroule comme celle d'une Debian : laisser se guider, choisir le disque de 200 Go, définir le mot de passe root et l'adresse IP de Proxmox. À la fin, l'interface est accessible sur `https://<IP-PROXMOX>:8006`.

## 6. Création de la machine virtuelle Template

Toutes les commandes ci-dessous sont à exécuter dans le **shell du serveur Proxmox** (en SSH, par exemple avec MobaXterm).

### 6.1 Télécharger l'image Debian 12 cloud

```bash
cd /var/lib/vz/template/iso/
wget https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-genericcloud-amd64.qcow2
```

### 6.2 Créer la VM 9000

```bash
qm create 9000 --name debian12-template --memory 4096 --cores 4 --net0 virtio,bridge=vmbr0
```

### 6.3 Importer et rattacher le disque

```bash
qm importdisk 9000 debian-12-genericcloud-amd64.qcow2 local-lvm
qm set 9000 --scsihw virtio-scsi-pci
qm set 9000 --scsi0 local-lvm:vm-9000-disk-0
```

### 6.4 Ajouter le disque Cloud-Init, le boot, la console et l'agent

```bash
qm set 9000 --ide2 local-lvm:cloudinit
qm set 9000 --boot order=scsi0
qm set 9000 --serial0 socket --vga serial0
qm set 9000 --agent enabled=1
```

Le disque Cloud-Init permet de personnaliser automatiquement les VMs clonées au premier démarrage (utilisateur, clé SSH, réseau).

⚠️ `qm set 9000 --agent enabled=1` active le support de l'agent **côté Proxmox**. Le paquet `qemu-guest-agent` devra aussi être installé **dans Debian** (voir 6.8) pour que les fonctionnalités soient opérationnelles.

### 6.5 Créer la clé SSH et la déclarer dans le template

L'utilisateur cloud-init par défaut sera `debian`.

```bash
mkdir -p ~/.ssh
ssh-keygen -t ed25519 -C "devops@proxmox" -f ~/.ssh/devops_key
```

Connectez-vous en SSH à Proxmox avec MobaXterm et le compte `root`, puis récupérez la clé dans le dossier `.ssh`. Vous pourrez l'utiliser pour vous connecter aux VMs avec l'utilisateur `debian`.

```bash
qm set 9000 --sshkey ~/.ssh/devops_key.pub
qm set 9000 --ciuser debian
```

### 6.6 Configurer le réseau statique et le DNS

```bash
qm set 9000 --ipconfig0 ip=ADRESSE-IP/24,gw=PASSERELLE-NAT
qm set 9000 --nameserver 1.1.1.1
```

Remplacer `ADRESSE-IP` par l'IP choisie pour le template et `PASSERELLE-NAT` par la passerelle relevée à l'étape 4.

### 6.7 Démarrer la VM et tester la connexion SSH

```bash
qm start 9000
```

Depuis la machine opératrice :

```bash
ssh -i ~/.ssh/devops_key debian@ADRESSE-IP
```

### 6.8 Installer qemu-guest-agent dans Debian (avant le template)

Dans la VM Debian (en SSH) :

```bash
sudo dpkg --configure -a       # répare les paquets restés en attente de configuration
sudo apt update
sudo apt install -y qemu-guest-agent
sudo systemctl enable --now qemu-guest-agent
sudo systemctl status qemu-guest-agent --no-pager
```

`dpkg --configure -a` évite les erreurs `apt` lorsque des paquets sont restés en attente de configuration (installation interrompue, par exemple).

⚠️ Cette étape est obligatoire **avant** de transformer la VM en template : les clones hériteront ainsi de l'agent installé et Proxmox pourra les gérer correctement (arrêt propre, remontée d'IP, etc.).

### 6.9 Vérifier la configuration

Revenir au shell de Proxmox en quittant la session SSH ouverte dans la VM, puis vérifier :

```bash
exit                           # quitter la session SSH de la VM
qm config 9000
```

La sortie doit contenir notamment :

- le nom `debian12-template` ;
- `4096` Mo de mémoire et `4` cœurs ;
- le disque SCSI (`scsi0`) ;
- le disque Cloud-Init (`ide2`) ;
- la carte réseau VirtIO (`net0`) ;
- l'agent QEMU activé (`agent: enabled=1`) ;
- la clé SSH, l'utilisateur `debian` et la configuration IP.

### 6.10 Arrêter la VM et la transformer en template

```bash
qm stop 9000
qm template 9000
```

La VM 9000 devient un template Proxmox : elle n'est plus démarrable directement, mais sert de base aux nouveaux clones. C'est ce template que référence `template_vm_id = 9000` dans [`terraform/envs/dev/terraform.tfvars.example`](../terraform/envs/dev/terraform.tfvars.example).

## 7. Installer et configurer Gitea manuellement

### 7.1 Cloner la VM opérateur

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

### 7.2 Installer les prérequis (Terraform et Ansible)

Toujours en session `debian`, passer en root pour les installations :

```bash
sudo -i
apt update
apt install -y git curl wget unzip python3 python3-venv openssl ca-certificates gnupg lsb-release
```

**Terraform** (dépôt officiel HashiCorp) :

```bash
wget -qO- https://apt.releases.hashicorp.com/gpg \
  | gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
https://apt.releases.hashicorp.com $(lsb_release -cs) main" \
  > /etc/apt/sources.list.d/hashicorp.list
apt update && apt install -y terraform
terraform version
```

**Ansible** (paquet Debian) :

```bash
apt install -y ansible
ansible --version
```

Configuration Ansible minimale :

```bash
mkdir -p /etc/ansible
touch /etc/ansible/hosts
cat > /etc/ansible/ansible.cfg <<'EOF'
[defaults]
inventory           = /etc/ansible/hosts
host_key_checking   = False
retry_files_enabled = False
stdout_callback     = yaml

[ssh_connection]
pipelining = True
EOF
```

### 7.3 Installer Gitea (binaire officiel, SQLite, systemd)

Rester dans le shell root. Renseigner d'abord les valeurs locales :

```bash
VM_IP="$(ip -4 -o route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p' | head -n1 || hostname -I | awk '{print $1}')"
echo "IP utilisée pour Gitea : $VM_IP"

GITEA_PORT=3008
GITEA_VERSION=1.22.1
GITEA_USER=git
GITEA_HOME=/home/git
GITEA_ARCH="$(dpkg --print-architecture)"   # amd64 ou arm64
```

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

### 7.4 Première configuration dans l'interface web

Ouvrir `http://IP-OPERATEUR:3008` depuis un navigateur :

1. compléter l'assistant d'installation (la base SQLite est déjà déclarée dans `app.ini`) ;
2. créer le compte administrateur — son login servira de `<LOGIN-GITEA>` ci-dessous ;
3. créer le dépôt **`infra-reproductible`** vide (sans README automatique) dans ce compte.

Le mot de passe et le login du compte Gitea ne sont jamais à mettre dans le dépôt.

Revenir ensuite à la session `debian` :

```bash
exit    # quitter le shell root
```

### 7.5 Pousser `infra-reproductible` vers le nouveau Gitea

Cloner d'abord le dépôt depuis l'ancien Gitea, puis rediriger `origin` vers le nouveau :

```bash
sudo apt install -y git
git clone http://10.15.3.100:3008/edouard/infra-reproductible ~/infra-reproductible
cd ~/infra-reproductible

git status                                   # committer d'abord les éventuelles modifications
git remote -v                                # origin = ancien Gitea

git remote rename origin ancien-gitea         # garder l'ancien comme sauvegarde
git remote add origin http://IP-VM:3008/<LOGIN-GITEA>/infra-reproductible.git
git push -u origin main
```

Git demande le login et le mot de passe (ou un jeton d'accès comme mot de passe) : **ne pas les mettre dans l'URL**, afin de ne pas les enregistrer dans `.git/config` ni dans l'historique du shell. `<LOGIN-GITEA>` est le nom exact du compte créé à l'étape 7.4, même s'il diffère de celui de l'ancien (`edouard`).

Vérification :

```bash
git remote -v
git ls-remote origin HEAD
```

Si le dépôt a été créé avec un README automatique, le push peut être refusé (*non-fast-forward*) : repartir d'un dépôt vide ou récupérer ce commit avec `git pull --allow-unrelated-histories origin main` avant de pousser.

### 7.6 Clé SSH pour Terraform

Terraform injecte une clé publique dans les VMs via cloud-init. Générer la paire `ed25519` depuis la session `debian` (chemin attendu par défaut par `variables.tf`) :

```bash
mkdir -p ~/.ssh && chmod 700 ~/.ssh
ssh-keygen -t ed25519 -N '' -C 'operateur-terraform' -f ~/.ssh/id_ed25519
cat ~/.ssh/id_ed25519.pub >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
cat ~/.ssh/id_ed25519.pub
```

Le fichier [`terraform/envs/dev/variables.tf`](../terraform/envs/dev/variables.tf) utilise par défaut `admin_ssh_public_key_path = "~/.ssh/id_ed25519.pub"` : avec ce chemin, **rien à changer dans `terraform.tfvars`**. Si la clé est générée ailleurs, ajouter dans `terraform.tfvars` :

```hcl
admin_ssh_public_key_path = "/chemin/vers/ma_cle.pub"
```

La **clé privée ne doit jamais être versionnée** ni copiée dans le dépôt : elle reste dans `~/.ssh` de la VM opératrice.

## 8. Suite du pipeline

1. déployer les VMs avec [`terraform/`](../terraform/README.md) (étape 2) ;
2. provisionner avec [`ansible/`](../ansible/) (étape 3) ;
3. construire et déployer les conteneurs avec [`docker/`](../docker/) (étape 4).
