#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="${PROJECT_DIR:-$HOME/LigueBillardSaphir}"
VENV_DIR="${VENV_DIR:-$PROJECT_DIR/.venv}"
APP_FILE="${APP_FILE:-app.py}"
PORT="${PORT:-8501}"
PGHOST="${PGHOST:-localhost}"
PGPORT="${PGPORT:-5432}"

# Attendre que PostgreSQL soit prêt (sans sudo bloquant sous systemd)
for _ in $(seq 1 30); do
    if pg_isready -h "$PGHOST" -p "$PGPORT" -q; then
        break
    fi
    sleep 1
done

if ! pg_isready -h "$PGHOST" -p "$PGPORT" -q; then
    echo "Erreur : PostgreSQL n'est pas joignable sur ${PGHOST}:${PGPORT}." >&2
    exit 1
fi

cd "$PROJECT_DIR"
exec "$VENV_DIR/bin/streamlit" run "$APP_FILE" \
    --server.address "${BIND_ADDRESS:-0.0.0.0}" \
    --server.port "$PORT" \
    --server.headless true
