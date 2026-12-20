#!/usr/bin/env bash
set -euo pipefail

# Sauvegarde automatisée (Niveau 2 : locale PostgreSQL + Niveau 3 : distante GitHub branche data-backup)
# Usage :
#   ./scripts/backup_saphir.sh [--no-github]

PROJECT_DIR="${PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
BACKUP_DIR="${BACKUP_DIR:-/var/backups/saphir}"
BACKUP_BRANCH="${GITHUB_BACKUP_BRANCH:-data-backup}"
NO_GITHUB=0
if [[ "${1:-}" == "--no-github" ]]; then
    NO_GITHUB=1
fi

mkdir -p "$BACKUP_DIR/monthly"

# Charger PostgreSQL + GitHub depuis .streamlit/secrets.toml (sans afficher de secrets)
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
    "GITHUB_BACKUP_BRANCH": gh.get("backup_branch", "data-backup"),
}
for k, v in mapping.items():
    if not os.environ.get(k) and v != "":
        print(f"export {k}={shlex.quote(str(v))}")
PY
)"

BACKUP_BRANCH="${GITHUB_BACKUP_BRANCH:-$BACKUP_BRANCH}"
STAMP="$(date +%Y-%m-%d_%H%M)"
DUMP_FILE="$BACKUP_DIR/saphir_${STAMP}.sql.gz"

echo "[$(date -Iseconds)] Début sauvegarde PostgreSQL -> $DUMP_FILE"
pg_dump -h "${PGHOST:-localhost}" -p "${PGPORT:-5432}" -U "${PGUSER:-saphir_user}" -d "${PGDATABASE:-saphir}" | gzip > "$DUMP_FILE"

# Archive mensuelle le 1er du mois
if [[ "$(date +%d)" == "01" ]]; then
    cp "$DUMP_FILE" "$BACKUP_DIR/monthly/saphir_$(date +%Y-%m).sql.gz"
fi

# Rotation : 30 jours pour les dumps quotidiens, 365 jours pour les mensuels
find "$BACKUP_DIR" -maxdepth 1 -name "saphir_*.sql.gz" -mtime +30 -delete || true
find "$BACKUP_DIR/monthly" -maxdepth 1 -name "saphir_*.sql.gz" -mtime +365 -delete || true
echo "[$(date -Iseconds)] Dump PostgreSQL terminé ($(du -h "$DUMP_FILE" | awk '{print $1}'))."

# Export JSON/CSV vers GitHub (branche dédiée data-backup, zéro secret)
if [[ "$NO_GITHUB" -eq 0 ]]; then
    GIT_BACKUP_DIR="$BACKUP_DIR/git-data-backup"
    REMOTE_URL="$(git -C "$PROJECT_DIR" remote get-url origin 2>/dev/null || echo "")"
    if [[ -n "${GITHUB_TOKEN:-}" && -n "${GITHUB_REPO:-}" ]]; then
        PUSH_URL="https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPO}.git"
    else
        PUSH_URL="$REMOTE_URL"
    fi

    if [[ -z "$PUSH_URL" ]]; then
        echo "[$(date -Iseconds)] Avertissement : aucun remote GitHub configuré, export distant ignoré." >&2
        exit 0
    fi

    if [[ ! -d "$GIT_BACKUP_DIR/.git" ]]; then
        mkdir -p "$GIT_BACKUP_DIR"
        git -C "$GIT_BACKUP_DIR" init
        git -C "$GIT_BACKUP_DIR" remote add origin "$PUSH_URL"
        git -C "$GIT_BACKUP_DIR" config user.name "Saphir Backup Bot"
        git -C "$GIT_BACKUP_DIR" config user.email "backup@saphir.local"
        if git -C "$GIT_BACKUP_DIR" ls-remote --exit-code --heads origin "$BACKUP_BRANCH" >/dev/null 2>&1; then
            git -C "$GIT_BACKUP_DIR" fetch origin "$BACKUP_BRANCH"
            git -C "$GIT_BACKUP_DIR" checkout -B "$BACKUP_BRANCH" "origin/$BACKUP_BRANCH"
        else
            git -C "$GIT_BACKUP_DIR" checkout --orphan "$BACKUP_BRANCH"
        fi
    else
        git -C "$GIT_BACKUP_DIR" remote set-url origin "$PUSH_URL"
        if git -C "$GIT_BACKUP_DIR" ls-remote --exit-code --heads origin "$BACKUP_BRANCH" >/dev/null 2>&1; then
            git -C "$GIT_BACKUP_DIR" fetch origin "$BACKUP_BRANCH"
            git -C "$GIT_BACKUP_DIR" reset --hard "origin/$BACKUP_BRANCH"
        fi
    fi

    # Exporter uniquement les fichiers de données (secrets SMTP/GitHub/PG nettoyés)
    "$PROJECT_DIR/.venv/bin/python" "$PROJECT_DIR/migrate_to_postgres.py" --export-dir "$GIT_BACKUP_DIR"

    git -C "$GIT_BACKUP_DIR" add -A
    if ! git -C "$GIT_BACKUP_DIR" diff --cached --quiet; then
        git -C "$GIT_BACKUP_DIR" commit -m "Sauvegarde automatique données PostgreSQL (${STAMP})"
        git -C "$GIT_BACKUP_DIR" push -u origin "$BACKUP_BRANCH"
        echo "[$(date -Iseconds)] Sauvegarde distante GitHub poussée sur branche '$BACKUP_BRANCH'."
    else
        echo "[$(date -Iseconds)] Aucun changement de données à pousser sur '$BACKUP_BRANCH'."
    fi
fi
