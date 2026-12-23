#!/usr/bin/env bash
set -euo pipefail

# Installe et configure Tailscale sur la VM Ubuntu pour exposer Streamlit
# (http://127.0.0.1:8501) sans ouvrir de port sur le routeur :
#   - Mode "funnel" (défaut) : URL HTTPS publique (https://<machine>.<tailnet>.ts.net) via Tailscale Funnel
#   - Mode "serve"           : URL HTTPS privée réservée aux appareils de votre tailnet
#   - Mode "vpn"             : Accès direct via le réseau maillé Tailscale (IP 100.x.y.z / MagicDNS)
#
# Exemples d'utilisation :
#   ./scripts/install_tailscale.sh --auth-key "tskey-auth-..." --mode funnel
#   ./scripts/install_tailscale.sh --mode serve
#   ./scripts/install_tailscale.sh --auth-key "tskey-auth-..." --hostname billard-saphir --public-url "https://billard-saphir.tailnet.ts.net"

PROJECT_DIR="${PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
PORT="${PORT:-8501}"
SECRETS_FILE="$PROJECT_DIR/.streamlit/secrets.toml"
AUTH_KEY="${TAILSCALE_AUTHKEY:-}"
HOSTNAME_TS="${TAILSCALE_HOSTNAME:-}"
MODE="${TAILSCALE_MODE:-funnel}"
PUBLIC_URL="${APP_PUBLIC_URL:-}"
export DEBIAN_FRONTEND=noninteractive

SUDO=""
if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    SUDO="sudo"
fi

while [[ $# -gt 0 ]]; do
    case "$1" in
        --auth-key|--authkey)
            AUTH_KEY="${2:-}"
            shift 2
            ;;
        --hostname)
            HOSTNAME_TS="${2:-}"
            shift 2
            ;;
        --mode)
            MODE="${2:-funnel}"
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
        -h|--help)
            sed -n '3,15p' "$0"
            exit 0
            ;;
        *)
            echo "Argument inconnu : $1" >&2
            echo "Utilisez --help pour voir les options." >&2
            exit 1
            ;;
    esac
done

case "$MODE" in
    funnel|serve|vpn) ;;
    *)
        echo "Erreur : --mode doit valoir 'funnel', 'serve' ou 'vpn' (reçu : '$MODE')." >&2
        exit 1
        ;;
esac

echo "=== Installation et configuration de Tailscale (mode : $MODE) ==="

# 1. Installer Tailscale via le script officiel si absent
if ! command -v tailscale >/dev/null 2>&1; then
    $SUDO apt-get update
    $SUDO apt-get install -y curl ca-certificates
    curl -fsSL https://tailscale.com/install.sh | $SUDO sh
fi

$SUDO systemctl enable --now tailscaled
echo "Version installée : $(tailscale version | head -n 1)"

# 2. Connexion au tailnet
UP_ARGS=()
if [[ -n "$AUTH_KEY" ]]; then
    UP_ARGS+=(--auth-key="$AUTH_KEY")
fi
if [[ -n "$HOSTNAME_TS" ]]; then
    UP_ARGS+=(--hostname="$HOSTNAME_TS")
fi

if [[ ${#UP_ARGS[@]} -gt 0 ]]; then
    $SUDO tailscale up "${UP_ARGS[@]}"
else
    # Si déjà connecté sans nouveaux flags, ne pas bloquer inutilement ; sinon lancer la connexion interactive
    if ! tailscale status >/dev/null 2>&1; then
        $SUDO tailscale up
    fi
fi

# 3. Configurer l'exposition HTTP/HTTPS selon le mode choisi
if [[ "$MODE" == "funnel" ]]; then
    echo "Activation de Tailscale Funnel HTTPS public vers http://127.0.0.1:${PORT} ..."
    $SUDO tailscale serve reset >/dev/null 2>&1 || true
    $SUDO tailscale funnel --bg "$PORT"
elif [[ "$MODE" == "serve" ]]; then
    echo "Activation de Tailscale Serve HTTPS privé (tailnet uniquement) vers http://127.0.0.1:${PORT} ..."
    $SUDO tailscale funnel reset >/dev/null 2>&1 || true
    $SUDO tailscale serve --bg "$PORT"
else
    echo "Mode VPN pur : pas de Funnel/Serve activé. Accès direct sur l'interface tailscale0."
    if command -v ufw >/dev/null 2>&1; then
        $SUDO ufw allow in on tailscale0 to any port "$PORT" proto tcp || true
    fi
fi

# 4. Déterminer automatiquement l'URL publique si non fournie
if [[ -z "$PUBLIC_URL" ]]; then
    TS_DNS="$($SUDO tailscale status --json 2>/dev/null | python3 -c 'import json,sys; d=json.load(sys.stdin); print((d.get("Self",{}).get("DNSName") or "").rstrip("."))' 2>/dev/null || true)"
    if [[ -n "$TS_DNS" && ( "$MODE" == "funnel" || "$MODE" == "serve" ) ]]; then
        PUBLIC_URL="https://${TS_DNS}"
    else
        TS_IP="$($SUDO tailscale ip -4 2>/dev/null | head -n 1 || true)"
        if [[ -n "$TS_IP" ]]; then
            PUBLIC_URL="http://${TS_IP}:${PORT}"
        fi
    fi
fi

# 5. Mettre à jour [app].public_url dans .streamlit/secrets.toml si disponible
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
echo "=== Tailscale configuré ! ==="
echo "Statut Tailscale : tailscale status"
if [[ "$MODE" == "funnel" ]]; then
    echo "Statut Funnel    : tailscale funnel status"
elif [[ "$MODE" == "serve" ]]; then
    echo "Statut Serve     : tailscale serve status"
fi
if [[ -n "$PUBLIC_URL" ]]; then
    echo "Accès            : ${PUBLIC_URL%/}"
fi
