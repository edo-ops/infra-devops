# Étape 2 — Déploiement de la VM Docker avec Terraform

## Présentation

Cette étape consiste à utiliser **Terraform** pour créer automatiquement une machine virtuelle Debian 12 sur Proxmox.

La VM sera créée à partir du template préparé lors de la première étape. Elle servira de base pour l'installation de Docker et le déploiement des services du laboratoire.

## Objectifs

À la fin de cette étape, vous serez capable de :

- Installer Terraform sur la VM opérateur.
- Configurer l'accès à l'API Proxmox.
- Utiliser un fichier de variables Terraform.
- Déployer une machine virtuelle à partir d'un template.
- Récupérer les informations de la VM créée.
- Déployer une seconde machine virtuelle

## Architecture

| Élément | Rôle |
|:---|:---|
| VM opérateur | Exécution de Terraform |
| Terraform | Automatisation de la création de VM |
| Proxmox | Hébergement de la VM |
| Template Debian 12 | Modèle utilisé pour le clonage |
| VM Docker | Machine créée par Terraform |

---

## Déroulement du déploiement

### 1. Installation de Terraform

Les commandes suivantes sont à exécuter depuis la VM opérateur Debian 12.

Installer les paquets nécessaires :

```bash
sudo apt update
sudo apt install -y wget unzip gnupg ca-certificates lsb-release
```

Ajouter le dépôt officiel HashiCorp :

```bash
wget -qO- https://apt.releases.hashicorp.com/gpg \
  | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg

echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
https://apt.releases.hashicorp.com $(lsb_release -cs) main" \
  | sudo tee /etc/apt/sources.list.d/hashicorp.list
```

Installer Terraform :

```bash
sudo apt update
sudo apt install -y terraform
terraform version
```

La version installée doit être supérieure ou égale à `1.5`.

### 2. Création de la clé SSH

Terraform utilisera une clé SSH pour permettre à Ansible de se connecter à la future VM Docker.

Créer une paire de clés sur la VM opérateur :

```bash
mkdir -p ~/.ssh
chmod 700 ~/.ssh

ssh-keygen -t ed25519 -N '' -C 'operateur-terraform' -f ~/.ssh/id_ed25519
```

Ajouter la clé publique aux clés autorisées :

```bash
cat ~/.ssh/id_ed25519.pub >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
```

La clé publique sera utilisée par Cloud-Init lors de la création de la VM.

> La clé privée ne doit jamais être publiée dans Git. Ne pas confondre cette clé avec `devops_key`, créée précédemment sur Proxmox.

### 3. Préparation de la configuration Terraform

Installer git

```bash
sudo apt install git -y
```
Récupérer le dépot

```bash
sudo git clone https://github.com/edo-ops/infra-devops
```

Se placer dans le répertoire de l'environnement de développement :

```bash
cd ~/infra-devops/terraform/envs/dev
```

Créer le fichier de configuration à partir du modèle fourni :

```bash
sudo cp terraform.tfvars.example terraform.tfvars
sudo nano terraform.tfvars
```

Adapter les paramètres à l'environnement Proxmox :

- Adresse IP ou nom DNS de Proxmox.
- Identifiant du nœud Proxmox.
- Identifiant du template Debian 12.
- Identifiant et nom de la VM à créer.
- Adresse IP et configuration réseau.
- Ressources CPU, mémoire et stockage.
- Chemin de la clé publique SSH.

Le fichier `terraform.tfvars.example` contient les valeurs d'exemple à adapter.

### 4. Configuration des identifiants Proxmox

Terraform utilise un token API pour communiquer avec Proxmox.

Dans l'interface Web Proxmox, créer un token API pour l'utilisateur prévu à cet effet et lui attribuer les droits nécessaires au TP.

Définir ensuite les variables d'environnement sur la VM opérateur :

```bash
export TF_VAR_proxmox_api_token='TOKEN_PROXMOX'
export TF_VAR_admin_password='MOT_DE_PASSE_CLOUD_INIT'
```

Remplacer les valeurs par les identifiants définis dans Proxmox et le mot de passe Cloud-Init.

> Ces variables ne doivent jamais être enregistrées dans Git ni ajoutées directement au fichier `terraform.tfvars`.

### 5. Déploiement de la VM Docker

Toujours depuis `terraform/envs/dev`, initialiser Terraform :

```bash
sudo terraform init
```

Vérifier la configuration :

```bash
sudo terraform validate
```

Prévisualiser les modifications qui seront appliquées :

```bash
sudo terraform plan
```

Si la configuration est correcte, lancer le déploiement :

```bash
sudo terraform apply
```

Confirmer l'application lorsque Terraform le demande.

### 6. Vérification du déploiement

Une fois le déploiement terminé, afficher les informations de la VM :

```bash
sudo terraform output
```

Récupérer notamment son adresse IP :

```bash
sudo terraform output -raw vm_ip_address
```

Tester ensuite la connexion SSH depuis la VM opérateur :

```bash
ssh debian@IP-VM-DOCKER
```

La VM Docker est maintenant créée et accessible.

### 7. Créer une seconde VM

Création d'une VM Registry (contiendra les images docker, c'est un Docker Hub privé)

```bash
cd ~/infra-devops/terraform/envs
sudo mkdir registry
sudo cp dev/{main.tf,variables.tf,outputs.tf,provider.tf,versions.tf,.terraform.lock.hcl,terraform.tfvars.example} registry/
sudo cp registry/terraform.tfvars.example registry/terraform.tfvars
```

Créer le fichier de configuration à partir du modèle fourni :

```bash
cd registry
sudo cp terraform.tfvars.example terraform.tfvars
sudo nano terraform.tfvars
```

Depuis `terraform/envs/registry`, initialiser Terraform :

```bash
sudo terraform init
```

Vérifier la configuration :

```bash
sudo terraform validate
```

Prévisualiser les modifications qui seront appliquées :

```bash
sudo terraform plan
```

Si la configuration est correcte, lancer le déploiement :

```bash
sudo terraform apply
```

Une fois le déploiement terminé, afficher les informations de la VM :

```bash
sudo terraform output
```

---

## Structure du projet

```text
terraform/
│
├── envs/
│   └── dev/                         # Contient les fichiers de configuration de la VM Docker
│       ├── main.tf                  # Appelle le module proxmox-vm avec les paramètres de l'environnement
│       ├── provider.tf              # Configure la connexion à l'API de Proxmox
│       ├── variables.tf             # Déclare les variables de configuration et leurs validations
│       ├── versions.tf              # Définit les versions de Terraform et du provider nécessaires
│       ├── outputs.tf               # Affiche les informations de la VM créée : ID, nom, IP et utilisateur SSH
│       ├── terraform.tfvars.example # Exemple de configuration à copier et à adapter
│       ├── .terraform.lock.hcl      # Verrouille la version exacte du provider utilisé
│       └── README.md                # Explique les commandes et vérifications propres à l'environnement dev
│
├── modules/
│   └── proxmox-vm/                  # Module réutilisable pour créer une VM sur Proxmox
│       ├── main.tf                  # Décrit la création de la VM : clonage, CPU, RAM, réseau et Cloud-Init
│       ├── variables.tf             # Définit les paramètres nécessaires à la création de la VM
│       ├── outputs.tf               # Retourne les informations de la VM au dossier envs/dev
│       ├── versions.tf              # Définit la contrainte de version du provider utilisée par le module
│       └── README.md                # Documente les variables et les outputs du module
│
├── .gitignore                       # Exclut les fichiers locaux sensibles et les fichiers d'état Terraform
│
└── README.md                        # Présente l'installation et l'utilisation générale de Terraform
```

## Étape suivante

La VM Docker est prête à recevoir ses premières configurations.

Poursuivre avec l'installation et la configuration des services à l'aide d'Ansible :

**[Étape 3 — Provisionnement avec Ansible](../ansible/README.md)**
