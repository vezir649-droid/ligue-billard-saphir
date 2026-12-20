-- Schéma PostgreSQL local pour LigueBillardSaphir (VM Ubuntu VirtualBox)
-- Stocke les fichiers de données officiels (.json / .csv) avec empreinte SHA-1 et horodatage UTC.

CREATE TABLE IF NOT EXISTS public.saphir_files (
    filename TEXT PRIMARY KEY,
    content TEXT NOT NULL,
    sha1 TEXT NOT NULL,
    commit_message TEXT DEFAULT '',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_saphir_files_updated_at
    ON public.saphir_files (updated_at DESC);
