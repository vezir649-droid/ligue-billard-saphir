#!/usr/bin/env bash
set -euo pipefail

# Installe et configure Cloudflare Tunnel (cloudflared) sur la VM Ubuntu
# pour exposer Streamlit (http://127.0.0.1:8501) en HTTPS sans ouvrir de port sur le routeur.
#
# Exemples d'utilisation :
#   ./scripts/install_cloudflare_tunnel.sh --token "eyJh..." --public-url "https://billard.votredomaine.com"
#   ./scripts/install_cloudflare_tunnel.sh          # mode interactif (tunnel permanent)
#   ./scripts/install_cloudflare_tunnel.sh --quick  # test rapide temporaire (*.trycloudflare.com)

PROJECT_DIR="${PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
PORT="${PORT:-8501}"
SECRETS_FILE="$PROJECT_DIR/.streamlit/secrets.toml"
TOKEN="${CLOUDFLARE_TUNNEL_TOKEN:-}"
PUBLIC_URL=""
QUICK_MODE=0
export DEBIAN_FRONTEND=noninteractive

SUDO=""
if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    SUDO="sudo"
fi

while [[ $# -gt 0 ]]; do
    case "$1" in
        --token)
            TOKEN="${2:-}"
            shift 2
            ;;
        --public-url)
            PUBLIC_URL="${2:-}"
            shift 2
            ;;
        --port)
            PORT="${2:-8501}"
            shift 2
            ;;
        --quick)
            QUICK_MODE=1
            shift
            ;;
        -h|--help)
            sed -n '3,12p' "$0"
            exit 0
            ;;
        *)
            echo "Argument inconnu : $1" >&2
            echo "Utilisez --help pour voir les options." >&2
            exit 1
            ;;
    esac
done

echo "=== Installation de Cloudflare Tunnel (cloudflared) ==="

# 1. Installer cloudflared via le dépôt officiel APT Cloudflare si absent
if ! command -v cloudflared >/dev/null 2>&1; then
    $SUDO apt-get update
    $SUDO apt-get install -y curl ca-certificates lsb-release
    $SUDO mkdir -p --mode=0755 /usr/share/keyrings
    curl -fsSL https://pkg.cloudflare.com/cloudflare-main.gpg | $SUDO tee /usr/share/keyrings/cloudflare-main.gpg >/dev/null

    UBUNTU_CODENAME="$(lsb_release -cs 2>/dev/null || echo "")"
    if [[ -z "$UBUNTU_CODENAME" ]]; then
        UBUNTU_CODENAME="noble"
    fi

    echo "deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared any main" \
        | $SUDO tee /etc/apt/sources.list.d/cloudflared.list >/dev/null

    $SUDO apt-get update
    $SUDO apt-get install -y cloudflared
fi

echo "Version installée : $(cloudflared --version)"

# 2. Mode test rapide sans domaine (*.trycloudflare.com)
if [[ "$QUICK_MODE" -eq 1 ]]; then
    echo
    echo "Démarrage d'un Quick Tunnel temporaire vers http://127.0.0.1:${PORT} ..."
    echo "Copiez l'URL https://*.trycloudflare.com affichée ci-dessous (Ctrl+C pour arrêter)."
    echo
    exec cloudflared tunnel --url "http://127.0.0.1:${PORT}"
fi

# 3. Mode permanent (service systemd avec jeton Cloudflare Zero Trust)
if [[ -z "$TOKEN" ]]; then
    echo
    echo "Créez d'abord un tunnel sur https://one.dash.cloudflare.com/ :"
    echo "  Networks -> Tunnels -> Create a tunnel -> Cloudflared"
    echo "  Ajoutez ensuite une route 'Public Hostname' pointant vers : http://127.0.0.1:${PORT}"
    echo
    read -r -s -p "Collez le jeton du tunnel Cloudflare (CLOUDFLARE_TUNNEL_TOKEN) : " TOKEN
    echo
fi

if [[ -z "$TOKEN" ]]; then
    echo "Erreur : aucun jeton Cloudflare fourni." >&2
    exit 1
fi

if [[ -z "$PUBLIC_URL" ]]; then
    read -r -p "URL publique HTTPS du tunnel (ex. https://billard.votredomaine.com, laisser vide pour ne pas modifier secrets.toml) : " PUBLIC_URL
fi

# Désinstaller un éventuel ancien service cloudflared avant réinstallation
if systemctl list-unit-files | grep -q "^cloudflared\.service"; then
    echo "Ancien service cloudflared détecté : réinstallation propre..."
    $SUDO systemctl stop cloudflared || true
    $SUDO cloudflared service uninstall || true
fi

$SUDO cloudflared service install "$TOKEN"
$SUDO systemctl enable --now cloudflared

# 4. Mettre à jour [app].public_url dans .streamlit/secrets.toml si une URL publique est fournie
if [[ -n "$PUBLIC_URL" && -f "$SECRETS_FILE" ]]; then
    PUBLIC_URL_CLEAN="${PUBLIC_URL%/}"
    python3 - "$SECRETS_FILE" "$PUBLIC_URL_CLEAN" <<'PY'
import re, sys
path, new_url = sys.argv[1:3]
with open(path, "r", encoding="utf-8") as f:
    txt = f.read()
if re.search(r'(?m)^public_url\s*=', txt):
    txt = re.sub(r'(?m)^public_url\s*=.*$', f'public_url = "{new_url}"', txt)
elif re.search(r'(?m)^\[app\]\s*$', txt):
    txt = re.sub(r'(?m)^(\[app\]\s*)$', rf'\1\npublic_url = "{new_url}"', txt, count=1)
else:
    txt = txt.rstrip() + f'\n\n[app]\npublic_url = "{new_url}"\n'
with open(path, "w", encoding="utf-8") as f:
    f.write(txt)
PY
    echo "URL publique mise à jour dans $SECRETS_FILE : $PUBLIC_URL_CLEAN"
    if systemctl list-unit-files | grep -q "^saphir-app\.service"; then
        echo "Redémarrage de saphir-app.service pour prendre en compte la nouvelle URL..."
        $SUDO systemctl restart saphir-app.service
    fi
fi

echo
echo "=== Cloudflare Tunnel installé et démarré ! ==="
echo "Statut : sudo systemctl status cloudflared --no-pager"
echo "Logs   : journalctl -u cloudflared -n 30 --no-pager"
if [[ -n "$PUBLIC_URL" ]]; then
    echo "Accès  : ${PUBLIC_URL%/}"
fi
