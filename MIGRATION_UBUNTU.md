# Guide de migration vers une VM Ubuntu (VirtualBox) — PostgreSQL + Streamlit + GitHub

Cette version de **LigueBillardSaphir** (`migration-ubuntu-pg`) fonctionne de manière 100 % autonome sur une **VM Ubuntu Server 24.04 LTS (VirtualBox)** :

- **Base de données** : PostgreSQL local (`public.saphir_files`, transactionnel, sans cloud externe).
- **Interface Web** : Streamlit auto-hébergé via `systemd` (port `8501`, plus de Streamlit Cloud).
- **Sauvegarde distante & déploiement** : GitHub conservé (code sur `main` / `migration-ubuntu-pg`, données `.json`/`.csv` sur la branche dédiée **`data-backup`** pour éviter tout conflit lors des déploiements).
- **Notifications** : courriel uniquement via SMTP (`smtplib`).
- **Supprimé** : Supabase, Streamlit Cloud (`streamlit.io` / `streamlit.app`), envoi de SMS / Termux / application Android `SaphirSMS`.

---

## Architecture cible

```text
[Poste Dev Windows] ──git push──▶ [GitHub : code (main / migration-ubuntu-pg)]
                                          │             ▲
                             deploy_ubuntu.sh     backup_saphir.sh (cron 03h30)
                             (pull + rollback)    (branche dédiée data-backup)
                                          ▼             │
                ┌───────────────────────────────────────────────────────┐
                │          VM Ubuntu 24.04 LTS (VirtualBox)             │
                │  ┌─────────────────────┐    ┌──────────────────────┐  │
                │  │ Streamlit (app.py)  │───▶│ PostgreSQL local     │  │
                │  │ systemd :8501       │    │ (localhost:5432)     │  │
                │  │ + SMTP (courriels)  │    │ public.saphir_files  │  │
                │  └─────────────────────┘    └──────────┬───────────┘  │
                │                                        ▼              │
                │                          /var/backups/saphir/*.sql.gz │
                └───────────────────────────────────────────────────────┘
```

---

## 1. Déployer la VM n'importe où avec le minimum d'effort (mode portable)

L'architecture **VirtualBox en mode NAT + Tailscale** rend la VM totalement indépendante du lieu, du routeur et de l'adresse IP :
- **Aucune configuration routeur**, **aucune IP fixe**, **aucune ouverture de port** : seul un accès Internet sortant suffit.
- **URL permanente identique partout** (ex. `https://billard-saphir.<tailnet>.ts.net` via Tailscale Funnel/Serve ou IP Tailscale MagicDNS) : dès que la VM démarre, `tailscaled` reconnecte automatiquement le nœud.
- **Résilience hors-ligne** : si le Wi-Fi coupe pendant une soirée, PostgreSQL et Streamlit continuent de tourner localement dans la VM ; dès le retour d'Internet, l'accès distant Tailscale et les sauvegardes GitHub (`data-backup`) reprennent automatiquement.

### Configuration VirtualBox recommandée
- **OS** : Ubuntu Server 24.04 LTS (64-bit)
- **Ressources** : 2 vCPU, 4 Go RAM, disque dynamique 30–40 Go
- **Réseau** : **NAT** (par défaut — fonctionne partout : maison, salle, partage 4G/5G). *Optionnel : ajoutez une redirection de ports `Hôte 8501 → Invité 8501` pour accès local sur le PC hôte même sans Internet.*

### Option 1 — Clé-en-main absolu : export `.ova` (recommandé)
1. Installez et configurez la VM **une seule fois** (section 2 + Tailscale section 3 bis).
2. Éteignez la VM proprement (`sudo poweroff`).
3. Dans VirtualBox : **Fichier → Exporter un appareil virtuel → `LigueBillardSaphir.ova`**.
4. Sur n'importe quel autre PC Windows équipé de VirtualBox : **Fichier → Importer un appareil virtuel**, puis exécutez [scripts/setup_windows_host.ps1](scripts/setup_windows_host.ps1) en PowerShell **Administrateur** pour reconfigurer automatiquement le démarrage headless, l'arrêt propre ACPI lors de l'extinction/redémarrage de Windows, la redirection locale `8501` et le maintien éveillé sur secteur :
   ```powershell
   Set-ExecutionPolicy -Scope Process Bypass -Force
   .\scripts\setup_windows_host.ps1 -VmName "LigueBillardSaphir" -EnableLocalPortForward -KeepAwakeOnAC
   ```
   *(Vous pouvez aussi passer `-OvaPath "C:\chemin\LigueBillardSaphir.ova"` pour que le script importe l'`.ova` automatiquement.)*

### Option 2 — Déploiement 1-commande sur une VM Ubuntu vierge (VirtualBox ou VPS Cloud)
Sur n'importe quelle Ubuntu vierge (même sans `git`) :
```bash
curl -fsSL https://raw.githubusercontent.com/vezir649-droid/ligue-billard-saphir/migration-ubuntu-pg/scripts/bootstrap_ubuntu.sh | bash
```
Pour une installation **100 % automatique** (restauration des données depuis `data-backup` + Tailscale Funnel HTTPS inclus) :
```bash
curl -fsSL https://raw.githubusercontent.com/vezir649-droid/ligue-billard-saphir/migration-ubuntu-pg/scripts/bootstrap_ubuntu.sh | \
  RESTORE_FROM_GITHUB=1 \
  TAILSCALE_AUTHKEY="tskey-auth-COLLER_VOTRE_CLE" \
  TAILSCALE_MODE="funnel" \
  APP_PUBLIC_URL="https://billard-saphir.<votre-tailnet>.ts.net" \
  bash
```

### Option 3 — Déploiement sur un VPS Cloud Ubuntu (OVH, Hetzner, DigitalOcean, Lightsail, Oracle…)
La **même commande** ci-dessus fonctionne directement sur un VPS Cloud Ubuntu (même connecté en `root`) :
- Lorsque `TAILSCALE_AUTHKEY` est fourni avec `TAILSCALE_MODE="funnel"` ou `"serve"`, `install_ubuntu.sh` lie automatiquement Streamlit à **`127.0.0.1:8501`** et **ferme le port `8501`** dans le pare-feu `ufw` — seul SSH (`22`) reste ouvert et tout le trafic Web passe en **HTTPS via Tailscale**.
- Après vérification de votre accès SSH, activez le pare-feu : `sudo ufw enable`.
- Sur une VM VirtualBox sans Tailscale Serve/Funnel, `BIND_ADDRESS` reste `0.0.0.0` pour l'accès local.

---

## 2. Installation manuelle (alternative)

Sur la VM Ubuntu :

```bash
git clone -b migration-ubuntu-pg https://github.com/vezir649-droid/ligue-billard-saphir.git ~/LigueBillardSaphir
cd ~/LigueBillardSaphir
chmod +x start_saphir_ubuntu.sh scripts/*.sh
./scripts/install_ubuntu.sh
```

Ce script installe et configure automatiquement :
1. `git`, `curl`, `python3-venv`, `postgresql`, `libpq-dev`, `ufw`
2. Fuseau horaire `America/Toronto` + synchronisation NTP
3. Utilisateur PostgreSQL `saphir_user`, base `saphir`, table `public.saphir_files`
4. Environnement virtuel `.venv` et dépendances `requirements.txt`
5. Fichier `.streamlit/secrets.toml` (`chmod 600`)
6. Import initial des données JSON/CSV dans PostgreSQL (`migrate_to_postgres.py`)
7. Dossier `/var/backups/saphir` + planification `systemd` (`saphir-backup.timer` à `03h30` avec `Persistent=true` + rattrapage au démarrage) et hook d'arrêt (`saphir-shutdown-backup.service`)
8. Service `systemd` `saphir-app.service` (redémarrage auto au boot)
9. Règles pare-feu UFW (`22/tcp` et `8501/tcp`)

---

## 3. Configurer `.streamlit/secrets.toml`

Éditez ensuite les secrets locaux :

```bash
nano ~/LigueBillardSaphir/.streamlit/secrets.toml
```

Vérifiez notamment :
- `storage_mode = "postgres_github"` (défaut recommandé : PostgreSQL local + sauvegarde distante GitHub ; alternatives : `"postgres_local"` ou `"github"`).
- `[app].public_url` : l'URL réelle accessible aux joueurs (ex. `http://192.168.1.50:8501` ou votre domaine HTTPS).
- `[postgres]` : identifiants déjà renseignés par `install_ubuntu.sh`.
- `[github]` : un **Fine-Grained PAT** GitHub avec droit `Contents: Read and write` sur `vezir649-droid/ligue-billard-saphir` et `backup_branch = "data-backup"`.
- `[email]` : identifiants SMTP (utilisez d'abord votre propre adresse dans `destinataires` pendant la validation).
- `[admin]` : mot de passe Administrateur.

Puis redémarrez le service :

```bash
sudo systemctl restart saphir-app.service
```

*(Optionnel)* : Pour exposer l'application sur le port 80/443 via Nginx (avec WebSockets Streamlit), utilisez [scripts/nginx-saphir.conf.example](scripts/nginx-saphir.conf.example).

---

## 3 bis. Accès distant sécurisé via Tailscale (VPN maillé, Serve / Funnel HTTPS)

Tailscale permet de relier la VM et d'exposer l'application en **HTTPS sécurisé** (compatible avec Streamlit et les WebSockets) **sans ouvrir de port sur votre routeur**.

### A. Modes disponibles
- **`funnel` (par défaut)** : expose l'application publiquement en HTTPS (`https://<machine>.<tailnet>.ts.net`) pour tous les joueurs (idéal pour les liens d'horaire et d'approbation par courriel). *(Nécessite l'activation de Funnel dans les ACL de votre console Tailscale : `https://login.tailscale.com/admin`.)*
- **`serve`** : expose l'application en HTTPS **uniquement aux appareils connectés à votre tailnet**.
- **`vpn`** : accès direct sur le réseau privé Tailscale (`http://100.x.y.z:8501` ou MagicDNS).

### B. Installer et activer sur la VM Ubuntu
```bash
cd ~/LigueBillardSaphir
./scripts/install_tailscale.sh --mode funnel
```
*(Ou avec une clé d'authentification générée dans **Settings → Keys** sur Tailscale :)*
```bash
./scripts/install_tailscale.sh \
    --auth-key "tskey-auth-COLLER_VOTRE_CLE" \
    --hostname "billard-saphir" \
    --mode funnel
```
Ce script installe `tailscale`, active `tailscaled` au démarrage, connecte la machine, configure `tailscale funnel --bg 8501` (ou `serve` / `vpn`), détecte automatiquement l'URL `https://<machine>.<tailnet>.ts.net` dans `[app].public_url` de `.streamlit/secrets.toml` et redémarre `saphir-app.service`.

### Vérification
```bash
tailscale status
tailscale funnel status   # ou : tailscale serve status
sudo systemctl status tailscaled --no-pager
```

---

## 4. Stratégie de déploiement & rollback

Pour publier une nouvelle version depuis GitHub vers la VM :

```bash
cd ~/LigueBillardSaphir
./scripts/deploy_ubuntu.sh migration-ubuntu-pg
# (ou ./scripts/deploy_ubuntu.sh main après fusion)
```

Ce script garantit un déploiement sûr :
1. Vérifie qu'aucune modification locale non commitée ne bloque le code.
2. Crée une sauvegarde PostgreSQL pré-déploiement dans `/var/backups/saphir/pre-deploy/`.
3. Met à jour le code via `git pull --ff-only`.
4. Met à jour `.venv` si `requirements.txt` a changé.
5. Applique `schema_postgres.sql` de manière idempotente.
6. Exécute `python -m py_compile app.py migrate_to_postgres.py`.
7. Redémarre `saphir-app.service` et vérifie `http://127.0.0.1:8501/_stcore/health` pendant 30 s.
8. **En cas d'échec**, effectue un **rollback automatique** vers le commit précédent et redémarre le service.

---

## 5. Stratégie de sauvegarde (3 niveaux + arrêt/démarrage Windows)

1. **Niveau 1 — Temps réel (dans `app.py`)** :
   - Écriture atomique locale (`os.fsync` + `os.replace`) et enregistrement dans PostgreSQL (`public.saphir_files`).
   - En mode `postgres_github`, sauvegarde asynchrone des fichiers `.json`/`.csv` (sans aucun secret) vers la branche GitHub dédiée **`data-backup`**.
   - **Flush automatique à l'arrêt** (`atexit` + redémarrage Admin) : toute modification encore en file d'attente est immédiatement poussée vers PostgreSQL local avant la fermeture d'`app.py`.
2. **Niveau 2 — Quotidien persistant (`saphir-backup.timer`) & arrêt propre de la VM (`saphir-shutdown-backup.service`)** :
   - **À l'arrêt / redémarrage de la VM** (ex. arrêt de Windows via ACPI `acpipowerbutton`) : `saphir-app.service` s'arrête d'abord (flush `app.py`), puis `saphir-shutdown-backup.service` lance `backup_saphir.sh --shutdown` (dump PostgreSQL local rapide + tentative d'export GitHub `data-backup` bornée à 10 s + `sync` disque) avant l'arrêt de PostgreSQL.
   - **Quotidien à 03h30 avec rattrapage (`Persistent=true`)** : si le PC Windows était éteint la nuit, `saphir-backup.timer` exécute automatiquement `backup_saphir.sh` peu après le démarrage suivant de la VM.
   - `pg_dump` compressé dans `/var/backups/saphir/saphir_YYYY-MM-DD_HHMM.sql.gz` (rétention **30 jours**).
   - Archive mensuelle conservée **12 mois** dans `/var/backups/saphir/monthly/`.
   - Export propre depuis PostgreSQL (`migrate_to_postgres.py --export-dir`, mots de passe SMTP/GitHub/PG retirés) et `git push` vers la branche GitHub **`data-backup`**.
   - Test manuel : `./scripts/backup_saphir.sh`
3. **Niveau 3 — Hors-VM / Reprise après sinistre** :
   - Les données sont répliquées hors de la VM sur GitHub (`data-backup`).
   - Conserver une copie chiffrée de `.streamlit/secrets.toml` dans un gestionnaire de mots de passe.
   - Effectuer un export VirtualBox `.ova` ou un snapshot avant toute mise à jour majeure d'Ubuntu.

### Activer les sauvegardes arrêt/démarrage sur une VM déjà installée

```bash
cd ~/LigueBillardSaphir
./scripts/deploy_ubuntu.sh migration-ubuntu-pg
./scripts/install_systemd_backups.sh
```

Vérification :
```bash
sudo systemctl status saphir-shutdown-backup.service --no-pager
sudo systemctl status saphir-backup.timer --no-pager
systemctl list-timers saphir-backup.timer --no-pager
```

> **Conseil Windows / VirtualBox :** utilisez l'extinction ACPI propre (`VBoxManage controlvm <NomVM> acpipowerbutton`) et laissez un délai d'attente d'au moins **30 à 45 secondes** avant la fermeture de Windows afin qu'Ubuntu termine le dump PostgreSQL et le `sync` disque.

---

## 6. Restauration (reprise après incident)

### Depuis un dump SQL local
```bash
./scripts/restore_saphir.sh --from-sql /var/backups/saphir/saphir_2026-12-20_0330.sql.gz
```

### Depuis GitHub (nouvelle VM ou sinistre)
```bash
./scripts/restore_saphir.sh --from-github data-backup
```
*(Si `data-backup` n'existe pas encore, le script se replie automatiquement sur `main`.)*

---

## 7. Fusion vers `main` après validation sur la VM

Le tag d'archive `archive-supabase-streamlit-cloud` conserve intacte l'ancienne version (Supabase + Streamlit Cloud + SMS).

Une fois vos tests sur la VM validés (connexion PostgreSQL, sauvegarde GitHub `data-backup`, courriels SMTP, redémarrage VM) :

```bash
git checkout main
git merge --no-ff migration-ubuntu-pg
git push origin main
```
