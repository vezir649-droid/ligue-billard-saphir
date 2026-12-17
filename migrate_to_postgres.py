"""Importe les fichiers de données locaux (.json / .csv) dans PostgreSQL (public.saphir_files).

Utilisation :
    python migrate_to_postgres.py [--dry-run] [--dsn postgresql://user:pass@localhost:5432/db]
"""

import argparse
import hashlib
import json
import os
from datetime import datetime, timezone

try:
    import tomllib
except ImportError:
    tomllib = None

EXCLUDED_EXACT = {
    "session_lock.json",
    "joueurs_sms.json",
    "config_sms.json",
    "commandes_sms.json",
}

PRIORITY_FILES = [
    "historique_matchs.json",
    "historique_tournois.json",
    "tournois_data.json",
    "sauvegarde_saisie_secours.json",
    "equipes-saphir.csv",
    "joueurs_stats.csv",
    "horaire_saphir.json",
    "config_email.json",
    "config_admin.json",
    "config_saison.json",
    "joueurs.json",
]


def _should_include(filename: str) -> bool:
    if filename in EXCLUDED_EXACT:
        return False
    if filename.startswith("historique_backup_"):
        return False
    if not (filename.endswith(".json") or filename.endswith(".csv")):
        return False
    return True


def _load_secrets_pg(base_dir: str) -> dict:
    secrets_path = os.path.join(base_dir, ".streamlit", "secrets.toml")
    if not os.path.isfile(secrets_path) or tomllib is None:
        return {}
    try:
        with open(secrets_path, "rb") as f:
            data = tomllib.load(f)
    except Exception:
        return {}

    pg = {}
    if isinstance(data.get("postgres"), dict):
        pg.update(data["postgres"])
    for key in ("database_url", "postgres_url", "pg_dsn", "postgres_host", "postgres_port", "postgres_db", "postgres_dbname", "postgres_user", "postgres_password"):
        if key in data and data[key]:
            pg[key] = data[key]
    return pg


def _resolve_pg_connect_kwargs(base_dir: str, cli_dsn: str | None) -> dict:
    if cli_dsn:
        return {"dsn": cli_dsn}
    env_dsn = os.environ.get("DATABASE_URL") or os.environ.get("POSTGRES_URL")
    if env_dsn:
        return {"dsn": env_dsn}

    sec = _load_secrets_pg(base_dir)
    dsn = sec.get("dsn") or sec.get("url") or sec.get("database_url") or sec.get("postgres_url") or sec.get("pg_dsn")
    if dsn:
        return {"dsn": str(dsn).strip()}

    host = os.environ.get("PGHOST") or sec.get("host") or sec.get("postgres_host") or "localhost"
    port = int(os.environ.get("PGPORT") or sec.get("port") or sec.get("postgres_port") or 5432)
    dbname = os.environ.get("PGDATABASE") or sec.get("dbname") or sec.get("database") or sec.get("postgres_db") or sec.get("postgres_dbname") or "saphir"
    user = os.environ.get("PGUSER") or sec.get("user") or sec.get("username") or sec.get("postgres_user") or "saphir"
    password = os.environ.get("PGPASSWORD") or sec.get("password") or sec.get("postgres_password") or ""

    return {
        "host": str(host),
        "port": port,
        "dbname": str(dbname),
        "user": str(user),
        "password": str(password),
    }


def _collect_files(base_dir: str) -> list[str]:
    found = {}
    for name in PRIORITY_FILES:
        path = os.path.join(base_dir, name)
        if os.path.isfile(path) and _should_include(name):
            found[name] = path

    for name in sorted(os.listdir(base_dir)):
        path = os.path.join(base_dir, name)
        if os.path.isfile(path) and _should_include(name) and name not in found:
            found[name] = path

    return list(found.values())


def _sanitize_content(filename: str, content: str) -> str:
    if filename != "config_admin.json":
        return content
    try:
        data = json.loads(content)
        if isinstance(data, dict):
            data["github_token"] = ""
            data["gemini_api_key"] = ""
            data["supabase_key"] = ""
            data["cloud_mode"] = "postgres_local"
            return json.dumps(data, indent=4, ensure_ascii=False)
    except Exception:
        pass
    return content


def main() -> int:
    parser = argparse.ArgumentParser(description="Importe les fichiers JSON/CSV vers PostgreSQL local.")
    parser.add_argument("--dry-run", action="store_true", help="Affiche les fichiers sans modifier PostgreSQL.")
    parser.add_argument("--dsn", default=None, help="Chaîne de connexion PostgreSQL complète.")
    args = parser.parse_args()

    base_dir = os.path.dirname(os.path.abspath(__file__))
    files = _collect_files(base_dir)
    if not files:
        print("Aucun fichier de données trouvé.")
        return 1

    print(f"{len(files)} fichier(s) préparé(s) pour import dans public.saphir_files :")
    for fp in files:
        print(f"  - {os.path.basename(fp)}")

    if args.dry_run:
        print("Mode --dry-run actif : aucune écriture effectuée.")
        return 0

    import psycopg2

    conn_kwargs = _resolve_pg_connect_kwargs(base_dir, args.dsn)
    schema_path = os.path.join(base_dir, "schema_postgres.sql")

    with psycopg2.connect(**conn_kwargs) as conn:
        with conn.cursor() as cur:
            if os.path.isfile(schema_path):
                with open(schema_path, "r", encoding="utf-8") as f_sql:
                    cur.execute(f_sql.read())
            else:
                cur.execute(
                    """
                    CREATE TABLE IF NOT EXISTS public.saphir_files (
                        filename TEXT PRIMARY KEY,
                        content TEXT NOT NULL,
                        sha1 TEXT NOT NULL,
                        commit_message TEXT DEFAULT '',
                        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
                    );
                    """
                )

            now_utc = datetime.now(timezone.utc)
            for fp in files:
                fn = os.path.basename(fp)
                with open(fp, "r", encoding="utf-8") as f_in:
                    content = _sanitize_content(fn, f_in.read())
                sha1_val = hashlib.sha1(content.encode("utf-8")).hexdigest()
                cur.execute(
                    """
                    INSERT INTO public.saphir_files (filename, content, sha1, commit_message, updated_at)
                    VALUES (%s, %s, %s, %s, %s)
                    ON CONFLICT (filename) DO UPDATE SET
                        content = EXCLUDED.content,
                        sha1 = EXCLUDED.sha1,
                        commit_message = EXCLUDED.commit_message,
                        updated_at = EXCLUDED.updated_at;
                    """,
                    (fn, content, sha1_val, f"Migration initiale {fn}", now_utc),
                )
        conn.commit()

    print(f"✅ Import terminé : {len(files)} fichier(s) enregistrés dans PostgreSQL.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
