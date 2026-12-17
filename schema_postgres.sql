-- Schéma PostgreSQL local pour LigueBillardSaphir (Ubuntu VM)
-- Remplace la table distante public.saphir_files de Supabase sans réécriture risquée.

CREATE TABLE IF NOT EXISTS public.saphir_files (
    filename TEXT PRIMARY KEY,
    content TEXT NOT NULL,
    sha1 TEXT NOT NULL,
    commit_message TEXT DEFAULT '',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_saphir_files_updated_at
    ON public.saphir_files (updated_at DESC);
