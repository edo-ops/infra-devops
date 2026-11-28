# Création de l'environnement virtualisé et de la VM opérateur

Ce dossier documente la **première étape du pipeline DevOps** : installer VMWare Workstation et Proxmox, puis créer le template Debian 12 `VMID 9000` qui servira de base aux machines déployées ensuite.

> Cette page décrit la préparation en amont (Workstation, Proxmox, template `9000`) et la création de la VM opérateur (section 7). L'installation et la configuration de **Gitea** sont décrites dans [`gitea/README.md`](../gitea/README.md).

## Prérequis sur la machine physique

- Assez de CPU et de RAM pour allouer **8 vCPU** et **10 Go de RAM** à la VM sans pénaliser l'hôte.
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
| RAM | 10 Go |
| Disque dur | 200 Go |

Dans les **paramètres du processeur** de la VM, activer la **virtualisation imbriquée** (*Virtualize Intel VT-x/EPT* ou *Virtualize AMD-V/RVI*). Proxmox tournera en effet à l'intérieur de cette VM.

⚠️ Les 8 vCPU et les 10 Go de RAM doivent être réellement disponibles sur la machine physique, et la virtualisation doit être active dans le BIOS/UEFI.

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

Toutes les commandes ci-dessous sont à exécuter dans le **shell du serveur Proxmox** (ou en SSH, par exemple avec MobaXterm).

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
qm set 9000 --cipassword 'debian'
```

> Cette clé `devops_key` appartient au **serveur Proxmox** : elle sert à se connecter au template et aux VMs créées manuellement depuis Proxmox. La VM opératrice utilisera sa propre clé `~/.ssh/id_ed25519` (voir [`terraform/README.md`](../terraform/README.md#3-clé-ssh-pour-cloud-init)) pour les étapes 3 et 4. Attention : au premier `terraform apply`, cloud-init applique la liste `admin_ssh_keys` à la VM `docker` ; c'est donc `id_ed25519` qui est garantie dans cette VM, pas nécessairement `devops_key`.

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

La VM 9000 devient un template Proxmox : elle n'est plus démarrable directement, mais sert de base aux nouveaux clones.

## 7. Créer la VM opérateur

Une fois le template créé, en cloner une VM opérateur (VMID libre à choisir) :

```bash
qm clone 9000 VMID-OPERATEUR --name operateur
qm disk resize VMID-OPERATEUR scsi0 40G                  # VM arrêtée : disque agrandi à 40 Go
qm set VMID-OPERATEUR --ipconfig0 ip=IP-OPERATEUR/24,gw=PASSERELLE-NAT
qm start VMID-OPERATEUR
```

Le clone hérite du disque du template : on l'agrandit à **40 Go** avant le démarrage (`qm disk resize` exige une VM arrêtée).

Se connecter ensuite à la VM en SSH :

```bash
ssh -i ~/.ssh/devops_key debian@IP-OPERATEUR
```

L'IP est déjà fixée sur la VM par `qm set --ipconfig0` / cloud-init : elle n'est pas configurée ici.

## 8. Installation et configuration de Gitea

**Étape suivante :** [Gitea — installation et configuration manuelle](../gitea/README.md)
