# Guide de migration vers la VM Ubuntu (PostgreSQL + Streamlit + Courriel uniquement)

Ce fork (`migration-ubuntu-pg`) est isolé de `main` :
- Stockage autonome dans le **PostgreSQL local** de la VM (`mode = "postgres_local"`).
- **SMS désactivés** (plus de dépendance Supabase ni application Android `android-saphir-sms`).
- **Notifications par courriel uniquement** via SMTP (`smtplib`).

---

## 1. Préparer PostgreSQL sur la VM Ubuntu

```bash
sudo -u postgres psql -c "CREATE USER saphir_user WITH PASSWORD 'MOT_DE_PASSE_SOLIDE';"
sudo -u postgres psql -c "CREATE DATABASE saphir OWNER saphir_user;"
```

## 2. Cloner la branche de migration sur la VM

```bash
git clone -b migration-ubuntu-pg https://github.com/vezir649-droid/ligue-billard-saphir.git ~/LigueBillardSaphir-mig
cd ~/LigueBillardSaphir-mig
python3 -m venv .venv
source .venv/bin/activate
pip install --upgrade pip
pip install -r requirements.txt
```

## 3. Configurer les secrets locaux

```bash
cp .streamlit/secrets.toml.example .streamlit/secrets.toml
chmod 600 .streamlit/secrets.toml
nano .streamlit/secrets.toml
```

Vérifiez en particulier :
- `cloud_mode = "postgres_local"`
- `[postgres]` avec `dbname = "saphir"`, `user = "saphir_user"`, `password = ...`
- `[email]` avec votre serveur SMTP et une adresse de test dans `destinataires` pendant la validation.

## 4. Initialiser le schéma et importer les données

```bash
python migrate_to_postgres.py --dry-run
python migrate_to_postgres.py
```

## 5. Lancer en parallèle sur le port 8502 (sans toucher à `test.py` sur 8501)

```bash
chmod +x start_saphir_ubuntu.sh
PORT=8502 PROJECT_DIR="$HOME/LigueBillardSaphir-mig" ./start_saphir_ubuntu.sh
```

Pour un démarrage automatique via `systemd`, créez `/etc/systemd/system/saphir-app.service` en remplaçant `VOTRE_USER` :

```ini
[Unit]
Description=Ligue Billard Saphir (Streamlit + PostgreSQL local)
After=network-online.target postgresql.service
Wants=network-online.target
Requires=postgresql.service

[Service]
Type=simple
User=VOTRE_USER
Environment="HOME=/home/VOTRE_USER"
Environment="PROJECT_DIR=/home/VOTRE_USER/LigueBillardSaphir-mig"
Environment="PORT=8502"
WorkingDirectory=/home/VOTRE_USER/LigueBillardSaphir-mig
ExecStart=/home/VOTRE_USER/LigueBillardSaphir-mig/start_saphir_ubuntu.sh
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now saphir-app.service
sudo ufw allow 8502/tcp
```

## 6. Sauvegarde quotidienne PostgreSQL (cron)

```bash
mkdir -p ~/backups_saphir
(crontab -l 2>/dev/null; echo "0 4 * * * pg_dump -U saphir_user -h localhost saphir | gzip > \$HOME/backups_saphir/saphir_\$(date +\%F).sql.gz && find \$HOME/backups_saphir -name '*.sql.gz' -mtime +30 -delete") | crontab -
```
