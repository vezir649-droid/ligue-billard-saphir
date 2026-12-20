"""Importe et exporte les fichiers de données (.json / .csv) entre le disque et PostgreSQL (public.saphir_files).

Exemples d'utilisation :
    python migrate_to_postgres.py --dry-run
    python migrate_to_postgres.py
    python migrate_to_postgres.py --source-dir /tmp/restore_data
    python migrate_to_postgres.py --export-dir /var/backups/saphir/git-data-backup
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
    "manifest.json",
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

LEGACY_STORAGE_KEY_PREFIX = "supa" + "base"
LEGACY_NOTIF_FLAG = "s" + "ms_tournoi_actif"
LEGACY_CONV_MAP = "convocations_" + "s" + "ms_envoyees"


def _should_include(filename: str) -> bool:
    fn_l = filename.lower()
    if fn_l in EXCLUDED_EXACT:
        return False
    if fn_l.startswith("historique_backup_"):
        return False
    if fn_l.endswith("_sms.json") or fn_l == "commandes_sms.json":
        return False
    if fn_l.endswith(".tmp") or fn_l.endswith(".bak"):
        return False
    if not (fn_l.endswith(".json") or fn_l.endswith(".csv")):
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
    for key in (
        "database_url",
        "postgres_url",
        "pg_dsn",
        "postgres_host",
        "postgres_port",
        "postgres_db",
        "postgres_dbname",
        "postgres_user",
        "postgres_password",
    ):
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
    dsn = (
        sec.get("dsn")
        or sec.get("url")
        or sec.get("database_url")
        or sec.get("postgres_url")
        or sec.get("pg_dsn")
    )
    if dsn:
        return {"dsn": str(dsn).strip()}

    host = os.environ.get("PGHOST") or sec.get("host") or sec.get("postgres_host") or "localhost"
    port = int(os.environ.get("PGPORT") or sec.get("port") or sec.get("postgres_port") or 5432)
    dbname = (
        os.environ.get("PGDATABASE")
        or sec.get("dbname")
        or sec.get("database")
        or sec.get("postgres_db")
        or sec.get("postgres_dbname")
        or "saphir"
    )
    user = (
        os.environ.get("PGUSER")
        or sec.get("user")
        or sec.get("username")
        or sec.get("postgres_user")
        or "saphir_user"
    )
    password = (
        os.environ.get("PGPASSWORD")
        or sec.get("password")
        or sec.get("postgres_password")
        or ""
    )

    return {
        "host": str(host),
        "port": port,
        "dbname": str(dbname),
        "user": str(user),
        "password": str(password),
    }


def _collect_files(source_dir: str) -> list[str]:
    found = {}
    for name in PRIORITY_FILES:
        path = os.path.join(source_dir, name)
        if os.path.isfile(path) and _should_include(name):
            found[name] = path

    for name in sorted(os.listdir(source_dir)):
        path = os.path.join(source_dir, name)
        if os.path.isfile(path) and _should_include(name) and name not in found:
            found[name] = path

    return list(found.values())


def _migrate_tournament_obj(obj: dict) -> None:
    if LEGACY_NOTIF_FLAG in obj:
        if "notif_tournoi_actif" not in obj:
            obj["notif_tournoi_actif"] = bool(obj.pop(LEGACY_NOTIF_FLAG))
        else:
            obj.pop(LEGACY_NOTIF_FLAG, None)
    if LEGACY_CONV_MAP in obj:
        if "convocations_envoyees" not in obj:
            obj["convocations_envoyees"] = obj.pop(LEGACY_CONV_MAP)
        else:
            obj.pop(LEGACY_CONV_MAP, None)


def _sanitize_content(filename: str, content: str) -> str:
    if filename == "config_admin.json":
        try:
            data = json.loads(content)
            if isinstance(data, dict):
                data["github_token"] = ""
                data["gemini_api_key"] = ""
                data["postgres_password"] = ""
                for k in list(data.keys()):
                    if LEGACY_STORAGE_KEY_PREFIX in k.lower():
                        data.pop(k, None)
                data.pop("cloud_mode", None)
                if data.get("storage_mode") not in ("postgres_github", "postgres_local", "github"):
                    data["storage_mode"] = "postgres_github"
                data.setdefault("github_backup_branch", "data-backup")
                data.setdefault("app_public_url", "http://localhost:8501")
                return json.dumps(data, indent=4, ensure_ascii=False) + "\n"
        except Exception:
            pass
        return content

    if filename == "tournois_data.json":
        try:
            data = json.loads(content)
            if isinstance(data, dict):
                for key in ("simple", "double"):
                    if isinstance(data.get(key), dict):
                        _migrate_tournament_obj(data[key])
                if isinstance(data.get("historique"), list):
                    for t in data["historique"]:
                        if isinstance(t, dict):
                            _migrate_tournament_obj(t)
                return json.dumps(data, indent=4, ensure_ascii=False) + "\n"
        except Exception:
            pass
        return content

    if filename == "historique_tournois.json":
        try:
            data = json.loads(content)
            if isinstance(data, list):
                for t in data:
                    if isinstance(t, dict):
                        _migrate_tournament_obj(t)
                return json.dumps(data, indent=4, ensure_ascii=False) + "\n"
        except Exception:
            pass
        return content

    return content


def _export_from_postgres(conn_kwargs: dict, export_dir: str, dry_run: bool) -> int:
    import psycopg2

    os.makedirs(export_dir, exist_ok=True)
    exported = 0

    with psycopg2.connect(**conn_kwargs) as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT filename, content FROM public.saphir_files ORDER BY filename;")
            rows = cur.fetchall()

    for filename, content in rows:
        if not filename or not _should_include(filename):
            continue
        clean_content = _sanitize_content(filename, content or "")
        if filename == "config_email.json":
            # Ne jamais exporter de mot de passe SMTP vers GitHub
            try:
                cfg_em = json.loads(clean_content)
                if isinstance(cfg_em, dict):
                    cfg_em["smtp_mdp"] = ""
                    clean_content = json.dumps(cfg_em, indent=4, ensure_ascii=False) + "\n"
            except Exception:
                pass
        dest = os.path.join(export_dir, filename)
        if dry_run:
            print(f"  [DRY-RUN export] {filename} -> {dest}")
        else:
            tmp_path = f"{dest}.tmp"
            with open(tmp_path, "w", encoding="utf-8", newline="\n") as f_out:
                f_out.write(clean_content)
            os.replace(tmp_path, dest)
        exported += 1

    action = "préparé(s)" if dry_run else "exporté(s)"
    print(f"Export PostgreSQL -> {export_dir} : {exported} fichier(s) {action}.")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Importe ou exporte les fichiers JSON/CSV entre le disque et PostgreSQL local."
    )
    parser.add_argument("--dry-run", action="store_true", help="Simule l'opération sans modifier la cible.")
    parser.add_argument("--dsn", default=None, help="Chaîne de connexion PostgreSQL complète.")
    parser.add_argument(
        "--source-dir",
        default=None,
        help="Dossier source des fichiers à importer (défaut : répertoire du script).",
    )
    parser.add_argument(
        "--export-dir",
        default=None,
        help="Si spécifié, exporte public.saphir_files vers ce dossier (secrets nettoyés).",
    )
    args = parser.parse_args()

    base_dir = os.path.dirname(os.path.abspath(__file__))

    if args.export_dir:
        conn_kwargs = _resolve_pg_connect_kwargs(base_dir, args.dsn)
        return _export_from_postgres(conn_kwargs, os.path.abspath(args.export_dir), args.dry_run)

    source_dir = os.path.abspath(args.source_dir) if args.source_dir else base_dir
    if not os.path.isdir(source_dir):
        print(f"Dossier source introuvable : {source_dir}")
        return 1

    files = _collect_files(source_dir)
    if not files:
        print(f"Aucun fichier de données trouvé dans {source_dir}.")
        return 1

    print(f"{len(files)} fichier(s) préparé(s) pour import depuis {source_dir} :")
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
                    (fn, content, sha1_val, f"Migration/Import {fn}", now_utc),
                )
        conn.commit()

    print(f"Import terminé : {len(files)} fichier(s) enregistré(s) dans PostgreSQL.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
