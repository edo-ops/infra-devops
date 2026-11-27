# Ansible — provisionnement

Cette étape provisionne les VMs créées par [`terraform/`](../terraform/README.md). Les dossiers `roles/`, `playbooks/` et `inventory/` sont prêts à recevoir le contenu.

## Inventaire généré

Le script [`operateur/setup_operateur.sh`](../operateur/setup_operateur.sh) demande les paramètres de chaque VM et écrit automatiquement :

- `ansible/inventory/hosts.ini` (dans le dépôt, sans secret) ;
- `/etc/ansible/hosts` (ou le chemin `ANSIBLE_INVENTORY` choisi), utilisé par `ansible.cfg`.

Format :

```ini
[proxmox_vms]
master ansible_host=10.15.3.10 ansible_user=debian ansible_ssh_private_key_file=/home/debian/.ssh/id_ed25519
worker-1 ansible_host=10.15.3.11 ansible_user=debian ansible_ssh_private_key_file=/home/debian/.ssh/id_ed25519
```

La clé privée reste dans `~/.ssh` de la VM opératrice : l'inventaire ne contient que son chemin, jamais la clé.

## Vérification

```bash
cd ~/infra-reproductible/ansible
ansible -i inventory/hosts.ini proxmox_vms -m ping
ansible-inventory -i inventory/hosts.ini --list
```

## Structure prévue

```text
ansible/
├── ansible.cfg           # généré par le script dans /etc/ansible/ansible.cfg
├── inventory/
│   ├── hosts.ini         # généré par le script (une entrée par VM)
│   └── .gitkeep
├── playbooks/            # playbooks à écrire
└── roles/                # rôles réutilisables à écrire
```

Les futurs playbooks devront être idempotents et validés avec `ansible-lint` avant application.
