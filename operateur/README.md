# Étape 1 — Préparation de l'environnement et création de la VM opérateur

## Présentation

Cette première étape consiste à préparer l'environnement virtualisé du laboratoire DevOps.

L'objectif est d'installer VMware Workstation, de déployer Proxmox VE, puis de créer un template Debian 12 qui servira de base à la VM opérateur et aux futures machines virtuelles.

## Objectifs

À la fin de cette étape, vous serez capable de :

- Installer et configurer VMware Workstation.
- Comprendre le fonctionnement de la virtualisation imbriquée.
- Installer Proxmox VE dans une machine virtuelle.
- Créer un template Debian 12 avec Cloud-Init.
- Préparer une VM opérateur à partir de ce template.

## Architecture

L'environnement repose sur une machine virtuelle VMware hébergeant Proxmox VE.

| Élément | Rôle |
|:---|:---|
| VMware Workstation | Hébergement de Proxmox |
| Proxmox VE | Hyperviseur et gestion des VM |
| Template Debian 12 | Modèle pour les futures machines |
| VM opérateur | Poste d'administration du laboratoire |

---

## Déroulement de l'installation

### 1. Installation de VMware Workstation

Télécharger et installer VMware Workstation depuis l'emplacement fourni, puis suivre les instructions de l'assistant d'installation.

### 2. Gestion des conflits Hyper-V

VMware Workstation et Hyper-V peuvent entrer en conflit.

Si les machines virtuelles refusent de démarrer, utiliser le script **« nettoyage hyper-v »**, puis redémarrer la machine physique.

### 3. Création de la VM Proxmox

Créer une nouvelle machine virtuelle dans VMware Workstation avec les caractéristiques suivantes :

| Ressource | Valeur |
|:---|:---|
| vCPU | 8 |
| RAM | 10 Go |
| Disque | 200 Go |
| Réseau | NAT |

Dans les paramètres du processeur, activer la **virtualisation imbriquée** (*Virtualize Intel VT-x/EPT* ou *Virtualize AMD-V/RVI*).

> **Attention :** la machine physique doit disposer des ressources nécessaires et la virtualisation matérielle doit être activée dans le BIOS/UEFI.

### 4. Configuration réseau

La VM doit être configurée en mode NAT.

Dans VMware Workstation, ouvrir le Virtual Network Editor et relever les informations du réseau NAT :

| Information | Description |
|:---|:---|
| Adresse réseau | Réseau utilisé par le laboratoire |
| Masque | Masque de sous-réseau |
| Passerelle NAT | Passerelle du réseau |

Ces informations seront nécessaires pour configurer les adresses IP des machines virtuelles.

### 5. Installation de Proxmox VE

Télécharger l'ISO depuis le site officiel :

https://www.proxmox.com/en/downloads

Monter l'ISO sur la VM créée précédemment et démarrer l'installation.

Suivre l'assistant d'installation en sélectionnant le disque de 200 Go et en définissant les paramètres administrateur et réseau.

Une fois l'installation terminée, l'interface Web est accessible à l'adresse :

`https://IP-PROXMOX:8006`

### 6. Création du template Debian 12

Toutes les commandes de cette section sont à exécuter dans le shell de Proxmox, ou en SSH avec un outil comme MobaXterm.

#### 6.1 Télécharger l'image Debian

```bash
cd /var/lib/vz/template/iso/
wget https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-genericcloud-amd64.qcow2
```

#### 6.2 Créer la VM

```bash
qm create 9000 --name debian12-template --memory 4096 --cores 4 --net0 virtio,bridge=vmbr0
```

#### 6.3 Importer le disque

```bash
qm importdisk 9000 debian-12-genericcloud-amd64.qcow2 local-lvm
qm set 9000 --scsihw virtio-scsi-pci
qm set 9000 --scsi0 local-lvm:vm-9000-disk-0
```

#### 6.4 Configurer Cloud-Init

```bash
qm set 9000 --ide2 local-lvm:cloudinit
qm set 9000 --boot order=scsi0
qm set 9000 --serial0 socket --vga serial0
qm set 9000 --agent enabled=1
```

Cloud-Init permettra de personnaliser automatiquement les futures machines clonées : utilisateur, clé SSH et réseau.

#### 6.5 Configurer la clé SSH

L'utilisateur utilisé par Cloud-Init sera `debian`.

Créer une paire de clés SSH sur Proxmox :

```bash
mkdir -p ~/.ssh
ssh-keygen -t ed25519 -C "devops@proxmox" -f ~/.ssh/devops_key
```

Déclarer la clé publique dans le template :

```bash
qm set 9000 --sshkey ~/.ssh/devops_key.pub
qm set 9000 --ciuser debian
qm set 9000 --cipassword 'debian'
```

> Cette clé `devops_key` est créée sur Proxmox. La VM opérateur utilisera également sa propre clé SSH pour les étapes suivantes. Voir la documentation [Terraform](../terraform/README.md#3-clé-ssh-pour-cloud-init).

#### 6.6 Configurer le réseau et le DNS

```bash
qm set 9000 --ipconfig0 ip=ADRESSE-IP/24,gw=PASSERELLE-NAT
qm set 9000 --nameserver 1.1.1.1
```

Remplacer `ADRESSE-IP` par une adresse disponible dans le réseau NAT et `PASSERELLE-NAT` par la passerelle relevée à l'étape 4.

#### 6.7 Démarrer et tester la VM

```bash
qm start 9000
```

Tester la connexion SSH :

```bash
ssh -i ~/.ssh/devops_key debian@ADRESSE-IP
```

#### 6.8 Installer l'agent QEMU

Dans la VM Debian, exécuter :

```bash
sudo dpkg --configure -a
sudo apt update
sudo apt install -y qemu-guest-agent
sudo systemctl enable --now qemu-guest-agent
sudo systemctl status qemu-guest-agent --no-pager
```

L'agent QEMU permet à Proxmox de communiquer avec la VM et de récupérer certaines informations, notamment son adresse IP.

> **Important :** cette installation doit être réalisée avant la création du template afin que les futures VM clonées disposent également de l'agent.

#### 6.9 Vérifier la configuration

Revenir au shell Proxmox et exécuter :

```bash
exit
qm config 9000
```

Vérifier notamment la présence :
- du disque SCSI ;
- du disque Cloud-Init ;
- de la carte réseau ;
- de l'agent QEMU ;
- de la clé SSH et de l'utilisateur `debian`.

#### 6.10 Transformer la VM en template

Arrêter la VM et la convertir en template :

```bash
qm stop 9000
qm template 9000
```

Le template Debian 12 `9000` est maintenant prêt à être utilisé pour créer de nouvelles machines virtuelles.

### 7. Création de la VM opérateur

Cloner le template pour créer la VM opérateur.

Remplacer `VMID-OPERATEUR` et `IP-OPERATEUR` par les valeurs choisies pour le laboratoire.

```bash
qm clone 9000 VMID-OPERATEUR --name operateur
qm disk resize VMID-OPERATEUR scsi0 40G
qm set VMID-OPERATEUR --ipconfig0 ip=IP-OPERATEUR/24,gw=PASSERELLE-NAT
qm start VMID-OPERATEUR
```

Le disque de la VM opérateur est agrandi à 40 Go avant son démarrage.

Se connecter ensuite à la VM :

```bash
ssh -i ~/.ssh/devops_key debian@IP-OPERATEUR
```

L'adresse IP est appliquée par Cloud-Init : aucune configuration réseau supplémentaire n'est nécessaire dans Debian.

---

## Étape suivante

La VM opérateur est maintenant prête.

Poursuivre avec l'installation et la configuration de Gitea :

**[Étape 2 — Installation de Gitea](../gitea/README.md)**
