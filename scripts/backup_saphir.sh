#!/usr/bin/env bash
set -euo pipefail

# Sauvegarde automatisée (Niveau 2 : locale PostgreSQL + Niveau 3 : distante GitHub branche data-backup)
# Usage :
#   ./scripts/backup_saphir.sh [--no-github | --shutdown]

PROJECT_DIR="${PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
BACKUP_DIR="${BACKUP_DIR:-/var/backups/saphir}"
BACKUP_BRANCH="${GITHUB_BACKUP_BRANCH:-data-backup}"
NO_GITHUB=0
SHUTDOWN_MODE=0
GITHUB_TIMEOUT="${GITHUB_TIMEOUT:-0}"

for arg in "$@"; do
    case "$arg" in
        --no-github)
            NO_GITHUB=1
            ;;
        --shutdown)
            SHUTDOWN_MODE=1
            if [[ "$GITHUB_TIMEOUT" -eq 0 ]]; then
                GITHUB_TIMEOUT=10
            fi
            ;;
        *)
            echo "Argument inconnu : $arg" >&2
            exit 1
            ;;
    esac
done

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
DUMP_TMP="${DUMP_FILE}.tmp"

echo "[$(date -Iseconds)] Début sauvegarde PostgreSQL -> $DUMP_FILE"
rm -f "$DUMP_TMP"
pg_dump -h "${PGHOST:-localhost}" -p "${PGPORT:-5432}" -U "${PGUSER:-saphir_user}" -d "${PGDATABASE:-saphir}" | gzip > "$DUMP_TMP"
mv -f "$DUMP_TMP" "$DUMP_FILE"

# Archive mensuelle le 1er du mois
if [[ "$(date +%d)" == "01" ]]; then
    cp -f "$DUMP_FILE" "$BACKUP_DIR/monthly/saphir_$(date +%Y-%m).sql.gz"
fi

# Rotation : 30 jours pour les dumps quotidiens, 365 jours pour les mensuels
find "$BACKUP_DIR" -maxdepth 1 -name "saphir_*.sql.gz" -mtime +30 -delete || true
find "$BACKUP_DIR/monthly" -maxdepth 1 -name "saphir_*.sql.gz" -mtime +365 -delete || true
echo "[$(date -Iseconds)] Dump PostgreSQL terminé ($(du -h "$DUMP_FILE" | awk '{print $1}'))."

_git_net() {
    if [[ "$GITHUB_TIMEOUT" -gt 0 ]]; then
        timeout "$GITHUB_TIMEOUT" env GIT_TERMINAL_PROMPT=0 git "$@"
    else
        env GIT_TERMINAL_PROMPT=0 git "$@"
    fi
}

_sync_github_data() {
    local git_backup_dir="$BACKUP_DIR/git-data-backup"
    local remote_url push_url
    remote_url="$(git -C "$PROJECT_DIR" remote get-url origin 2>/dev/null || echo "")"
    if [[ -n "${GITHUB_TOKEN:-}" && -n "${GITHUB_REPO:-}" ]]; then
        push_url="https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPO}.git"
    else
        push_url="$remote_url"
    fi

    if [[ -z "$push_url" ]]; then
        echo "[$(date -Iseconds)] Avertissement : aucun remote GitHub configuré, export distant ignoré." >&2
        return 0
    fi

    if [[ ! -d "$git_backup_dir/.git" ]]; then
        mkdir -p "$git_backup_dir"
        git -C "$git_backup_dir" init
        git -C "$git_backup_dir" remote add origin "$push_url"
        git -C "$git_backup_dir" config user.name "Saphir Backup Bot"
        git -C "$git_backup_dir" config user.email "backup@saphir.local"
        if _git_net -C "$git_backup_dir" ls-remote --exit-code --heads origin "$BACKUP_BRANCH" >/dev/null 2>&1; then
            _git_net -C "$git_backup_dir" fetch origin "$BACKUP_BRANCH"
            git -C "$git_backup_dir" checkout -B "$BACKUP_BRANCH" "origin/$BACKUP_BRANCH"
        else
            git -C "$git_backup_dir" checkout --orphan "$BACKUP_BRANCH"
        fi
    else
        git -C "$git_backup_dir" remote set-url origin "$push_url"
        if _git_net -C "$git_backup_dir" ls-remote --exit-code --heads origin "$BACKUP_BRANCH" >/dev/null 2>&1; then
            _git_net -C "$git_backup_dir" fetch origin "$BACKUP_BRANCH"
            git -C "$git_backup_dir" reset --hard "origin/$BACKUP_BRANCH"
        fi
    fi

    # Exporter uniquement les fichiers de données (secrets SMTP/GitHub/PG nettoyés)
    "$PROJECT_DIR/.venv/bin/python" "$PROJECT_DIR/migrate_to_postgres.py" --export-dir "$git_backup_dir"

    git -C "$git_backup_dir" add -A
    if ! git -C "$git_backup_dir" diff --cached --quiet; then
        git -C "$git_backup_dir" commit -m "Sauvegarde automatique données PostgreSQL (${STAMP})"
        _git_net -C "$git_backup_dir" push -u origin "$BACKUP_BRANCH"
        echo "[$(date -Iseconds)] Sauvegarde distante GitHub poussée sur branche '$BACKUP_BRANCH'."
    else
        echo "[$(date -Iseconds)] Aucun changement de données à pousser sur '$BACKUP_BRANCH'."
    fi
}

# Export JSON/CSV vers GitHub (branche dédiée data-backup, zéro secret)
if [[ "$NO_GITHUB" -eq 0 ]]; then
    if [[ "$SHUTDOWN_MODE" -eq 1 ]]; then
        if ! _sync_github_data; then
            echo "[$(date -Iseconds)] Avertissement : export GitHub interrompu ou hors ligne pendant l'arrêt (dump local conservé, rattrapage au prochain démarrage)." >&2
        fi
    else
        _sync_github_data
    fi
fi

# Vider les tampons disque avant l'arrêt éventuel de la VM
sync
