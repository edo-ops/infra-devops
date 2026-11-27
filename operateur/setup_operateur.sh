#!/usr/bin/env bash
# =============================================================================
# Installation des outils sur la VM opérateur (Debian 12 issue du template 9000)
#   - Terraform  : dépôt officiel HashiCorp
#   - Ansible    : paquet Debian (repli venv si indisponible)
#   - Gitea      : binaire officiel + service systemd + SQLite
#   - Dépôt infra-reproductible créé via l'API (si GITEA_TOKEN est fourni)
#   - Clone du dépôt infra-reproductible
#
# Usage : sudo ./setup_operateur.sh          (paramètres demandés au démarrage)
#         sudo INTERACTIVE=0 ./setup_operateur.sh   (aucune question, valeurs par défaut)
# Toute variable déjà définie dans l'environnement n'est pas demandée :
#   VM_IP, GITEA_PORT, GITEA_VERSION, GITEA_USER, TARGET_USER,
#   REPO_OWNER, REPO_NAME, REPO_URL, REPO_DIR, GITEA_TOKEN,
#   TERRAFORM_VERSION, ANSIBLE_MODE, ANSIBLE_VERSION, ANSIBLE_INVENTORY,
#   ANSIBLE_HOST_KEY_CHECKING, SSH_KEY_PATH, SSH_KEY_COMMENT,
#   PROXMOX_HOST, PROXMOX_API_PORT, PROXMOX_INSECURE, PROXMOX_NODE,
#   TEMPLATE_VM_ID, BRIDGE, VLAN_ID, DISK_DATASTORE, ADMIN_USER,
#   STARTED, ON_BOOT, PROXMOX_API_TOKEN, ADMIN_PASSWORD, VM_COUNT,
#   VM_ID_1..5, VM_NAME_1..5, VM_IP_1..5, VM_GATEWAY_1..5,
#   VM_DNS_1..5, VM_CORES_1..5, VM_MEMORY_1..5, VM_DISK_1..5
# GITEA_TOKEN reste secret : le passer sur la ligne de commande, jamais à versionner.
# Aucun secret n'est codé en dur : Gitea génère ses clés dans /etc/gitea/app.ini
# et la clé SSH est générée localement dans le_home_de_l'utilisateur/.ssh.
# =============================================================================

set -euo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
log()     { echo -e "${GREEN}[INFO]${NC}  $1"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $1"; }
error()   { echo -e "${RED}[ERROR]${NC} $1" >&2; exit 1; }
section() { echo -e "\n${BLUE}==============================${NC}"; echo -e "${BLUE} $1${NC}"; echo -e "${BLUE}==============================${NC}"; }

[[ $EUID -ne 0 ]] && error "Ce script doit être exécuté en tant que root (sudo)."

# --- Paramètres : demandés au début du script, surchargeables via l'environnement ---
# ask NOM ValeurParDéfaut Libellé : ne questionne que si la variable n'est pas déjà définie.
ask() {
    local name="$1" default="$2" label="$3" value=""
    [[ -n "${!name:-}" ]] && return 0        # fourni via l'environnement
    if [[ "${INTERACTIVE:-1}" == "1" && -t 0 ]]; then
        read -r -p "${label} [${default}] : " value || true
        printf -v "${name}" '%s' "${value:-${default}}"
    else
        printf -v "${name}" '%s' "${default}"
    fi
}

# ask_secret NOM Libellé : saisie masquée, valeur non affichée ni enregistrée dans le dépôt.
ask_secret() {
    local name="$1" label="$2" value=""
    [[ -n "${!name:-}" ]] && return 0
    if [[ "${INTERACTIVE:-1}" == "1" && -t 0 ]]; then
        read -r -s -p "${label} (saisie masquée) : " value || true
        echo ""
        printf -v "${name}" '%s' "${value}"
    else
        printf -v "${name}" '%s' ""
    fi
}

# v NOM : lit une variable dont le nom est construit dynamiquement (VM_ID_1, ...).
v() { local name="$1"; printf '%s' "${!name}"; }

section "Paramètres ( Entrée = valeur par défaut )"

# L'IP sert uniquement à construire l'URL de Gitea : le réseau de la VM est configuré
# en amont par cloud-init / qm set --ipconfig0.
DETECTED_IP=""
if [[ -z "${VM_IP:-}" ]]; then
    # Interface de la route par défaut : plus fiable que hostname -I (Docker, VPN, NAT).
    DETECTED_IP="$(ip -4 -o route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p' | head -n1 || true)"
    [[ -n "${DETECTED_IP}" ]] || DETECTED_IP="$(hostname -I 2>/dev/null | awk '{print $1}' || true)"
fi
ask VM_IP "${DETECTED_IP}" "IP de la VM (domaine Gitea)"
[[ -n "${VM_IP}" ]] || error "IP manquante : relancer avec VM_IP=<adresse> ./setup_operateur.sh"

ask GITEA_PORT "3008" "Port HTTP de Gitea"
ask GITEA_VERSION "1.22.1" "Version de Gitea"
ask GITEA_USER "debian" "Utilisateur système Gitea"
ask TARGET_USER "${SUDO_USER:-$(id -un)}" "Utilisateur propriétaire du dépôt et de la clé SSH"

TARGET_HOME="$(getent passwd "${TARGET_USER}" | cut -d: -f6 || true)"
if [[ -z "${TARGET_HOME}" ]]; then
    warn "Utilisateur '${TARGET_USER}' introuvable : utilisation de root."
    TARGET_USER="root"
    TARGET_HOME="/root"
fi

ask REPO_OWNER "debian" "Login du compte Gitea (vide = détecté via GITEA_TOKEN)"
ask REPO_NAME "infra-reproductible" "Nom du dépôt Gitea"
ask REPO_DIR "${TARGET_HOME}/infra-reproductible" "Dossier du dépôt local"

ask TERRAFORM_VERSION "" "Version de Terraform (vide = dernière version du dépôt HashiCorp)"
ask ANSIBLE_MODE "apt" "Installation d'Ansible (apt ou venv)"
ask ANSIBLE_VERSION "" "Version d'Ansible pour le mode venv (vide = dernière)"
ask ANSIBLE_INVENTORY "/etc/ansible/hosts" "Fichier d'inventaire Ansible"
ask ANSIBLE_HOST_KEY_CHECKING "False" "Vérification des clés hôtes SSH Ansible (True/False)"

DEFAULT_SSH_KEY="${TARGET_HOME}/.ssh/id_ed25519"
ask SSH_KEY_PATH "${DEFAULT_SSH_KEY}" "Chemin de la clé privée SSH pour Terraform"
ask SSH_KEY_COMMENT "operateur-terraform" "Commentaire de la clé SSH"

# --- Paramètres généraux Terraform / Proxmox ---
ask PROXMOX_HOST "0.0.0.0" "IP ou hôte Proxmox"
ask PROXMOX_API_PORT "8006" "Port HTTPS de l'API Proxmox"
ask PROXMOX_INSECURE "true" "Accepter le certificat auto-signé (true/false)"
ask PROXMOX_NODE "labo" "Nom du nœud Proxmox"
ask TEMPLATE_VM_ID "9000" "VMID du template Debian 12"
ask BRIDGE "vmbr0" "Bridge Proxmox"
ask VLAN_ID "0" "VLAN Proxmox (0 si aucun)"
ask DISK_DATASTORE "local-lvm" "Datastore des disques scsi0"
ask ADMIN_USER "debian" "Utilisateur cloud-init des VMs"
ask STARTED "false" "Démarrer les VMs juste après création (true/false)"
ask ON_BOOT "true" "Démarrer les VMs au boot de Proxmox (true/false)"
ask_secret PROXMOX_API_TOKEN "Token API Proxmox (root@pam!user=secret)"
ask_secret ADMIN_PASSWORD "Mot de passe cloud-init des VMs"
ask VM_COUNT "1" "Nombre de VMs à déployer (1 à 5)"
[[ "${VM_COUNT}" =~ ^[0-9]+$ ]] && (( VM_COUNT >= 1 && VM_COUNT <= 5 )) || \
    error "VM_COUNT doit être compris entre 1 et 5."

for ((i = 1; i <= VM_COUNT; i++)); do
    ask "VM_ID_${i}" "$((3010 + i))" "VM ${i}/${VM_COUNT} - VMID Proxmox"
    ask "VM_NAME_${i}" "vm-${i}" "VM ${i}/${VM_COUNT} - nom"
    ask "VM_IP_${i}" "10.15.3.$((9 + i))/24" "VM ${i}/${VM_COUNT} - IP avec masque"
    ask "VM_GATEWAY_${i}" "10.15.3.254" "VM ${i}/${VM_COUNT} - passerelle"
    ask "VM_DNS_${i}" "10.15.3.254" "VM ${i}/${VM_COUNT} - DNS (séparés par des espaces)"
    ask "VM_CORES_${i}" "2" "VM ${i}/${VM_COUNT} - vCPU"
    ask "VM_MEMORY_${i}" "4096" "VM ${i}/${VM_COUNT} - RAM en Mo"
    ask "VM_DISK_${i}" "40" "VM ${i}/${VM_COUNT} - taille du disque en Go"
done

[[ "${GITEA_PORT}" =~ ^[0-9]+$ ]] || error "GITEA_PORT doit être un nombre."
[[ "${ANSIBLE_MODE}" == "apt" || "${ANSIBLE_MODE}" == "venv" ]] || error "ANSIBLE_MODE doit être 'apt' ou 'venv'."
case "${ANSIBLE_HOST_KEY_CHECKING,,}" in
    true|false) ANSIBLE_HOST_KEY_CHECKING="${ANSIBLE_HOST_KEY_CHECKING,,}" ;;
    *) error "ANSIBLE_HOST_KEY_CHECKING doit être True ou False." ;;
esac
SSH_KEY_PATH="${SSH_KEY_PATH/#\~/${TARGET_HOME}}"
SSH_KEY_PUB="${SSH_KEY_PATH}.pub"

[[ "${PROXMOX_API_PORT}" =~ ^[0-9]+$ ]] || error "PROXMOX_API_PORT doit être un nombre."
[[ "${TEMPLATE_VM_ID}" =~ ^[0-9]+$ ]] || error "TEMPLATE_VM_ID doit être un nombre."
[[ "${VLAN_ID}" =~ ^[0-9]+$ ]] && (( VLAN_ID >= 0 && VLAN_ID <= 4094 )) || \
    error "VLAN_ID doit être compris entre 0 et 4094."
for b in PROXMOX_INSECURE STARTED ON_BOOT; do
    bval="${!b,,}"
    [[ "${bval}" == "true" || "${bval}" == "false" ]] || error "${b} doit être true ou false."
    printf -v "${b}" '%s' "${bval}"
done

declare -A SEEN_VM_IDS=()
for ((i = 1; i <= VM_COUNT; i++)); do
    id="$(v "VM_ID_${i}")"
    [[ "${id}" =~ ^[0-9]+$ ]] && (( id > 0 )) || error "VM_ID_${i} doit être un entier positif."
    [[ -z "${SEEN_VM_IDS[${id}]+x}" ]] || error "VMID ${id} utilisé plusieurs fois."
    SEEN_VM_IDS["${id}"]=1
    [[ "$(v "VM_IP_${i}")" == */* ]] || error "VM_IP_${i} doit inclure le masque (ex : 10.15.3.10/24)."
    for field in CORES MEMORY DISK; do
        val="$(v "VM_${field}_${i}")"
        [[ "${val}" =~ ^[0-9]+$ ]] && (( val > 0 )) || error "VM_${field}_${i} doit être un entier positif."
    done
    (( $(v "VM_MEMORY_${i}") >= 512 )) || error "VM_MEMORY_${i} doit être au moins 512 Mo."
done

GITEA_HOME="/home/${GITEA_USER}"
GITEA_DB="/opt/gitea/gitea.db"

# Architecture des binaires (amd64 / arm64)
case "$(dpkg --print-architecture)" in
    amd64|arm64) GITEA_ARCH="$(dpkg --print-architecture)" ;;
    *) error "Architecture non prise en charge : $(dpkg --print-architecture)" ;;
esac

# =============================================================================
section "1/8 - Paquets de base"
# =============================================================================
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq \
    curl wget gnupg2 ca-certificates apt-transport-https \
    lsb-release unzip git sqlite3 openssl openssh-client python3 python3-venv

# =============================================================================
section "2/8 - Terraform"
# =============================================================================
if [[ -n "${TERRAFORM_VERSION}" ]]; then
    if command -v terraform >/dev/null 2>&1 && terraform version | grep -q "v${TERRAFORM_VERSION}"; then
        log "Terraform ${TERRAFORM_VERSION} déjà installé"
    else
        log "Téléchargement de Terraform ${TERRAFORM_VERSION}..."
        wget -qO /tmp/terraform.zip \
            "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_${GITEA_ARCH}.zip"
        unzip -oq /tmp/terraform.zip -d /usr/local/bin
        rm -f /tmp/terraform.zip
        chmod 0755 /usr/local/bin/terraform
    fi
elif command -v terraform >/dev/null 2>&1; then
    log "Terraform déjà installé : $(terraform version | head -1)"
else
    log "Ajout du dépôt HashiCorp (dernière version)..."
    wget -qO- https://apt.releases.hashicorp.com/gpg | \
        gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
    echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
https://apt.releases.hashicorp.com $(lsb_release -cs) main" \
        > /etc/apt/sources.list.d/hashicorp.list
    apt-get update -qq
    apt-get install -y -qq terraform
fi
log "Vérification Terraform : $(terraform version | head -1)"

# =============================================================================
section "3/8 - Ansible"
# =============================================================================
if [[ "${ANSIBLE_MODE}" == "venv" ]]; then
    if [[ ! -x /opt/ansible-venv/bin/ansible ]]; then
        log "Création du venv Ansible..."
        python3 -m venv /opt/ansible-venv
    fi
    package="ansible"
    [[ -n "${ANSIBLE_VERSION}" ]] && package="ansible==${ANSIBLE_VERSION}"
    /opt/ansible-venv/bin/pip install -q --upgrade "${package}"
    ln -sf /opt/ansible-venv/bin/ansible /usr/local/bin/ansible
    ln -sf /opt/ansible-venv/bin/ansible-playbook /usr/local/bin/ansible-playbook
    log "Ansible installé dans /opt/ansible-venv"
elif command -v ansible >/dev/null 2>&1; then
    log "Ansible déjà installé : $(ansible --version | head -1)"
else
    log "Installation d'Ansible depuis les dépôts Debian..."
    apt-get install -y -qq ansible
fi
log "Vérification Ansible : $(ansible --version | head -1)"

mkdir -p /etc/ansible "$(dirname "${ANSIBLE_INVENTORY}")"
touch "${ANSIBLE_INVENTORY}"
if [[ ! -f /etc/ansible/ansible.cfg ]]; then
    cat > /etc/ansible/ansible.cfg <<EOF
[defaults]
inventory           = ${ANSIBLE_INVENTORY}
host_key_checking   = ${ANSIBLE_HOST_KEY_CHECKING}
retry_files_enabled = False
stdout_callback     = yaml

[ssh_connection]
pipelining = True
EOF
    log "Configuration Ansible écrite dans /etc/ansible/ansible.cfg"
else
    warn "Configuration Ansible existante conservée : /etc/ansible/ansible.cfg"
    warn "Pour appliquer les nouveaux paramètres : ANSIBLE_CONFIG=/etc/ansible/ansible.cfg"
fi

# =============================================================================
section "4/8 - Gitea ${GITEA_VERSION}"
# =============================================================================
if ! id "${GITEA_USER}" >/dev/null 2>&1; then
    log "Création de l'utilisateur '${GITEA_USER}'..."
    adduser --system --shell /bin/bash --gecos 'Gitea' \
            --group --disabled-password --home "${GITEA_HOME}" "${GITEA_USER}"
fi

mkdir -p /opt/gitea /var/lib/gitea/{custom,data,log} /etc/gitea
chown -R "${GITEA_USER}":"${GITEA_USER}" /var/lib/gitea /etc/gitea /opt/gitea
chmod 750 /etc/gitea

if [[ ! -x /usr/local/bin/gitea ]] || \
   ! /usr/local/bin/gitea --version 2>/dev/null | grep -q "${GITEA_VERSION}"; then
    log "Téléchargement de Gitea ${GITEA_VERSION}..."
    wget -qO "/tmp/gitea-${GITEA_VERSION}" \
        "https://dl.gitea.com/gitea/${GITEA_VERSION}/gitea-${GITEA_VERSION}-linux-${GITEA_ARCH}"
    install -m 0755 "/tmp/gitea-${GITEA_VERSION}" /usr/local/bin/gitea
    rm -f "/tmp/gitea-${GITEA_VERSION}"
else
    log "Gitea ${GITEA_VERSION} déjà présent"
fi
log "Vérification Gitea : $(gitea --version)"

if [[ ! -f /etc/gitea/app.ini ]]; then
    log "Écriture de la configuration Gitea..."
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
PATH     = ${GITEA_DB}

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
    chown "${GITEA_USER}":"${GITEA_USER}" /etc/gitea/app.ini
    chmod 640 /etc/gitea/app.ini
else
    log "Configuration Gitea existante conservée : /etc/gitea/app.ini"
fi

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
log "Service Gitea démarré et activé au boot."

# =============================================================================
section "5/8 - Provisionnement du dépôt ${REPO_NAME} dans Gitea"
# =============================================================================
API_BASE="http://127.0.0.1:${GITEA_PORT}/api/v1"
if [[ -n "${GITEA_TOKEN:-}" ]]; then
    for _ in {1..15}; do
        curl -fsS -o /dev/null "${API_BASE}/version" && break
        sleep 2
    done
    api_user="$(curl -fsS -H "Authorization: token ${GITEA_TOKEN}" "${API_BASE}/user" 2>/dev/null || true)"
    if [[ -n "${api_user}" ]]; then
        discovered="$(printf '%s' "${api_user}" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("username",""))' 2>/dev/null || true)"
        if [[ -z "${REPO_OWNER}" && -n "${discovered}" ]]; then
            REPO_OWNER="${discovered}"
            log "Login Gitea détecté : ${REPO_OWNER}"
        fi
    else
        warn "API Gitea injoignable ou jeton invalide (assistant d'installation terminé ?)."
    fi
    if [[ -n "${REPO_OWNER}" ]]; then
        if curl -fsS -o /dev/null -H "Authorization: token ${GITEA_TOKEN}" \
            "${API_BASE}/repos/${REPO_OWNER}/${REPO_NAME}"; then
            log "Dépôt ${REPO_OWNER}/${REPO_NAME} déjà présent"
        else
            payload="$(printf '{"name":"%s","description":"Deploiement Terraform reproductible sur Proxmox","private":false,"auto_init":false}' "${REPO_NAME}")"
            if curl -fsS -X POST -H "Authorization: token ${GITEA_TOKEN}" \
                -H 'Content-Type: application/json' -d "${payload}" \
                "${API_BASE}/user/repos" >/dev/null; then
                log "Dépôt ${REPO_OWNER}/${REPO_NAME} créé via l'API"
            else
                warn "Création via l'API impossible : créer le dépôt '${REPO_NAME}' dans l'interface web."
            fi
        fi
    fi
else
    warn "GITEA_TOKEN absent : créer le dépôt '${REPO_NAME}' dans l'interface web puis pousser le code (voir README)."
fi
[[ -n "${REPO_OWNER}" ]] || warn "Propriétaire inconnu : relancer avec REPO_OWNER=<login> ou fournir GITEA_TOKEN."

# =============================================================================
section "6/8 - Clone du dépôt ${REPO_NAME}"
# =============================================================================
if [[ -z "${REPO_URL:-}" ]]; then
    REPO_URL=""
    [[ -n "${REPO_OWNER}" ]] && REPO_URL="http://${VM_IP}:${GITEA_PORT}/${REPO_OWNER}/${REPO_NAME}.git"
fi
if [[ -z "${REPO_URL}" ]]; then
    warn "Clone ignoré : renseigner REPO_OWNER ou REPO_URL."
elif [[ -d "${REPO_DIR}/.git" ]]; then
    log "Dépôt déjà présent : ${REPO_DIR}"
elif [[ -e "${REPO_DIR}" ]]; then
    warn "${REPO_DIR} existe mais n'est pas un dépôt Git : clone ignoré."
else
    for _ in {1..10}; do
        curl -fsS -o /dev/null "http://127.0.0.1:${GITEA_PORT}/" && break
        sleep 2
    done
    if runuser -u "${TARGET_USER}" -- git clone "${REPO_URL}" "${REPO_DIR}"; then
        log "Dépôt cloné dans ${REPO_DIR} (propriétaire : ${TARGET_USER})"
    else
        warn "Clone impossible : créer le dépôt '${REPO_NAME}' dans Gitea puis relancer :"
        warn "  git clone ${REPO_URL} ${REPO_DIR}"
    fi
fi

# =============================================================================
section "7/8 - Clé SSH pour Terraform"
# =============================================================================
SSH_KEY_DIR="$(dirname "${SSH_KEY_PATH}")"
runuser -u "${TARGET_USER}" -- mkdir -p "${SSH_KEY_DIR}"
chmod 700 "${SSH_KEY_DIR}"
if [[ ! -f "${SSH_KEY_PATH}" ]]; then
    log "Génération de la paire de clés SSH ${SSH_KEY_PATH}..."
    runuser -u "${TARGET_USER}" -- ssh-keygen -t ed25519 -N '' \
        -C "${SSH_KEY_COMMENT}" -f "${SSH_KEY_PATH}" >/dev/null
else
    log "Clé SSH existante conservée : ${SSH_KEY_PATH}"
fi
chmod 600 "${SSH_KEY_PATH}"
# Autorise aussi la connexion SSH vers la VM opératrice avec cette clé.
if ! grep -qF "$(cat "${SSH_KEY_PUB}")" "${SSH_KEY_DIR}/authorized_keys" 2>/dev/null; then
    cat "${SSH_KEY_PUB}" >> "${SSH_KEY_DIR}/authorized_keys"
fi
chmod 600 "${SSH_KEY_DIR}/authorized_keys"
chown -R "${TARGET_USER}":"$(id -gn "${TARGET_USER}")" "${SSH_KEY_DIR}"
log "Clé publique : ${SSH_KEY_PUB}"

# =============================================================================
section "8/8 - Fichiers Terraform et inventaire Ansible"
# =============================================================================
TARGET_GROUP="$(id -gn "${TARGET_USER}")"

# Les secrets ne vont jamais dans le dépôt : fichier local lisible uniquement par l'utilisateur.
SECRETS_DIR="${TARGET_HOME}/.config/infra-reproductible"
SECRETS_FILE="${SECRETS_DIR}/terraform.env"
mkdir -p "${SECRETS_DIR}"
printf -v TOKEN_Q '%q' "${PROXMOX_API_TOKEN}"
printf -v PASS_Q '%q' "${ADMIN_PASSWORD}"
cat > "${SECRETS_FILE}" <<EOF
# Généré par setup_operateur.sh — NE PAS VERSIONNER
export TF_VAR_proxmox_api_token=${TOKEN_Q}
export TF_VAR_admin_password=${PASS_Q}
EOF
chown -R "${TARGET_USER}":"${TARGET_GROUP}" "${SECRETS_DIR}"
chmod 700 "${SECRETS_DIR}"
chmod 600 "${SECRETS_FILE}"
log "Secrets Terraform : ${SECRETS_FILE} (droits 600, hors du dépôt)"
[[ -n "${PROXMOX_API_TOKEN}" ]] || warn "Token API absent : renseigner TF_VAR_proxmox_api_token avant terraform plan."

# Échappement des chaînes injectées dans le HCL.
hcl() { local s="$1"; printf '%s' "${s//\"/\\\"}"; }
dns_to_hcl() {
    local raw="${1//,/ }" out="" d
    for d in ${raw}; do
        out+="\"$(hcl "${d}")\", "
    done
    printf '[%s]' "${out%, }"
}

TFVARS_FILE="${REPO_DIR}/terraform/envs/dev/terraform.tfvars"
HOSTS_FILE="${REPO_DIR}/ansible/inventory/hosts.ini"
[[ -d "$(dirname "${TFVARS_FILE}")" ]] || TFVARS_FILE="${TARGET_HOME}/terraform.tfvars"
[[ -d "$(dirname "${HOSTS_FILE}")" ]] || HOSTS_FILE="${TARGET_HOME}/ansible-hosts.ini"

if [[ -f "${TFVARS_FILE}" ]]; then
    cp "${TFVARS_FILE}" "${TFVARS_FILE}.bak.$(date +%Y%m%d%H%M%S)"
    warn "Fichier terraform.tfvars existant sauvegardé avant réécriture."
fi
{
    cat <<EOF
# Généré par setup_operateur.sh le $(date -u +%Y-%m-%dT%H:%M:%SZ)
# Aucun secret ici : sourcez ${SECRETS_FILE} pour TF_VAR_*
proxmox_endpoint = "https://$(hcl "${PROXMOX_HOST}"):${PROXMOX_API_PORT}/api2/json"
proxmox_insecure = ${PROXMOX_INSECURE}
proxmox_node_name = "$(hcl "${PROXMOX_NODE}")"
template_vm_id = ${TEMPLATE_VM_ID}
bridge = "$(hcl "${BRIDGE}")"
vlan_id = ${VLAN_ID}
disk_datastore_id = "$(hcl "${DISK_DATASTORE}")"
admin_username = "$(hcl "${ADMIN_USER}")"
admin_ssh_public_key_path = "$(hcl "${SSH_KEY_PUB}")"
started = ${STARTED}
on_boot = ${ON_BOOT}

vms = [
EOF
    for ((i = 1; i <= VM_COUNT; i++)); do
        cat <<EOF
  {
    name = "$(hcl "$(v "VM_NAME_${i}")")"
    vm_id = $(v "VM_ID_${i}")
    ip_address = "$(hcl "$(v "VM_IP_${i}")")"
    gateway = "$(hcl "$(v "VM_GATEWAY_${i}")")"
    dns_servers = $(dns_to_hcl "$(v "VM_DNS_${i}")")
    cores = $(v "VM_CORES_${i}")
    memory_mb = $(v "VM_MEMORY_${i}")
    disk_size_gb = $(v "VM_DISK_${i}")
  },
EOF
    done
    echo "]"
} > "${TFVARS_FILE}"
if command -v terraform >/dev/null 2>&1; then
    terraform fmt "${TFVARS_FILE}" >/dev/null 2>&1 || true
fi
chown "${TARGET_USER}":"${TARGET_GROUP}" "${TFVARS_FILE}"
chmod 640 "${TFVARS_FILE}"
log "terraform.tfvars généré : ${TFVARS_FILE} (${VM_COUNT} VM[s])"

{
    echo "# Généré par setup_operateur.sh le $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "# Test : ansible -i ${HOSTS_FILE} proxmox_vms -m ping"
    echo "[proxmox_vms]"
    for ((i = 1; i <= VM_COUNT; i++)); do
        ip="$(v "VM_IP_${i}")"
        echo "$(v "VM_NAME_${i}") ansible_host=${ip%/*} ansible_user=${ADMIN_USER} ansible_ssh_private_key_file=${SSH_KEY_PATH}"
    done
} > "${HOSTS_FILE}"
chown "${TARGET_USER}":"${TARGET_GROUP}" "${HOSTS_FILE}"
chmod 640 "${HOSTS_FILE}"
if [[ "${ANSIBLE_INVENTORY}" != "${HOSTS_FILE}" ]]; then
    mkdir -p "$(dirname "${ANSIBLE_INVENTORY}")"
    cp "${HOSTS_FILE}" "${ANSIBLE_INVENTORY}"
    chown "${TARGET_USER}":"${TARGET_GROUP}" "${ANSIBLE_INVENTORY}"
fi
log "Inventaire Ansible généré : ${HOSTS_FILE} (et ${ANSIBLE_INVENTORY})"

# =============================================================================
section "Résumé de l'installation"
# =============================================================================
echo ""
echo -e "  ${GREEN}✔ Terraform${NC}  : $(terraform version | head -1)"
echo -e "  ${GREEN}✔ Ansible${NC}    : $(ansible --version | head -1)"
echo -e "  ${GREEN}✔ Gitea${NC}      : $(gitea --version)"
echo ""
# Le résumé affiche l'URL réellement configurée dans Gitea, pas une valeur recalculée.
GITEA_ROOT_URL="$(sed -n 's/^ROOT_URL[[:space:]]*=[[:space:]]*//p' /etc/gitea/app.ini | head -n1 || true)"
GITEA_ROOT_URL="${GITEA_ROOT_URL:-http://${VM_IP}:${GITEA_PORT}/}"
if [[ "${GITEA_ROOT_URL}" != *"${VM_IP}"* ]]; then
    warn "L'URL configurée dans /etc/gitea/app.ini (${GITEA_ROOT_URL}) ne correspond pas à l'IP de cette VM (${VM_IP})."
    warn "Corriger DOMAIN et ROOT_URL dans app.ini puis : sudo systemctl restart gitea"
fi
echo -e "  ${BLUE}➜ Interface Gitea${NC} : ${GITEA_ROOT_URL}"
echo -e "  ${BLUE}➜ IP utilisée${NC}      : ${VM_IP} (forcer avec VM_IP=<adresse> si besoin)"
echo -e "  ${YELLOW}ℹ  Dépôt Gitea${NC}     : ${REPO_URL:-non défini (fournir REPO_OWNER ou GITEA_TOKEN)}"
echo -e "  ${YELLOW}ℹ  Première visite${NC} : compléter l'assistant, créer le compte et le dépôt '${REPO_NAME}'."
echo -e "  ${YELLOW}ℹ  Config Gitea${NC}    : /etc/gitea/app.ini (secrets générés localement, ne pas versionner)"
echo -e "  ${YELLOW}ℹ  Dépôt local${NC}     : ${REPO_DIR}"
echo -e "  ${GREEN}➜ Clé SSH Terraform${NC} : ${SSH_KEY_PUB}"
echo -e "  ${GREEN}➜ VMs à déployer${NC}   : ${VM_COUNT} (IDs : $(for ((i = 1; i <= VM_COUNT; i++)); do printf '%s ' "$(v "VM_ID_${i}")"; done))"
echo -e "  ${YELLOW}ℹ  tfvars${NC}           : ${TFVARS_FILE}"
echo -e "  ${YELLOW}ℹ  Inventaire Ansible${NC} : ${HOSTS_FILE}"
echo -e "  ${YELLOW}ℹ  Secrets${NC}          : source ${SECRETS_FILE} avant terraform"
echo -e "  ${GREEN}➜ Déploiement${NC}      : cd ${TFVARS_FILE%/*} && source ${SECRETS_FILE} && terraform init && terraform plan -input=false"
echo ""
log "Installation terminée."
