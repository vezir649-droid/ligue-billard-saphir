#!/usr/bin/env bash
set -euo pipefail

# Bootstrap 1-commande pour déployer LigueBillardSaphir sur n'importe quelle VM Ubuntu vierge
# (fonctionne même sans git installé au préalable).
#
# Usage simple :
#   curl -fsSL https://raw.githubusercontent.com/vezir649-droid/ligue-billard-saphir/migration-ubuntu-pg/scripts/bootstrap_ubuntu.sh | bash
#
# Usage 100 % automatisé (exemple) :
#   curl -fsSL https://raw.githubusercontent.com/vezir649-droid/ligue-billard-saphir/migration-ubuntu-pg/scripts/bootstrap_ubuntu.sh | \
#     BRANCH=migration-ubuntu-pg \
#     RESTORE_FROM_GITHUB=1 \
#     TAILSCALE_AUTHKEY="tskey-auth-..." \
#     TAILSCALE_MODE="funnel" \
#     APP_PUBLIC_URL="https://billard-saphir.tailnet.ts.net" \
#     bash

REPO_URL="${REPO_URL:-https://github.com/vezir649-droid/ligue-billard-saphir.git}"
BRANCH="${BRANCH:-migration-ubuntu-pg}"
PROJECT_DIR="${PROJECT_DIR:-$HOME/LigueBillardSaphir}"
export DEBIAN_FRONTEND=noninteractive

SUDO=""
if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    SUDO="sudo"
fi

echo "=== Bootstrap LigueBillardSaphir (branche : $BRANCH) ==="

# 1. Installer git si absent
if ! command -v git >/dev/null 2>&1; then
    echo "Installation de git..."
    $SUDO apt-get update
    $SUDO apt-get install -y git
fi

# 2. Cloner ou mettre à jour le dépôt
if [[ -d "$PROJECT_DIR/.git" ]]; then
    echo "Dépôt existant détecté dans $PROJECT_DIR : mise à jour..."
    git -C "$PROJECT_DIR" fetch origin "$BRANCH"
    git -C "$PROJECT_DIR" checkout "$BRANCH"
    git -C "$PROJECT_DIR" pull --ff-only origin "$BRANCH"
else
    echo "Clonage de $REPO_URL ($BRANCH) -> $PROJECT_DIR..."
    git clone -b "$BRANCH" "$REPO_URL" "$PROJECT_DIR"
fi

chmod +x "$PROJECT_DIR/start_saphir_ubuntu.sh" "$PROJECT_DIR/scripts/"*.sh

# 3. Lancer l'installation complète (PostgreSQL + Python + Streamlit + systemd + cron + Tailscale optionnel)
cd "$PROJECT_DIR"
export PROJECT_DIR
export DB_PASSWORD="${DB_PASSWORD:-}"
export TAILSCALE_AUTHKEY="${TAILSCALE_AUTHKEY:-}"
export TAILSCALE_MODE="${TAILSCALE_MODE:-funnel}"
export TAILSCALE_HOSTNAME="${TAILSCALE_HOSTNAME:-}"
export APP_PUBLIC_URL="${APP_PUBLIC_URL:-}"
export RESTORE_FROM_GITHUB="${RESTORE_FROM_GITHUB:-0}"
export BIND_ADDRESS="${BIND_ADDRESS:-}"

exec "$PROJECT_DIR/scripts/install_ubuntu.sh"
