#!/usr/bin/env bash
set -euo pipefail

# Restauration de PostgreSQL local depuis un dump SQL ou depuis GitHub (data-backup / main).
# Usage :
#   ./scripts/restore_saphir.sh --from-sql /var/backups/saphir/saphir_2026-12-20_0330.sql.gz
#   ./scripts/restore_saphir.sh --from-github [branche]

PROJECT_DIR="${PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
SERVICE_NAME="${SERVICE_NAME:-saphir-app.service}"
BACKUP_DIR="${BACKUP_DIR:-/var/backups/saphir}"
PORT="${PORT:-8501}"

if [[ $# -lt 1 ]]; then
    echo "Usage : $0 --from-sql <fichier.sql.gz> | --from-github [branche]" >&2
    exit 1
fi

MODE="$1"

# Charger les identifiants PostgreSQL depuis .streamlit/secrets.toml
eval "$("$PROJECT_DIR/.venv/bin/python" - "$PROJECT_DIR/.streamlit/secrets.toml" <<'PY'
import os, shlex, sys, tomllib
path = sys.argv[1]
if not os.path.isfile(path):
    sys.exit(0)
with open(path, "rb") as f:
    data = tomllib.load(f)
pg = data.get("postgres", {}) if isinstance(data.get("postgres"), dict) else {}
gh = data.get("github", {}) if isinstance(data.get("github"), dict) else {}
mapping = {
    "PGHOST": pg.get("host", "localhost"),
    "PGPORT": str(pg.get("port", 5432)),
    "PGDATABASE": pg.get("dbname", "saphir"),
    "PGUSER": pg.get("user", "saphir_user"),
    "PGPASSWORD": pg.get("password", ""),
    "GITHUB_TOKEN": gh.get("token", ""),
    "GITHUB_REPO": gh.get("repo", "vezir649-droid/ligue-billard-saphir"),
}
for k, v in mapping.items():
    if not os.environ.get(k) and v != "":
        print(f"export {k}={shlex.quote(str(v))}")
PY
)"

mkdir -p "$BACKUP_DIR/pre-deploy"
SAFETY_DUMP="$BACKUP_DIR/pre-deploy/pre_restore_$(date +%Y%m%d_%H%M%S).sql.gz"
echo "Sauvegarde de sécurité avant restauration : $SAFETY_DUMP"
pg_dump -h "${PGHOST:-localhost}" -p "${PGPORT:-5432}" -U "${PGUSER:-saphir_user}" -d "${PGDATABASE:-saphir}" | gzip > "$SAFETY_DUMP" || true

echo "Arrêt temporaire de $SERVICE_NAME..."
sudo systemctl stop "$SERVICE_NAME" || true

if [[ "$MODE" == "--from-sql" ]]; then
    SQL_FILE="${2:-}"
    if [[ -z "$SQL_FILE" || ! -f "$SQL_FILE" ]]; then
        echo "Erreur : fichier SQL introuvable : $SQL_FILE" >&2
        sudo systemctl start "$SERVICE_NAME" || true
        exit 1
    fi
    echo "Restauration PostgreSQL depuis $SQL_FILE..."
    psql -h "${PGHOST:-localhost}" -p "${PGPORT:-5432}" -U "${PGUSER:-saphir_user}" -d "${PGDATABASE:-saphir}" -v ON_ERROR_STOP=1 -c "DROP TABLE IF EXISTS public.saphir_files;"
    if [[ "$SQL_FILE" == *.gz ]]; then
        gunzip -c "$SQL_FILE" | psql -h "${PGHOST:-localhost}" -p "${PGPORT:-5432}" -U "${PGUSER:-saphir_user}" -d "${PGDATABASE:-saphir}" -v ON_ERROR_STOP=1
    else
        psql -h "${PGHOST:-localhost}" -p "${PGPORT:-5432}" -U "${PGUSER:-saphir_user}" -d "${PGDATABASE:-saphir}" -v ON_ERROR_STOP=1 -f "$SQL_FILE"
    fi

elif [[ "$MODE" == "--from-github" ]]; then
    TARGET_BRANCH="${2:-data-backup}"
    TMP_DIR="$(mktemp -d)"
    trap 'rm -rf "$TMP_DIR"' EXIT

    if [[ -n "${GITHUB_TOKEN:-}" && -n "${GITHUB_REPO:-}" ]]; then
        CLONE_URL="https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPO}.git"
    else
        CLONE_URL="$(git -C "$PROJECT_DIR" remote get-url origin)"
    fi

    echo "Clonage de la branche '$TARGET_BRANCH' depuis GitHub..."
    if ! git clone --depth 1 --branch "$TARGET_BRANCH" "$CLONE_URL" "$TMP_DIR/repo"; then
        echo "Branche '$TARGET_BRANCH' introuvable, repli sur 'main'..."
        git clone --depth 1 --branch "main" "$CLONE_URL" "$TMP_DIR/repo"
    fi

    echo "Réimportation des fichiers JSON/CSV dans PostgreSQL..."
    "$PROJECT_DIR/.venv/bin/python" "$PROJECT_DIR/migrate_to_postgres.py" --source-dir "$TMP_DIR/repo"
else
    echo "Mode inconnu : $MODE (attendu : --from-sql ou --from-github)" >&2
    sudo systemctl start "$SERVICE_NAME" || true
    exit 1
fi

echo "Redémarrage de $SERVICE_NAME..."
sudo systemctl start "$SERVICE_NAME"

for _ in $(seq 1 30); do
    if curl -sf "http://127.0.0.1:${PORT}/_stcore/health" | grep -qi "ok"; then
        echo "=== Restauration terminée avec succès ! ==="
        exit 0
    fi
    sleep 1
done

echo "Avertissement : le service a redémarré mais le healthcheck n'a pas répondu dans les 30s." >&2
exit 1
