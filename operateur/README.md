# Environnement opérateur — VMware Workstation + Proxmox

Ce dossier documente la **première étape du pipeline DevOps** : préparer une machine « opérateur » hébergeant Proxmox, puis créer dans Proxmox le template Debian 12 `VMID 9000` utilisé par le module Terraform [`proxmox-vm`](../terraform/modules/proxmox-vm/README.md).

> Cette page décrit la préparation en amont (Workstation, Proxmox, template `9000`). L'installation de Terraform, Ansible et Gitea sur la VM opérateur est assurée par [`setup_operateur.sh`](./setup_operateur.sh), décrit en section 7.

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

## 7. Script d'installation de la VM opérateur

Une fois le template créé, en cloner une VM opérateur (VMID libre à choisir) :

```bash
qm clone 9000 <VMID-OPERATEUR> --name operateur
qm disk resize <VMID-OPERATEUR> scsi0 40G                # VM arrêtée : agrandissement du disque à 40 Go
qm set <VMID-OPERATEUR> --ipconfig0 ip=IP-OPERATEUR/24,gw=PASSERELLE-NAT
qm start <VMID-OPERATEUR>
```

Le clone hérite du disque du template : on l'agrandit à **40 Go** avant le démarrage (la commande `qm disk resize` exige une VM arrêtée).

Se connecter ensuite à la VM en SSH, **cloner le dépôt**, puis lancer le script depuis le clone :

```bash
ssh -i ~/.ssh/devops_key debian@IP-OPERATEUR
sudo apt update && sudo apt install -y git       # git est nécessaire pour cloner

git clone http://10.15.3.100:3008/edouard/infra-reproductible ~/infra-reproductible
cd ~/infra-reproductible/operateur
sudo ./setup_operateur.sh
```

Le clone vient de `http://10.15.3.100:3008/edouard/infra-reproductible`. Git n'est pas encore présent sur la VM issue du template : on l'installe avant le clone. Le script est marqué exécutable dans Git (`100755`), donc il se lance directement.

Si le compte du **nouveau** Gitea a un autre nom, ajouter `REPO_OWNER=<login>` à la commande du script (voir le tableau des variables plus bas) : `sudo REPO_OWNER=<login> ./setup_operateur.sh`.

Au démarrage, le script **demande les paramètres** (IP, ports/versions, utilisateurs, dépôt, mode d'installation d'Ansible, chemin de la clé SSH…). Une simple touche `Entrée` garde la valeur proposée entre crochets. Toute variable déjà définie dans l'environnement n'est pas demandée, et `sudo INTERACTIVE=0 ./setup_operateur.sh` lance l'installation sans aucune question.

Le clone est fait **avant** le script : on travaille directement sur le code versionné. Le script détecte que `~/infra-reproductible` existe déjà et n'y touche pas ; son étape de clone sert uniquement de repli si le dépôt n'était pas présent.

Si aucun Gitea n'est encore accessible pour faire le clone, copier le seul dossier `operateur/` sur la VM (`scp -r operateur debian@IP-OPERATEUR:~/`), puis lancer le script : il installera Gitea et tentera le clone à la fin.

Le script est **idempotent** : il conserve les configurations existantes (`/etc/gitea/app.ini`, `/etc/ansible/ansible.cfg`), ne réinstalle que ce qui manque et peut être relancé sans casser l'installation. Il :

1. installe les paquets de base ;
2. installe **Terraform** depuis le dépôt officiel HashiCorp ;
3. installe **Ansible** depuis les dépôts Debian (repli via un venv Python si le paquet est absent) ;
4. installe **Gitea** (binaire officiel, utilisateur dédié, SQLite, service systemd) sur le port `3008` ;
5. crée le dépôt `infra-reproductible` dans Gitea via l'API **si `GITEA_TOKEN` est fourni** (sinon à créer dans l'interface web) ;
6. clone `infra-reproductible` dans le dossier personnel de l'utilisateur **si le dépôt n'y est pas déjà** ;
7. **génère la paire de clés SSH `ed25519`** utilisée par Terraform pour injecter la clé publique dans les VMs via cloud-init ;
8. **écrit `terraform.tfvars` et l'inventaire Ansible** à partir des réponses (1 à 5 VMs), et range les secrets dans un fichier local hors du dépôt.

Le nom du compte Gitea n'est pas figé : il se transmet avec `REPO_OWNER=<login>` ou est détecté depuis le jeton (`GITEA_TOKEN`). Le dépôt peut aussi être renommé avec `REPO_NAME`. Terraform peut être épinglé à une version précise (`TERRAFORM_VERSION`) et Ansible installé par `apt` ou dans un venv (`ANSIBLE_MODE`).

### Variables surchargeables

| Variable | Défaut | Rôle |
|----------|--------|------|
| `VM_IP` | détectée via la route par défaut (`ip route get`), repli `hostname -I` | IP utilisée comme domaine Gitea (à forcer si la VM est derrière NAT ou redirection de port) |
| `GITEA_PORT` | `3008` | Port HTTP de Gitea |
| `GITEA_VERSION` | `1.22.1` | Version du binaire Gitea |
| `GITEA_USER` | `debian` | Utilisateur système de Gitea |
| `TARGET_USER` | utilisateur `sudo` | Propriétaire du dépôt cloné |
| `REPO_OWNER` | `debian` | Login du compte Gitea (détecté via `GITEA_TOKEN` si fourni) |
| `REPO_NAME` | `infra-reproductible` | Nom du dépôt dans Gitea |
| `GITEA_TOKEN` | absent | Jeton Gitea (scope `repo`) pour créer le dépôt et détecter le login — à passer sur la ligne de commande, jamais à versionner |
| `REPO_URL` | `http://VM_IP:3008/REPO_OWNER/REPO_NAME.git` | URL du dépôt à cloner (surcharge explicite) |
| `REPO_DIR` | `$HOME/infra-reproductible` | Dossier de destination du clone |
| `TERRAFORM_VERSION` | vide (dernière version via le dépôt HashiCorp) | Version exacte de Terraform à télécharger |
| `ANSIBLE_MODE` | `apt` | `apt` (paquet Debian) ou `venv` (pip dans `/opt/ansible-venv`) |
| `ANSIBLE_VERSION` | vide (dernière) | Version d'Ansible à installer dans le venv |
| `ANSIBLE_INVENTORY` | `/etc/ansible/hosts` | Inventaire écrit dans `ansible.cfg` |
| `ANSIBLE_HOST_KEY_CHECKING` | `False` | Paramètre `host_key_checking` de `ansible.cfg` |
| `SSH_KEY_PATH` | `$HOME/.ssh/id_ed25519` | Clé privée générée pour Terraform (jamais versionnée) |
| `SSH_KEY_COMMENT` | `operateur-terraform` | Commentaire de la clé publique |
| `INTERACTIVE` | `1` | `0` : aucune question, valeurs par défaut |
| `PROXMOX_HOST` | `0.0.0.0` | IP/hôte de Proxmox (à remplacer par la vraie IP lors de la configuration) |
| `PROXMOX_API_PORT` | `8006` | Port HTTPS de l'API Proxmox |
| `PROXMOX_INSECURE` | `true` | Accepter le certificat auto-signé |
| `PROXMOX_NODE` | `labo` | Nœud Proxmox cible |
| `TEMPLATE_VM_ID` | `9000` | Template Debian 12 à cloner |
| `BRIDGE` / `VLAN_ID` | `vmbr0` / `0` | Réseau des VMs (`0` si aucun VLAN) |
| `DISK_DATASTORE` | `local-lvm` | Datastore des disques `scsi0` |
| `ADMIN_USER` | `debian` | Utilisateur cloud-init des VMs |
| `STARTED` / `ON_BOOT` | `false` / `true` | Démarrage à la création / au boot |
| `PROXMOX_API_TOKEN` | vide | Token API Proxmox (saisi masqué, stocké hors du dépôt) |
| `ADMIN_PASSWORD` | vide | Mot de passe cloud-init (saisi masqué, stocké hors du dépôt) |
| `VM_COUNT` | `1` | Nombre de VMs à déployer (1 à 5) |
| `VM_ID_1..5`, `VM_NAME_1..5`, `VM_IP_1..5`, `VM_GATEWAY_1..5`, `VM_DNS_1..5`, `VM_CORES_1..5`, `VM_MEMORY_1..5`, `VM_DISK_1..5` | voir questions | Paramètres de chaque VM (VMID, nom, IP/masque, passerelle, DNS, vCPU, RAM en Mo, disque en Go) |

L'IP n'est **pas configurée** par le script : elle est déjà fixée sur la VM par `qm set --ipconfig0` / cloud-init. Le script la lit uniquement pour construire l'URL de Gitea. L'architecture des binaires (`amd64` ou `arm64`) est détectée automatiquement avec `dpkg --print-architecture`.

Exemple : `sudo REPO_OWNER=mon-login GITEA_PORT=3008 ./setup_operateur.sh`. Ajouter `GITEA_TOKEN=<jeton>` pour que le dépôt soit créé automatiquement via l'API.

⚠️ À la première visite de Gitea (`http://VM_IP:3008`), compléter l'assistant d'installation puis créer le dépôt `infra-reproductible`. Le fichier `/etc/gitea/app.ini` contient des clés générées localement : ne pas le versionner.

Le résumé affiche l'URL **réellement configurée** dans `app.ini` (et l'IP utilisée par le script), avec un avertissement si elles ne correspondent pas. Si Gitea avait déjà été installé avec une autre IP, sa configuration est conservée : corriger `DOMAIN` et `ROOT_URL` dans `/etc/gitea/app.ini` puis `sudo systemctl restart gitea`, ou supprimer le fichier et relancer le script avec le bon `VM_IP`.

### 7.1 Pousser `infra-reproductible` vers le nouveau Gitea

Le clone local pointe encore vers l'ancien Gitea (`origin`). Une fois le compte créé dans le nouveau Gitea, créer le dépôt `infra-reproductible` **vide** dans l'interface web (`http://IP-VM:3008` → **+** → *New Repository*, sans initialiser de README), puis depuis le clone :

```bash
cd ~/infra-reproductible
git status                                   # committer d'abord les éventuelles modifications
git remote -v                                # origin = ancien Gitea

git remote rename origin ancien-gitea         # garder l'ancien comme sauvegarde
git remote add origin http://IP-VM:3008/<LOGIN-GITEA>/infra-reproductible.git
git push -u origin main
```

Git demande le login et le mot de passe (ou un jeton d'accès comme mot de passe) : **ne pas les mettre dans l'URL**, afin de ne pas les enregistrer dans `.git/config` ni dans l'historique du shell. `<LOGIN-GITEA>` est le nom exact du compte créé dans le nouveau Gitea, même s'il diffère de celui de l'ancien.

Vérification :

```bash
git remote -v
git ls-remote origin HEAD
```

Si le dépôt a été créé avec un README automatique, le push peut être refusé (*non-fast-forward*) : repartir d'un dépôt vide ou récupérer ce commit avec `git pull --allow-unrelated-histories origin main` avant de pousser.

Variante : pour créer le dépôt sans passer par l'interface web, générer un jeton avec le scope `repo` dans Gitea (*Paramètres utilisateur → Applications → Generate New Token*), puis relancer le script avec `sudo GITEA_TOKEN=<jeton> REPO_OWNER=<LOGIN-GITEA> ./setup_operateur.sh`. Le script créera le dépôt via l'API ; le push ci-dessus reste nécessaire pour transférer le code.

### 7.2 Clé SSH pour Terraform

Le script crée (s'il n'existe pas) une paire de clés `ed25519` dans `~/.ssh/id_ed25519` avec les droits `600`, et ajoute la clé publique dans `~/.ssh/authorized_keys`. C'est cette clé publique que Terraform injecte dans les VMs déployées via cloud-init : sans elle, le `terraform apply` échoue ou les VMs ne sont pas accessibles en SSH.

```bash
cat ~/.ssh/id_ed25519.pub
```

Le fichier [`terraform/envs/dev/variables.tf`](../terraform/envs/dev/variables.tf) utilise par défaut `admin_ssh_public_key_path = "~/.ssh/id_ed25519.pub"` : avec le chemin par défaut, **rien à changer dans `terraform.tfvars`**. Si la clé a été générée ailleurs (question `SSH_KEY_PATH`), ajouter dans `terraform.tfvars` :

```hcl
admin_ssh_public_key_path = "/chemin/vers/ma_cle.pub"
```

La **clé privée ne doit jamais être versionnée** ni copiée dans le dépôt : elle reste dans `~/.ssh` de la VM opératrice. Pour une réinstallation, le script conserve la clé existante (idempotence).

### 7.3 Paramètres Terraform et inventaire Ansible

Après les paramètres Gitea/Ansible, le script demande :

- **Proxmox** : IP/hôte, port de l'API, certificat auto-signé, nœud, VMID du template, bridge, VLAN, datastore ;
- **cloud-init** : utilisateur, démarrage à la création/au boot ;
- **secrets saisis masqués** : token API Proxmox et mot de passe cloud-init ;
- **VMs** : nombre (1 à 5), puis pour chacune VMID, nom, IP avec masque, passerelle, DNS, vCPU, RAM et taille du disque.

Le script produit alors :

| Fichier | Contenu |
|---------|---------|
| `terraform/envs/dev/terraform.tfvars` | `vms = [...]` avec une entrée par VM, ainsi que les réglages Proxmox (aucun secret). Un fichier existant est sauvegardé en `.bak.<horodatage>`. |
| `~/.config/infra-reproductible/terraform.env` | `export TF_VAR_proxmox_api_token=...` et `TF_VAR_admin_password=...`, droits `600`, **hors du dépôt**. |
| `ansible/inventory/hosts.ini` et `/etc/ansible/hosts` | Groupe `[proxmox_vms]` avec `ansible_host`, `ansible_user` et `ansible_ssh_private_key_file` pour chaque VM. |

Pour déployer :

```bash
cd ~/infra-reproductible/terraform/envs/dev
source ~/.config/infra-reproductible/terraform.env   # charge les 2 secrets (sinon Terraform les demandera)
terraform init
terraform validate
terraform plan -input=false
terraform apply
terraform output vms
```

`-input=false` garantit qu'aucune question interactive n'est posée : toutes les valeurs non sensibles ont désormais un défaut dans `variables.tf`, et les réponses du script sont dans `terraform.tfvars`. Si Terraform se plaint d'une variable manquante avec `-input=false`, c'est que `terraform.tfvars` n'est pas dans le répertoire courant ou que le fichier de secrets n'a pas été sourcé.

Le clone du template conserve son `scsi0` ; le module redimensionne le disque à la taille demandée. Le format multi-VM fonctionne pour **1 comme pour 5 VMs** (le format historique à une seule VM reste accepté si `vms` est absent). Voir aussi [`terraform/envs/dev/README.md`](../terraform/envs/dev/README.md) et [`ansible/`](../ansible/README.md).

## 8. Suite du pipeline

1. déployer les VMs avec [`terraform/`](../terraform/README.md) (étape 2) ;
2. provisionner avec [`ansible/`](../ansible/) (étape 3) ;
3. construire et déployer les conteneurs avec [`docker/`](../docker/) (étape 4).
