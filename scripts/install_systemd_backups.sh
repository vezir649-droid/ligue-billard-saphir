#!/usr/bin/env bash
set -euo pipefail

# Installe / met à jour les unités systemd de sauvegarde automatique pour VM Ubuntu :
#   1. saphir-app.service (avec TimeoutStopSec=15 pour laisser app.py flusher PostgreSQL)
#   2. saphir-shutdown-backup.service (dump local + export GitHub borné avant l'arrêt de la VM)
#   3. saphir-backup.timer + saphir-backup.service (sauvegarde quotidienne 03h30 avec Persistent=true)
#
# Usage :
#   ./scripts/install_systemd_backups.sh

PROJECT_DIR="${PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
APP_SERVICE_FILE="/etc/systemd/system/saphir-app.service"
BACKUP_DIR="${BACKUP_DIR:-/var/backups/saphir}"

SUDO=""
if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    SUDO="sudo"
fi

# Réutiliser User / HOME / PORT / BIND_ADDRESS existants si saphir-app.service est déjà installé
if [[ -f "$APP_SERVICE_FILE" ]]; then
    EXISTING_USER="$(sed -n 's/^User=//p' "$APP_SERVICE_FILE" | head -n1 || true)"
    EXISTING_HOME="$(sed -n 's/^Environment="HOME=\(.*\)"$/\1/p' "$APP_SERVICE_FILE" | head -n1 || true)"
    EXISTING_PORT="$(sed -n 's/^Environment="PORT=\(.*\)"$/\1/p' "$APP_SERVICE_FILE" | head -n1 || true)"
    EXISTING_BIND="$(sed -n 's/^Environment="BIND_ADDRESS=\(.*\)"$/\1/p' "$APP_SERVICE_FILE" | head -n1 || true)"
else
    EXISTING_USER=""
    EXISTING_HOME=""
    EXISTING_PORT=""
    EXISTING_BIND=""
fi

APP_USER="${APP_USER:-${EXISTING_USER:-$(whoami)}}"
APP_HOME="${APP_HOME:-${EXISTING_HOME:-$HOME}}"
PORT="${PORT:-${EXISTING_PORT:-8501}}"
BIND_ADDRESS="${BIND_ADDRESS:-${EXISTING_BIND:-0.0.0.0}}"

echo "=== Configuration des sauvegardes systemd (démarrage & arrêt propre VM) ==="
echo "Dossier projet : $PROJECT_DIR"
echo "Utilisateur    : $APP_USER"
echo "Dossier backup : $BACKUP_DIR"

chmod +x "$PROJECT_DIR/start_saphir_ubuntu.sh" "$PROJECT_DIR/scripts/"*.sh

$SUDO mkdir -p "$BACKUP_DIR/pre-deploy" "$BACKUP_DIR/monthly"
$SUDO chown -R "$APP_USER:$APP_USER" "$BACKUP_DIR"

_render_template() {
    local src="$1"
    local dst="$2"
    sed \
        -e "s|__USER__|$APP_USER|g" \
        -e "s|__HOME__|$APP_HOME|g" \
        -e "s|__PROJECT_DIR__|$PROJECT_DIR|g" \
        -e "s|__PORT__|$PORT|g" \
        -e "s|__BIND_ADDRESS__|$BIND_ADDRESS|g" \
        -e "s|__BACKUP_DIR__|$BACKUP_DIR|g" \
        "$src" | $SUDO tee "$dst" >/dev/null
}

_render_template "$PROJECT_DIR/scripts/saphir-app.service.template" "$APP_SERVICE_FILE"
_render_template "$PROJECT_DIR/scripts/saphir-backup.service.template" "/etc/systemd/system/saphir-backup.service"
_render_template "$PROJECT_DIR/scripts/saphir-backup.timer.template" "/etc/systemd/system/saphir-backup.timer"
_render_template "$PROJECT_DIR/scripts/saphir-shutdown-backup.service.template" "/etc/systemd/system/saphir-shutdown-backup.service"

$SUDO systemctl daemon-reload
$SUDO systemctl enable saphir-app.service
$SUDO systemctl enable --now saphir-shutdown-backup.service
$SUDO systemctl enable --now saphir-backup.timer

if [[ "${SKIP_APP_RESTART:-0}" != "1" ]] && systemctl is-active --quiet saphir-app.service; then
    echo "Redémarrage de saphir-app.service pour appliquer TimeoutStopSec=15..."
    $SUDO systemctl restart saphir-app.service
fi

# Retirer l'ancienne ligne cron si présente (remplacée par saphir-backup.timer Persistent=true)
EXISTING_CRON="$(crontab -l 2>/dev/null || true)"
if echo "$EXISTING_CRON" | grep -q "backup_saphir.sh"; then
    CLEAN_CRON="$(echo "$EXISTING_CRON" | grep -v "backup_saphir.sh" | sed '/^[[:space:]]*$/d' || true)"
    if [[ -n "$CLEAN_CRON" ]]; then
        echo "$CLEAN_CRON" | crontab -
    else
        crontab -r 2>/dev/null || true
    fi
    echo "Ancienne tâche cron backup_saphir.sh remplacée par saphir-backup.timer (Persistent=true)."
fi

echo
echo "=== Sauvegardes automatiques activées ! ==="
echo "Timer quotidien : sudo systemctl status saphir-backup.timer --no-pager"
echo "Hook arrêt VM   : sudo systemctl status saphir-shutdown-backup.service --no-pager"
echo "Prochain run    : systemctl list-timers saphir-backup.timer --no-pager"
