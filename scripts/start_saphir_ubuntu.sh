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

# Mise à jour automatique de app.py depuis GitHub avant de lancer Streamlit
if [ "${AUTO_UPDATE_APP:-1}" != "0" ] && [ -d ".git" ]; then
    GIT_BRANCH="${GIT_BRANCH:-$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo main)}"
    if [ "$GIT_BRANCH" = "HEAD" ] || [ -z "$GIT_BRANCH" ]; then
        GIT_BRANCH="main"
    fi
    echo "Vérification de la dernière version de $APP_FILE sur GitHub ($GIT_BRANCH)..."
    TMP_APP="${APP_FILE}.gh.tmp"
    rm -f "$TMP_APP"
    if timeout 15 git fetch --quiet origin "$GIT_BRANCH" \
        && git show "origin/${GIT_BRANCH}:${APP_FILE}" > "$TMP_APP" \
        && [ -s "$TMP_APP" ]; then
        if [ -f "$APP_FILE" ] && cmp -s "$TMP_APP" "$APP_FILE"; then
            rm -f "$TMP_APP"
            echo "$APP_FILE est déjà à jour avec origin/$GIT_BRANCH."
        elif "$VENV_DIR/bin/python3" -c "import ast, sys; ast.parse(open(sys.argv[1], 'rb').read())" "$TMP_APP"; then
            mv -f "$TMP_APP" "$APP_FILE"
            echo "$APP_FILE mis à jour depuis origin/$GIT_BRANCH."
        else
            rm -f "$TMP_APP"
            echo "Avertissement : syntaxe invalide détectée dans $APP_FILE distant, conservation de la version locale." >&2
        fi
    else
        rm -f "$TMP_APP"
        echo "Avertissement : impossible de mettre à jour $APP_FILE depuis GitHub, démarrage avec la version locale." >&2
    fi
    # Synchroniser les ressources statiques (logos d'équipes, icônes, bannières) si présentes sur GitHub
    if git ls-tree -r --name-only "origin/${GIT_BRANCH}" -- static >/dev/null 2>&1; then
        git checkout "origin/${GIT_BRANCH}" -- static 2>/dev/null || true
    fi
fi

exec "$VENV_DIR/bin/streamlit" run "$APP_FILE" \
    --server.address "${BIND_ADDRESS:-0.0.0.0}" \
    --server.port "$PORT" \
    --server.headless true
