#!/usr/bin/env bash
set -euo pipefail

# Déploiement sécurisé depuis GitHub avec sauvegarde pré-déploiement,
# contrôle syntaxique, healthcheck HTTP et rollback automatique en cas d'échec.
# Usage :
#   ./scripts/deploy_ubuntu.sh [branche] [--sync-data]

PROJECT_DIR="${PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
BRANCH="${DEPLOY_BRANCH:-migration-ubuntu-pg}"
SYNC_DATA=0
for arg in "$@"; do
    if [[ "$arg" == "--sync-data" ]]; then
        SYNC_DATA=1
    else
        BRANCH="$arg"
    fi
done
SERVICE_NAME="${SERVICE_NAME:-saphir-app.service}"
PORT="${PORT:-8501}"
BACKUP_DIR="${BACKUP_DIR:-/var/backups/saphir}"
HEALTH_URL="http://127.0.0.1:${PORT}/_stcore/health"

cd "$PROJECT_DIR"

echo "=== Déploiement LigueBillardSaphir (branche : $BRANCH) ==="

# 1. Vérifier qu'il n'y a pas de modifications locales sur les fichiers de code suivis
if ! git diff --quiet -- migrate_to_postgres.py requirements.txt schema_postgres.sql scripts/; then
    echo "Erreur : des modifications locales non commitées existent sur le code :" >&2
    git status --short -- migrate_to_postgres.py requirements.txt schema_postgres.sql scripts/ >&2
    echo "Déploiement annulé." >&2
    exit 1
fi

if ! git diff --quiet -- app.py; then
    git fetch --quiet origin "$BRANCH" || true
    APP_BLOB="$(git hash-object app.py 2>/dev/null || echo "")"
    if [[ -n "$APP_BLOB" ]] && git rev-list --objects "HEAD..origin/$BRANCH" 2>/dev/null | awk '{print $1}' | grep -qx "$APP_BLOB"; then
        echo "Info : app.py a déjà été pré-actualisé au démarrage depuis GitHub ; réalignement Git automatique."
        git checkout -- app.py
    else
        echo "Erreur : des modifications locales non commitées existent sur app.py :" >&2
        git status --short -- app.py >&2
        echo "Déploiement annulé." >&2
        exit 1
    fi
fi

# 2. Charger les identifiants PostgreSQL depuis .streamlit/secrets.toml (si non fournis par env)
load_pg_env() {
    eval "$("$PROJECT_DIR/.venv/bin/python" - "$PROJECT_DIR/.streamlit/secrets.toml" <<'PY'
import os, shlex, sys, tomllib
path = sys.argv[1]
if not os.path.isfile(path):
    sys.exit(0)
with open(path, "rb") as f:
    data = tomllib.load(f)
pg = data.get("postgres", {}) if isinstance(data.get("postgres"), dict) else {}
mapping = {
    "PGHOST": pg.get("host", "localhost"),
    "PGPORT": str(pg.get("port", 5432)),
    "PGDATABASE": pg.get("dbname", "saphir"),
    "PGUSER": pg.get("user", "saphir_user"),
    "PGPASSWORD": pg.get("password", ""),
}
for k, v in mapping.items():
    if not os.environ.get(k) and v != "":
        print(f"export {k}={shlex.quote(str(v))}")
PY
)"
}

load_pg_env

# 3. Sauvegarde pré-déploiement PostgreSQL
mkdir -p "$BACKUP_DIR/pre-deploy"
STAMP="$(date +%Y%m%d_%H%M%S)"
PRE_DUMP="$BACKUP_DIR/pre-deploy/pre_deploy_${STAMP}.sql.gz"
echo "Sauvegarde pré-déploiement : $PRE_DUMP"
pg_dump -h "${PGHOST:-localhost}" -p "${PGPORT:-5432}" -U "${PGUSER:-saphir_user}" -d "${PGDATABASE:-saphir}" | gzip > "$PRE_DUMP"

# Nettoyage des sauvegardes pré-déploiement > 14 jours
find "$BACKUP_DIR/pre-deploy" -name "pre_deploy_*.sql.gz" -mtime +14 -delete || true

# 4. Mémoriser le commit courant pour rollback éventuel
PREV_COMMIT="$(git rev-parse HEAD)"
PREV_REQ_HASH="$(sha1sum requirements.txt | awk '{print $1}')"
echo "Commit actuel : $PREV_COMMIT"

rollback() {
    echo "!!! ROLLBACK vers $PREV_COMMIT !!!" >&2
    git reset --hard "$PREV_COMMIT"
    sudo systemctl restart "$SERVICE_NAME" || true
    exit 1
}

# 5. Récupération de la nouvelle version depuis GitHub
# Nettoyer les modifications locales des fichiers de données suivis (*.json, *.csv)
# qui sont gérés dans PostgreSQL (déjà sauvegardé par pg_dump ci-dessus) afin d'éviter
# que git pull --ff-only échoue et déclenche un rollback.
git checkout -- '*.json' '*.csv' 2>/dev/null || true

git fetch origin "$BRANCH"
git checkout "$BRANCH"
git pull --ff-only origin "$BRANCH" || rollback
chmod +x "$PROJECT_DIR/start_saphir_ubuntu.sh" "$PROJECT_DIR/scripts/"*.sh

NEW_COMMIT="$(git rev-parse HEAD)"
echo "Nouveau commit : $NEW_COMMIT"

# Optionnel : réimporter dans PostgreSQL les fichiers JSON/CSV présents dans le dépôt
if [[ "$SYNC_DATA" -eq 1 ]]; then
    echo "Synchronisation des fichiers JSON/CSV vers PostgreSQL (--sync-data)..."
    "$PROJECT_DIR/.venv/bin/python" "$PROJECT_DIR/migrate_to_postgres.py" || rollback
fi

# 6. Mise à jour des dépendances si requirements.txt a changé
NEW_REQ_HASH="$(sha1sum requirements.txt | awk '{print $1}')"
if [[ "$PREV_REQ_HASH" != "$NEW_REQ_HASH" ]]; then
    echo "Mise à jour des dépendances Python..."
    "$PROJECT_DIR/.venv/bin/pip" install -r requirements.txt || rollback
fi

# 7. Application idempotente du schéma PostgreSQL
if [[ -f "$PROJECT_DIR/schema_postgres.sql" ]]; then
    echo "Vérification du schéma PostgreSQL..."
    psql -h "${PGHOST:-localhost}" -p "${PGPORT:-5432}" -U "${PGUSER:-saphir_user}" -d "${PGDATABASE:-saphir}" -v ON_ERROR_STOP=1 -f "$PROJECT_DIR/schema_postgres.sql" || rollback
fi

# 8. Contrôle syntaxique Python
echo "Contrôle syntaxique..."
"$PROJECT_DIR/.venv/bin/python" -m py_compile app.py migrate_to_postgres.py || rollback

# 9. Redémarrage du service systemd
echo "Redémarrage de $SERVICE_NAME..."
sudo systemctl restart "$SERVICE_NAME" || rollback

# 10. Healthcheck Streamlit (attente max 30 s)
echo "Vérification santé ($HEALTH_URL)..."
HEALTH_OK=0
for _ in $(seq 1 30); do
    if curl -sf "$HEALTH_URL" | grep -qi "ok"; then
        HEALTH_OK=1
        break
    fi
    sleep 1
done

if [[ "$HEALTH_OK" -ne 1 ]]; then
    echo "Erreur : l'application ne répond pas après redémarrage." >&2
    journalctl -u "$SERVICE_NAME" -n 40 --no-pager >&2 || true
    rollback
fi

echo "=== Déploiement réussi ! ($PREV_COMMIT -> $NEW_COMMIT) ==="
