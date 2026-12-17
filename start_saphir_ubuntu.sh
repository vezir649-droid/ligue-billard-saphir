#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="${PROJECT_DIR:-$HOME/LigueBillardSaphir}"
VENV_DIR="${VENV_DIR:-$PROJECT_DIR/.venv}"
APP_FILE="app.py"
PORT="${PORT:-8502}"

if ! pg_isready -q; then
    echo "Démarrage de PostgreSQL..."
    sudo systemctl start postgresql
fi

for _ in $(seq 1 30); do
    if pg_isready -q; then
        break
    fi
    sleep 1
done

if ! pg_isready -q; then
    echo "Erreur : PostgreSQL n'a pas démarré à temps." >&2
    exit 1
fi

cd "$PROJECT_DIR"
exec "$VENV_DIR/bin/streamlit" run "$APP_FILE" \
    --server.address 0.0.0.0 \
    --server.port "$PORT" \
    --server.headless true
