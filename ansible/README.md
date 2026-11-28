# Ansible — provisionnement de la VM `docker`

Cette étape prend le relais de Terraform : la VM `docker` existe déjà sur Proxmox, Ansible la configure avec les outils de base, un utilisateur supplémentaire et Docker Engine + Compose. Elle prépare l'hôte pour l'étape 5 (`docker/`).

> **Cadre TP** : la configuration est volontairement simple et lisible. Aucun durcissement système n'est appliqué ici ; il sera traité dans un autre dépôt.

## Structure

```text
ansible/
├── ansible.cfg                     # inventaire par défaut, rôles, options labo
├── .gitignore                      # fichiers .retry et coffres locaux
├── inventory/
│   └── dev/                        # environnement de référence
│       ├── hosts.ini               # hôte docker et son IP
│       └── group_vars/
│           ├── all.yml             # utilisateur SSH, clé, sudo
│           └── docker.yml          # paquets, fuseau, utilisateurs, Docker
├── playbooks/
│   ├── ping.yml                    # test de connexion
│   └── site.yml                    # provisionnement complet
├── roles/
│   ├── common/                     # paquets de base + timezone
│   ├── users/                      # comptes TP et clé SSH publique
│   └── docker/                     # dépôt officiel, Docker Engine, Compose, service
└── README.md                       # ce fichier
```

Chaque rôle est structuré avec `defaults/`, `tasks/` et, quand nécessaire, `handlers/`. Les valeurs par défaut sont génériques ; l'environnement `dev` les surcharge via `group_vars`.

## Installation d'Ansible

À exécuter sur la **VM opératrice Debian 12**, avant de lancer les playbooks. Sur Bookworm, les paquets Debian suffisent pour ce TP :

```bash
sudo apt update
sudo apt install -y ansible ansible-lint

ansible --version        # ansible [core 2.14.x] (paquet ansible 7.x)
ansible-lint --version   # validation avant commit
```

Vérification rapide de l'installation :

```bash
ansible localhost -c local -m ansible.builtin.ping
```

Les rôles n'utilisent que des modules `ansible.builtin.*` : **aucune collection Galaxy n'est nécessaire**. Si tu préfères une version plus récente, installe `ansible-core` et `ansible-lint` avec `pipx` (`pipx install ansible-core`, `pipx install ansible-lint`, puis `pipx ensurepath`) **à la place** des paquets apt, pas en plus.

## Prérequis

1. La VM `docker` créée à l'étape 3 (`terraform apply` dans `terraform/envs/dev`) et **démarrée** : avec `started = false`, prévoir `qm start <vmid>` ou repasser `started = true` puis `terraform apply`.
2. La clé privée SSH locale (`~/.ssh/id_ed25519` par défaut) correspondant à la clé publique injectée par cloud-init.
3. Ansible installé sur la VM opératrice (voir section **Installation d'Ansible** ci-dessus).
4. Accès SSH à la VM en tant qu'utilisateur `debian`, avec `sudo`.

## Configuration

Récupérer l'IP de la VM depuis l'environnement Terraform et la reporter automatiquement dans `inventory/dev/hosts.ini` :

```bash
cd ~/infra-devops/terraform/envs/dev
IP=$(terraform output -raw vm_ip_address | cut -d/ -f1)   # x.x.x.151/24 -> x.x.x.151
cd ~/infra-devops/ansible
sed -i "s|^docker-vm ansible_host=.*|docker-vm ansible_host=$IP|" inventory/dev/hosts.ini
grep '^docker-vm' inventory/dev/hosts.ini                  # vérification
```

`terraform output` renvoie l'adresse en CIDR (`x.x.x.151/24`) : `cut -d/ -f1` garde seulement l'IP attendue par `ansible_host`. Le `sed` ne remplace que cette ligne, le reste de l'inventaire reste inchangé. Tu peux aussi éditer le fichier à la main avec `nano inventory/dev/hosts.ini`.


Les autres paramètres se règlent dans `inventory/dev/group_vars/` :

| Variable | Fichier | Rôle |
|----------|---------|------|
| `ansible_user` | `all.yml` | Utilisateur SSH (`debian`, créé par cloud-init) |
| `ansible_ssh_private_key_file` | `all.yml` | Clé privée locale, jamais versionnée |
| `users_ssh_public_key_path` | `all.yml` | Clé publique copiée dans les comptes créés |
| `common_timezone` | `docker.yml` | Fuseau horaire (`Europe/Paris`) |
| `common_base_packages` | `docker.yml` | Paquets installés par le rôle `common` |
| `users_managed_users` | `docker.yml` | Utilisateurs créés par le rôle `users` |
| `docker_channel`, `docker_arch` | `docker.yml` | Canal et architecture du dépôt Docker |
| `docker_packages` | `docker.yml` | Paquets Docker Engine/CLI/Compose/Buildx |

## Utilisation

Toutes les commandes se lancent depuis le dossier `ansible/` :

```bash
cd infra-devops/ansible

# 1. Contrôle de la connexion SSH
ansible-playbook playbooks/ping.yml

# 2. Validation sans modification (idempotence)
ansible-playbook playbooks/site.yml --check

# 3. Provisionnement réel
ansible-playbook playbooks/site.yml

# 4. Contrôles qualité avant commit
ansible-playbook --syntax-check playbooks/site.yml
ansible-lint
```

Le playbook `site.yml` joue les rôles dans cet ordre : `common`, `docker`, `users` (le groupe `docker` existe avant d'y ajouter des comptes). Il est **idempotent** : un second `ansible-playbook playbooks/site.yml` ne doit signaler aucun changement (`changed=0`), hormis le premier passage qui installe les paquets.

## Ce que fait chaque rôle

| Rôle | Actions |
|------|---------|
| `common` | `apt update` (cache 1 h), installation de `common_base_packages`, réglage de `/etc/localtime` et `/etc/timezone` via un handler `tzdata` |
| `users` | Création des comptes de `users_managed_users`, création de `.ssh`, ajout de la clé publique dans `authorized_keys` sans écraser les clés existantes |
| `docker` | Clé GPG et dépôt APT officiels Docker pour `bookworm`, installation de Docker Engine/CLI/containerd/Buildx/Compose, activation du service, ajout de l'utilisateur SSH au groupe `docker`, vérification `docker --version` |

## Ajouter un environnement (staging, prod)

Copier le dossier et ajuster l'inventaire, sans toucher aux rôles :

```bash
cp -r inventory/dev inventory/staging
# éditer inventory/staging/hosts.ini et group_vars/docker.yml
ansible-playbook -i inventory/staging/hosts.ini playbooks/site.yml
```

## Secrets

Aucun mot de passe n'est stocké dans ce dépôt : l'authentification SSH utilise une clé privée locale. Si un coffre devient nécessaire plus tard, utiliser `ansible-vault` avec un fichier `vault.yml` dans `group_vars/` (déjà ignoré par `.gitignore`) et un mot de passe fourni via `.vault_pass` local ou en variable d'environnement.

**Étape suivante :** [Docker — Création et déploiement du conteneur](../docker/README.md)
