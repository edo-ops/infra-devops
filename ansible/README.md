# Étape 4 — Configuration de la VM Docker avec Ansible

## Présentation

Cette étape consiste à utiliser **Ansible** pour configurer automatiquement la VM Docker créée précédemment avec Terraform.

Ansible va installer les outils nécessaires, préparer les utilisateurs et déployer Docker Engine ainsi que Docker Compose.

## Objectifs

À la fin de cette étape, vous serez capable de :

- Installer Ansible sur la VM opérateur.
- Configurer un inventaire de machines.
- Vérifier une connexion SSH avec Ansible.
- Utiliser des playbooks pour automatiser la configuration.
- Installer Docker et Docker Compose sur une VM distante.

## Architecture

| Élément | Rôle |
|:---|:---|
| VM opérateur | Exécution d'Ansible |
| Inventaire | Identification des machines à configurer |
| Playbooks | Définition des opérations à effectuer |
| Rôles Ansible | Organisation des tâches |
| VM Docker | Machine cible du provisionnement |

---

## Déroulement du provisionnement

### 1. Installation d'Ansible

Les commandes suivantes sont à exécuter depuis la VM opérateur Debian 12.

Installer Ansible et Ansible Lint :

```bash
sudo apt update
sudo apt install -y ansible ansible-lint
```

Vérifier l'installation :

```bash
ansible --version
ansible-lint --version
```

Tester le fonctionnement local :

```bash
ansible localhost -c local -m ansible.builtin.ping
```

### 2. Préparation de l'inventaire

Se placer dans le répertoire Ansible :

```bash
cd ~/infra-devops/ansible
```

Récupérer automatiquement l'adresse IP de la VM créée par Terraform :

```bash
cd ~/infra-devops/terraform/envs/dev

IP=$(terraform output -raw vm_ip_address | cut -d/ -f1)

cd ~/infra-devops/ansible
```

Mettre à jour l'inventaire :

```bash
sed -i "s|^docker-vm ansible_host=.*|docker-vm ansible_host=$IP|" inventory/dev/hosts.ini
```

Vérifier l'adresse renseignée :

```bash
cat inventory/dev/hosts.ini
```

L'inventaire permet à Ansible de connaître la machine distante sur laquelle exécuter les playbooks.

### 3. Configuration SSH

Les paramètres de connexion sont définis dans :

`inventory/dev/group_vars/all.yml`

Vérifier notamment :

- L'utilisateur SSH : `debian`.
- Le chemin de la clé privée SSH : `~/.ssh/id_ed25519`.
- Le chemin de la clé publique utilisée pour les comptes créés.

La clé privée doit être présente sur la VM opérateur et correspondre à la clé publique injectée lors de la création de la VM par Cloud-Init.

### 4. Configuration des paramètres

Les paramètres propres à l'environnement de développement sont définis dans :

`inventory/dev/group_vars/docker.yml`

Ils permettent notamment de personnaliser :

- Le fuseau horaire.
- Les paquets système à installer.
- Les utilisateurs à créer.
- Les paquets et composants Docker.

Les valeurs par défaut des rôles sont conservées dans leurs répertoires respectifs.

### 5. Vérification de la connexion

Depuis le répertoire `ansible/`, lancer le playbook de test :

```bash
ansible-playbook playbooks/ping.yml
```

Si la connexion fonctionne, Ansible doit retourner un résultat `SUCCESS` pour la VM Docker.

### 6. Provisionnement de la VM

Avant de lancer les modifications, vérifier la syntaxe du playbook :

```bash
ansible-playbook --syntax-check playbooks/site.yml
```

Effectuer une simulation :

```bash
ansible-playbook playbooks/site.yml --check
```

Lancer ensuite le provisionnement :

```bash
ansible-playbook playbooks/site.yml
```

Le playbook `site.yml` exécute les rôles suivants :

| Rôle | Actions |
|:---|:---|
| `common` | Mise à jour du système, installation des paquets de base et configuration du fuseau horaire |
| `docker` | Installation de Docker Engine, Docker CLI, Compose et activation du service |
| `users` | Création des utilisateurs et configuration des accès SSH |

### 7. Vérification de l'installation

Se connecter à la VM Docker :

```bash
ssh debian@IP-VM-DOCKER
```

Vérifier la version de Docker :

```bash
docker --version
docker compose version
```

Vérifier que le service fonctionne :

```bash
sudo systemctl status docker
```

La VM Docker est maintenant configurée et prête à accueillir les services du laboratoire.

---

## Structure du projet

```text
ansible/
│
├── ansible.cfg                      # Configure Ansible : inventaire par défaut, rôles et options du labo
├── .gitignore                       # Exclut les fichiers temporaires et les coffres locaux
│
├── inventory/
│   └── dev/                         # Inventaire de l'environnement de développement
│       ├── hosts.ini                # Déclare la VM Docker et son adresse IP
│       │
│       └── group_vars/              # Regroupe les variables associées aux groupes d'hôtes
│           ├── all.yml              # Définit l'utilisateur SSH, la clé et les paramètres sudo
│           └── docker.yml           # Définit les paramètres propres à la VM Docker
│
├── playbooks/
│   ├── ping.yml                     # Vérifie que la VM est joignable par Ansible
│   └── site.yml                     # Lance le provisionnement complet de la VM
│
├── roles/
│   │
│   ├── common/                      # Configure les éléments communs du système
│   │   ├── defaults/                # Contient les valeurs par défaut du rôle
│   │   ├── tasks/                   # Contient les tâches d'installation et de configuration
│   │   └── handlers/                # Contient les actions déclenchées par notification
│   │
│   ├── users/                       # Gère les comptes utilisateurs et leurs clés SSH
│   │   ├── defaults/                # Contient les valeurs par défaut du rôle
│   │   ├── tasks/                   # Contient les tâches de création et de configuration des comptes
│   │   └── handlers/                # Contient les actions déclenchées par notification
│   │
│   └── docker/                      # Installe et configure Docker sur la VM
│       ├── defaults/                # Contient les valeurs par défaut du rôle
│       ├── tasks/                   # Contient les tâches d'installation et de configuration de Docker
│       └── handlers/                # Contient les actions déclenchées par notification
│
└── README.md                        # Explique l'installation, la configuration et l'utilisation d'Ansible
```

## Étape suivante

La VM Docker est prête.

Poursuivre avec la création et le déploiement des conteneurs :

**[Étape 5 — Déploiement avec Docker Compose](../docker/README.md)**
