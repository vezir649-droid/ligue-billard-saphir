#!/usr/bin/env bash
set -euo pipefail

# Installation complète et reproductible sur VM Ubuntu 22.04 / 24.04 LTS (VirtualBox)
# Usage :
#   chmod +x scripts/install_ubuntu.sh
#   ./scripts/install_ubuntu.sh

PROJECT_DIR="${PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
APP_USER="${APP_USER:-$(whoami)}"
APP_HOME="${APP_HOME:-$HOME}"
DB_NAME="${DB_NAME:-saphir}"
DB_USER="${DB_USER:-saphir_user}"
PORT="${PORT:-8501}"
BACKUP_DIR="${BACKUP_DIR:-/var/backups/saphir}"
TIMEZONE="${TIMEZONE:-America/Toronto}"
TAILSCALE_AUTHKEY="${TAILSCALE_AUTHKEY:-}"
TAILSCALE_MODE="${TAILSCALE_MODE:-funnel}"
TAILSCALE_HOSTNAME="${TAILSCALE_HOSTNAME:-}"
APP_PUBLIC_URL="${APP_PUBLIC_URL:-}"
RESTORE_FROM_GITHUB="${RESTORE_FROM_GITHUB:-0}"
export DEBIAN_FRONTEND=noninteractive

SUDO=""
if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    SUDO="sudo"
fi

# Par défaut avec Tailscale Serve/Funnel, lier Streamlit à 127.0.0.1 pour ne pas exposer le port 8501 en clair
if [[ -z "${BIND_ADDRESS:-}" ]]; then
    if [[ -n "$TAILSCALE_AUTHKEY" && ( "$TAILSCALE_MODE" == "funnel" || "$TAILSCALE_MODE" == "serve" ) ]]; then
        BIND_ADDRESS="127.0.0.1"
    else
        BIND_ADDRESS="0.0.0.0"
    fi
fi

echo "=== Installation LigueBillardSaphir sur Ubuntu (VM / VPS) ==="
echo "Dossier projet : $PROJECT_DIR"
echo "Utilisateur    : $APP_USER"
echo "Base PG        : $DB_NAME (utilisateur : $DB_USER)"
echo "Écoute         : ${BIND_ADDRESS}:${PORT}"
echo

# 1. Paquets système
$SUDO apt-get update
$SUDO apt-get install -y \
    git \
    curl \
    python3 \
    python3-pip \
    python3-venv \
    python3-dev \
    postgresql \
    postgresql-contrib \
    libpq-dev \
    cron \
    ufw

# 2. Fuseau horaire, NTP & cron
$SUDO timedatectl set-timezone "$TIMEZONE" || true
$SUDO timedatectl set-ntp true || true
$SUDO systemctl enable --now cron || true

# 3. Démarrer PostgreSQL et créer l'utilisateur / base
$SUDO systemctl enable --now postgresql

if [[ -z "${DB_PASSWORD:-}" ]]; then
    if [[ -t 0 ]]; then
        read -r -s -p "Mot de passe PostgreSQL pour '$DB_USER' (laisser vide pour générer) : " DB_PASSWORD
        echo
    fi
fi
if [[ -z "$DB_PASSWORD" ]]; then
    DB_PASSWORD="$(python3 -c 'import secrets; print(secrets.token_urlsafe(24))')"
    echo "Mot de passe généré automatiquement pour '$DB_USER' (sera enregistré dans .streamlit/secrets.toml)."
fi

DB_PASS_ESCAPED="${DB_PASSWORD//\'/\'\'}"
(cd /tmp && sudo -u postgres psql -v ON_ERROR_STOP=1 <<SQL
DO \$\$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = '${DB_USER}') THEN
        EXECUTE format('CREATE USER %I WITH PASSWORD %L', '${DB_USER}', '${DB_PASS_ESCAPED}');
    ELSE
        EXECUTE format('ALTER USER %I WITH PASSWORD %L', '${DB_USER}', '${DB_PASS_ESCAPED}');
    END IF;
END
\$\$;
SQL
)

if ! (cd /tmp && sudo -u postgres psql -tAc "SELECT 1 FROM pg_database WHERE datname='${DB_NAME}'") | grep -q 1; then
    (cd /tmp && sudo -u postgres psql -v ON_ERROR_STOP=1 -c "CREATE DATABASE \"${DB_NAME}\" OWNER \"${DB_USER}\";")
fi

# Appliquer le schéma en tant que DB_USER (évite tout problème de droits 0750 sur $HOME et valide la connexion TCP)
PGPASSWORD="$DB_PASSWORD" psql -h localhost -U "$DB_USER" -d "$DB_NAME" -v ON_ERROR_STOP=1 -f "$PROJECT_DIR/schema_postgres.sql"

# 4. Environnement virtuel Python & dépendances
if [[ ! -d "$PROJECT_DIR/.venv" ]]; then
    python3 -m venv "$PROJECT_DIR/.venv"
fi
"$PROJECT_DIR/.venv/bin/pip" install --upgrade pip
"$PROJECT_DIR/.venv/bin/pip" install -r "$PROJECT_DIR/requirements.txt"

# 5. Préparer .streamlit/secrets.toml si absent
SECRETS_FILE="$PROJECT_DIR/.streamlit/secrets.toml"
mkdir -p "$PROJECT_DIR/.streamlit"
if [[ ! -f "$SECRETS_FILE" ]]; then
    cp "$PROJECT_DIR/.streamlit/secrets.toml.example" "$SECRETS_FILE"
    chmod 600 "$SECRETS_FILE"
    if [[ -n "$APP_PUBLIC_URL" ]]; then
        PUBLIC_URL="${APP_PUBLIC_URL%/}"
    else
        VM_IP="$(hostname -I 2>/dev/null | awk '{print $1}' || true)"
        PUBLIC_URL="http://${VM_IP:-<IP-DE-LA-VM>}:${PORT}"
    fi
    python3 - "$SECRETS_FILE" "$DB_NAME" "$DB_USER" "$DB_PASSWORD" "$PUBLIC_URL" <<'PY'
import sys
path, dbname, user, password, public_url = sys.argv[1:6]
with open(path, "r", encoding="utf-8") as f:
    txt = f.read()
txt = txt.replace('dbname = "saphir"', f'dbname = "{dbname}"')
txt = txt.replace('user = "saphir_user"', f'user = "{user}"')
txt = txt.replace('password = "CHANGEZ_MOI_MOT_DE_PASSE"', f'password = "{password}"')
txt = txt.replace('public_url = "http://<IP-DE-LA-VM>:8501"', f'public_url = "{public_url}"')
with open(path, "w", encoding="utf-8") as f:
    f.write(txt)
PY
    echo "Fichier créé : $SECRETS_FILE (chmod 600). Pensez à compléter [github], [email], [admin] et [app]."
else
    echo "Fichier existant conservé : $SECRETS_FILE"
fi

# 6. Permissions sur les scripts
chmod +x "$PROJECT_DIR/start_saphir_ubuntu.sh" "$PROJECT_DIR/scripts/"*.sh

# 7. Import initial des données JSON/CSV dans PostgreSQL (ou restauration GitHub data-backup)
if [[ "$RESTORE_FROM_GITHUB" == "1" ]]; then
    echo "Restauration des données depuis GitHub (data-backup, repli main)..."
    TMP_RESTORE="$(mktemp -d)"
    trap 'rm -rf "$TMP_RESTORE"' EXIT
    REPO_URL_RST="$(git -C "$PROJECT_DIR" remote get-url origin)"
    if ! git clone --depth 1 --branch "data-backup" "$REPO_URL_RST" "$TMP_RESTORE/repo" 2>/dev/null; then
        echo "Branche data-backup introuvable, repli sur l'import local..."
        "$PROJECT_DIR/.venv/bin/python" "$PROJECT_DIR/migrate_to_postgres.py"
    else
        "$PROJECT_DIR/.venv/bin/python" "$PROJECT_DIR/migrate_to_postgres.py" --source-dir "$TMP_RESTORE/repo"
    fi
    rm -rf "$TMP_RESTORE"
    trap - EXIT
else
    echo "Import initial des données vers PostgreSQL..."
    "$PROJECT_DIR/.venv/bin/python" "$PROJECT_DIR/migrate_to_postgres.py"
fi

# 8. Dossier de sauvegardes
$SUDO mkdir -p "$BACKUP_DIR/pre-deploy" "$BACKUP_DIR/monthly"
$SUDO chown -R "$APP_USER:$APP_USER" "$BACKUP_DIR"

# 9. Installation du service systemd
SERVICE_FILE="/etc/systemd/system/saphir-app.service"
sed \
    -e "s|__USER__|$APP_USER|g" \
    -e "s|__HOME__|$APP_HOME|g" \
    -e "s|__PROJECT_DIR__|$PROJECT_DIR|g" \
    -e "s|__PORT__|$PORT|g" \
    -e "s|__BIND_ADDRESS__|$BIND_ADDRESS|g" \
    "$PROJECT_DIR/scripts/saphir-app.service.template" | $SUDO tee "$SERVICE_FILE" >/dev/null

$SUDO systemctl daemon-reload
$SUDO systemctl enable --now saphir-app.service

# 10. Pare-feu UFW
$SUDO ufw allow OpenSSH || $SUDO ufw allow 22/tcp
if [[ "$BIND_ADDRESS" == "0.0.0.0" ]]; then
    $SUDO ufw allow "${PORT}/tcp"
else
    echo "Mode sécurisé ($BIND_ADDRESS) : port ${PORT}/tcp NON exposé publiquement (trafic via Tailscale)."
fi
echo "Note : activez UFW après avoir vérifié votre accès SSH avec 'sudo ufw enable'."

# 11. Planification systemd persistante (03h30 + rattrapage au boot) & sauvegarde avant arrêt VM
SKIP_APP_RESTART=1 "$PROJECT_DIR/scripts/install_systemd_backups.sh"

# 12. Tailscale optionnel (accès distant chiffré / HTTPS sans ouvrir de port)
if [[ -n "$TAILSCALE_AUTHKEY" ]]; then
    echo "Configuration automatique de Tailscale (mode : $TAILSCALE_MODE)..."
    TS_ARGS=(--auth-key "$TAILSCALE_AUTHKEY" --mode "$TAILSCALE_MODE" --port "$PORT")
    if [[ -n "$TAILSCALE_HOSTNAME" ]]; then
        TS_ARGS+=(--hostname "$TAILSCALE_HOSTNAME")
    fi
    if [[ -n "$APP_PUBLIC_URL" ]]; then
        TS_ARGS+=(--public-url "$APP_PUBLIC_URL")
    fi
    "$PROJECT_DIR/scripts/install_tailscale.sh" "${TS_ARGS[@]}"
elif [[ -t 0 ]]; then
    read -r -p "Souhaitez-vous configurer Tailscale (accès distant / HTTPS sans ouvrir de port) maintenant ? [o/N] " REP_TS
    if [[ "$REP_TS" =~ ^[oOyY]$ ]]; then
        "$PROJECT_DIR/scripts/install_tailscale.sh" --port "$PORT"
    fi
fi

echo
echo "=== Installation terminée ! ==="
echo "Service : sudo systemctl status saphir-app.service"
echo "URL     : ${APP_PUBLIC_URL:-http://$(hostname -I | awk '{print $1}'):${PORT}}"
echo "Logs    : journalctl -u saphir-app.service -f"
echo "Action  : éditez $SECRETS_FILE pour configurer [github], [email], [admin] et [app].public_url."
