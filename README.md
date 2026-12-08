# 🎱 Ligue de billard Boule en main — Salle Le Saphir

Application web officielle développée avec [Streamlit](https://streamlit.io/) pour la gestion complète de la **Ligue de billard Boule en main (Salle Le Saphir)** : portail d'accueil multi-rôles (**Spectateur**, **Marqueur**, **Administrateur**), navigation sélective haute performance (**5 onglets principaux**), **Horaire officiel de la Saison** en tête de page (avec gestion multi-saisons, mode simulation et optimisation des contraintes L-M-M-J), saisie en direct des feuilles de matchs réguliers (**3 contre 3**) avec sélecteur calendrier de date, **Scanner IA de feuilles de match manuscrites par photo (`gemini-4-hydrogen` + repli multi-modèles Gemini Vision)** avec **viseur Portrait vertical (3:4)** et capture native mobile, **transmission automatique officielle vers le site Saphir (`saphirbillard.com`)**, **détection des doublons & scans partiels**, **Statistiques & Progression sur 14 semaines (Classements & Graphiques linéaires Équipes `/72` et Joueurs `/24`)**, organisation de **tournois officiels** (Simple 1v1 & Double 2v2) avec **Mode Téléviseur / Casting TV auto-actualisé**, **courriels d'approbation en 1 clic**, **Passerelle Sentinelle SMS native Android (`SaphirSMS.apk` v1.1.7) avec Pub/Sub instantané (Supabase Realtime Broadcast)**, **Registre officiel des joueurs (`joueurs.json`)**, **Jukebox 8 genres**, **Administration structurée** et **Persistance Cloud Hybride (Supabase PostgreSQL Prioritaire + GitHub)** optimisée par réveil batch et file *dirty-queue*.

---

## ✨ Fonctionnalités principales de l'application

### 1. 🚪 Portail d'ouverture, Niveaux d'accès & Navigation principale
Dès l'ouverture de l'application, la page d'accueil présente trois modes d'accès distincts ainsi que la documentation officielle :

1. **👁️ Accès Spectateur (affiché en premier — sans mot de passe) :**
   * Accès immédiat en un clic (`👁️ Entrer en mode Spectateur`) en **lecture seule**.
   * Permet de consulter l'horaire officiel de la saison, la feuille de match en direct, les classements et graphiques sur 14 semaines, ainsi que l'arborescence des tournois.
2. **🔒 Accès Marqueur / Éditeur (protégé par mot de passe — par défaut : `saphir2026`) :**
   * Permet de saisir les pointages des 9 manches (3 contre 3), de numériser les feuilles papier par photo IA, d'approuver et d'archiver les feuilles de match, et de créer/gérer les tournois (Simple et Double).
   * **Restriction de sécurité :** le Marqueur n'a **pas** accès au volet `⚙️ Administration`.
3. **🛡️ Accès Administrateur (protégé par mot de passe — par défaut : `admin2026`) :**
   * Donne accès à l'ensemble des fonctions de marqueur ainsi qu'**en exclusivité au volet `⚙️ Administration`** (registre officiel des joueurs, équipes de la saison, matchs passés, rectifications, saison & horaire, sauvegardes, API Saphir, Sentinelle SMS, SMTP et sécurité).
4. **📖 Documentation de l'application (`README.md`) & Impression A4 :**
   * Consultable directement depuis la page d'ouverture sans connexion requise.
   * Inclut un bouton **« 🖨️ Préparer et lancer l'impression de la documentation »** (mise en page A4 automatique) et un bouton **« ⬇️ Télécharger README.md »**.
5. **⚡ Barre de navigation sélective (5 onglets principaux) :**
   * Seul l'onglet actif est rendu côté serveur (aucun rendu caché superflu), accélérant considérablement l'affichage sur mobile et ordinateur :
     1. **`📅 Horaire de la Saison`** *(affiché en premier sur la page principale)*
     2. **`🎱 Feuille de match & Consultation`**
     3. **`📈 Statistiques & Progression`**
     4. **`🏆 Tournois`**
     5. **`⚙️ Administration`** *(visible uniquement en mode Administrateur)*

---

### 2. 📅 Horaire officiel de la Saison & Registre des Joueurs
* **Vue principale dédiée en tête d'application (`📅 Horaire de la Saison`) :**
  * Affiche les dates de début et de fin prévues de la saison ainsi que le tableau complet des 14 semaines (`Match 1 (Lundi)` à `Match 4 (Jeudi)`, plus colonne `Semaine vacante` si le nombre d'équipes est impair).
  * **Mise en évidence automatique :** la **semaine courante** est soulignée avec badge `En cours`, le **match programmé aujourd'hui** (ou le prochain match au calendrier) est mis en avant en haut de page avec badge `Aujourd'hui`, et toute équipe exemptée (`Semaine vacante / BYE`) est clairement identifiée.
* **Registre officiel des joueurs (`joueurs.json`) & Contraintes (`⚙️ Administration → 👥 Joueurs & Contraintes`) :**
  * Fiche complète par joueur : **Nom complet**, **Téléphone**, **Courriel**, statut **Actif / Inactif**, statut **Capitaine 👑**, **Équipe assignée**, **disponibilités par jour (`Lundi`, `Mardi`, `Mercredi`, `Jeudi`)** et **notes/contraintes spécifiques**.
  * Synchronisation automatique et immédiate avec `equipes-saphir.csv`, `config_saison.json`, `joueurs_sms.json` et toutes les listes déroulantes de l'application sans affecter l'historique passé.
* **Composition des équipes & Disponibilités (`⚙️ Administration → 🛡️ Équipes de la saison`) :**
  * Éditeur interactif de `equipes-saphir.csv` calculant automatiquement les **jours possibles** de chaque équipe selon les contraintes L-M-M-J de ses 3 joueurs réguliers.
  * Ajout rapide d'équipe, import/export CSV et synchronisation instantanée avec le registre des joueurs.
* **Générateur d'horaire, Équilibrage & Mode Simulation (`⚙️ Administration → 🔧 Avancé → 🗓️ Saison`) :**
  * **Vérification des prérequis de saison :** date de début (Lundi de la Semaine 1), nombre de joueurs actifs, équipes valides et contraintes enregistrées.
  * **Optimisation des contraintes L-M-M-J :** placement intelligent des matchs pour minimiser strictement les absences de joueurs en cas de conflits de disponibilité.
  * **Gestion des nombres impairs d'équipes :** génération automatique de semaines vacantes (`BYE`) réparties équitablement afin que toutes les équipes jouent exactement le même nombre de matchs.
  * **🧪 Mode Simulation sans impact :** permet de générer et prévisualiser un horaire complet sans modifier `horaire_saphir.json` ni les scores en cours, avec possibilité de l'enregistrer séparément sous `horaire_saison_X.json`.
  * **Bibliothèque multi-saisons :** consultation, prévisualisation et chargement de l'horaire d'une saison spécifique (`horaire_saison_1.json`, `horaire_saison_4.json`, etc.).

---

### 3. 📷 Scanner Intelligent de Feuilles de Match (IA Multimodale Gemini Vision)
L'application intègre un module de vision par IA basé sur **Google Gemini API**, capable de lire, corréler et retranscrire automatiquement des feuilles de match papier manuscrites :

* **Moteurs IA actifs et résilience multi-modèles :**
  * Utilisation prioritaire du modèle **`gemini-4-hydrogen`** (avec double tentative automatique en cas d'erreur transitoire `503` / `429`), puis repli automatique sur **`gemini-flash-lite-latest`**, **`gemini-3-flash-preview`** et **`gemini-flash-latest`**.
  * Compression haute netteté en mémoire vive par Pillow (PIL), `thinkingBudget: 512` (si modèle `2.5-flash` sollicité) et timeout rapide de 30 secondes par essai.
* **3 modes d'acquisition optimisés pour mobile, tablette et PC :**
  1. **`📸 Prendre une photo (Caméra directe)` :**
     * **Viseur Portrait vertical (`3:4`) par défaut** agrandi jusqu'à `82vh` (`850px` max) avec cadrage `Vue entière` (`object-fit: contain`) et bascule instantanée **`📱 Format : Portrait vertical (3:4)` ↔ `💻 Format : Paysage (16:9)`**.
     * **3 déclencheurs ergonomiques :** tap direct sur l'image vidéo, bouton `📸 PRENDRE LA PHOTO` au-dessus du viseur et gros bouton vert en dessous.
     * **Contrôles matériels en direct :** bascule Caméra Arrière / Avant, **zoom numérique (`1x`, `1.25x`, `1.5x`, `2x`)** et **torche LED (`🔦 Lampe`)**.
  2. **`📂 Télécharger / Choisir une image (Galerie, Fichiers, PC)` :** importation directe `JPG`, `PNG`, `WebP`, `HEIC`.
  3. **`📱 Appareil photo natif (Capture avec flash)` :** configuration dynamique des attributs HTML (`capture="environment"`, `accept="image/*"`) par `MutationObserver` assurant l'ouverture directe de l'appareil photo natif du téléphone et la récupération fiable de la photo (sans affecter le mode Galerie).
* **Retouche rapide après capture (en 1 clic) :**
  * Rotation **↺ 90° Gauche**, **↻ 90° Droite**, **↕️ 180°** et **✨ Netteté & Contraste Auto**.
* **Extraction exhaustive, Corrélation par cédule & Date réelle :**
  * **Déduction selon les équipes cédulées :** le prompt IA reçoit la liste officielle des 8 équipes et de leurs 3 joueurs réguliers afin d'identifier et déduire automatiquement les joueurs exacts même si les noms manuscrits sont abrégés ou peu lisibles.
  * **Date réelle de la feuille :** extraction stricte de la date manuscrite inscrite sur la feuille de match (et non la date du jour du scan) pour le classement chronologique dans l'historique.
  * **Alignement sur les 9 manches :** réconciliation de l'ordre des duels, calcul du total individuel (`/24`), du bilan `V-D` et du score d'équipe (`/72`).
  * **Interface focalisée :** masquage automatique du formulaire de saisie en direct pendant la numérisation pour une validation simplifiée.
* **Vérification automatique de l'historique, Scans partiels & Diagnostic :**
  * **🛑 Détection des doublons (équipe + date du match) :** si la rencontre existe déjà dans `historique_matchs.json` (y compris à la même date), les boutons d'injection et d'archivage direct sont verrouillés avec lien direct vers `⚙️ Administration → ✏️ Rectifications`.
  * **⏳ Scans partiels (match en cours) :** affiche les manches déjà jouées vs à venir, bloque l'archivage prématuré et permet **`📥 Injecter dans la saisie en direct`**.
  * **🔍 Diagnostic d'incertitudes :** signale les chiffres manuscrits ambigus, les écarts arithmétiques avec les totaux inscrits, les manches sans gagnant à 8 points et les joueurs remplaçants hors liste officielle.
* **Mini-éditeur, Feuille HTML A4, Courriel SMTP & Deux modes d'action :**
  * **✏️ Mini-éditeur intégré** pour corriger date, équipes, alignement ou scores `M1`–`M9` avant validation, avec tableaux HTML natifs 100 % compatibles Android / iOS.
  * **Feuille officielle HTML A4** générée automatiquement et envoyée par **courriel SMTP** aux administrateurs (avec photo originale et feuille HTML en pièces jointes, protégée contre les doublons par empreinte SHA-1).
  * **`📥 Injecter dans la saisie du match en direct`** (synchronise aussi le sélecteur calendrier de date) ou **`💾 Archiver directement dans l'historique officiel`** (sauvegarde locale + Cloud Supabase/GitHub + courriel SMTP + **transmission HTTP POST vers `https://saphirbillard.com/`**).

---

### 4. 📝 Feuille de Match Officielle (3 contre 3 — Jeu au 8) & Ergonomie Mobile
* **Bandeau « Sticky Live Scoreboard » épinglé en haut lors du défilement :**
  * Affichage permanent en temps réel du score global (**Équipe Receveuse vs Équipe Visiteuse**), de l'écart en cours et de la progression (`X / 9 manches complétées`).
* **📅 Sélecteur calendrier de la date du match :**
  * Champ `📅 Date du match` (`DD/MM/YYYY`, initialisé à la date du jour par défaut), synchronisé automatiquement lors de la restauration d'une sauvegarde ou de l'injection d'un scan IA.
* **📱 Choix rapide des matchs de la semaine & Alignement automatisé (`J1`, `J2`, `J3`) :**
  * **Sélecteur 1-clic des rencontres programmées de la semaine** pour charger instantanément les 2 équipes et leurs 6 joueurs.
  * **Alignement épuré et sans doublon :** la sélection de `Joueur 1` et `Joueur 2` est limitée aux joueurs actifs de l'équipe concernée, et **`Joueur 3` est déduit automatiquement** à partir du troisième joueur de l'équipe.
* **⚡ Barre de contrôle ergonomique & Saisie éclair des 9 manches (en fragment isolé) :**
  * **Filtre par Ronde :** `📋 Toutes (1-9)` | `1️⃣ Ronde 1 (M1-M3)` | `2️⃣ Ronde 2 (M4-M6)` | `3️⃣ Ronde 3 (M7-M9)` | `⏳ À jouer`.
  * **Logique « ⚡ Auto-8 intelligent » (activée par défaut) :** dès la saisie du score du perdant (`1` à `7`), l'adversaire reçoit automatiquement **`8 points`**.
  * **Boutons tactiles rapides 1-clic (`🏆 8 pts — Joueur`)** et option **« 🔽 Replier terminées »**.
  * **Ergonomie tactile sans clavier parasite :** prévention de l'ouverture automatique du clavier virtuel mobile sur les menus déroulants (`selectbox`) et sélecteurs de date/heure.
* **Rotation optimisée & Pointage souple :**
  * Ordre officiel des 9 duels garantissant qu'**aucun joueur ne dispute deux manches consécutives**.
  * Saisie libre de `0` à `8` points par joueur ; totaux affichés dans la liste des résultats toujours synchronisés avec la somme réelle des 9 manches ; historique filtré sur la saison courante.
* **Approbation, Impression A4 & 🌐 Transmission officielle Saphir (`saphirbillard.com`) :**
  * Double approbation officielle et génération paresseuse (*lazy*) de la feuille A4 une page.
  * Transmission automatique optionnelle (activée par défaut) par requête `POST` vers `https://saphirbillard.com/index.php?eID=billardImport` avec en-tête `X-API-Key`, saison (`saison`) et semaine (`semaine`) calculées automatiquement.

---

### 5. 📋 Paramètres du Match & 🎵 Jukebox (Barre latérale permanente)
La barre latérale permanente **« 📋 Paramètres du Match »** regroupe :

* **🎵 Jukebox — Musique d'ambiance gratuite (8 genres, sans interruption entre onglets) :**
  * Lecteur audio HTML5 autonome intégré en haut de la barre latérale avec sélection de genre, changement de station (`⏭️ Autre station`), contrôle **▶️ Démarrer / ⏹️ Arrêter**, **🔊 Volume (0–100 %)** et mode **🔇 Muet**.
  * **8 ambiances musicales (stations gratuites sans publicité) :**
    1. 🎸 **Rock Classique & Blues** (*Radio Paradise Rock*, *Classic Mix*, *FIP Rock*)
    2. 🕺 **Hits Rétro 70s / 80s / 90s** (*Underground 80s*, *Left Coast 70s*, *FIP Groove*)
    3. 🎷 **Jazz, Blues & Lounge** (*Secret Agent Lounge*, *FIP Jazz*, *Illinois Street Lounge*)
    4. 🎧 **Lo-Fi & Chill Beats** (*Groove Salad Chill*, *Mellow Mix*, *FIP Chill*)
    5. 🤠 **Country & Rock Sudiste** (*Boot Liquor Country*, *Folk Forward*, *Americana Rock*)
    6. ⚡ **Pop / Dance / Groove** (*PopTron Electropop*, *Lush Vocals & Groove*, *FIP Electro*)
    7. 🌌 **New Age & Détente** (*Radio Art — New Age*, *1st Greek New Age Radio*, *Spa 105 — New Age & Détente*, *Radio Art — Vocal New Age*)
    8. ⛪ **Chants Grégoriens & Sacrés** (*Radio Art — Gregorian Chants*, *YourClassical — Choral & Sacré*, *Radio Art — Choral Works*)
* **Sélection des équipes (`🔵 Équipe Receveuse 🏠` & `🟠 Équipe Visiteuse 🚗`) & Alignement (`J1`, `J2`, `J3`) :**
  * Chargement depuis `equipes-saphir.csv` filtré selon les joueurs actifs du registre `joueurs.json` (plus option *Autre / Personnalisée*).
  * Choix de `J1` et `J2` parmi les joueurs de l'équipe avec **déduction automatique de `Joueur 3`**.
* **Gestion des présences (`Présent / Absent`) & calcul automatique du score forfaitaire :**
  * Lorsque `Présent` est désactivé, saisie de la **moyenne officielle** (ratio décimal ex. `0.625` ou pourcentage ex. `62.5`) et calcul automatique :
    $$\text{Score absent} = \min\left(7,\ \text{arrondi}\left(\frac{\text{moyenne} \times 24}{3}\right)\right)$$
  * Un seul absent : l'absent reçoit son score forfaitaire (max 7) et son adversaire reçoit **8 points**. Double forfait : chacun reçoit le score de sa propre moyenne.
* **Sécurité de saisie & Session :**
  * **🔄 Restaurer saisie** (`sauvegarde_saisie_secours.json`), **🗑️ Nouveau match & ↩️ Annuler effacement** (`sauvegarde_annulee_secours.json`) et **🚪 Déconnexion / Accueil** (sauvegarde automatique et libération du verrou exclusif).

---

### 6. 🏆 Module de Tournois Officiels (Simple 1v1 & Double 2v2) & Mode Téléviseur
* **Deux catégories totalement indépendantes :**
  * **👤 Tournoi en Simple (1 contre 1)** et **👥 Tournoi en Double / Équipes (2 contre 2)**.
  * L'ordre des onglets (*Tournoi Simple*, *Tournoi Double*, *Créer un nouveau tournoi*, *Historique*) demeure fixe et chaque mode est isolé à l'écriture disque comme dans le Cloud.
  * **Affichage automatique du tournoi actif** dès l'accès à l'onglet Tournois et **saisie des scores ordonnée selon l'horaire** avec bascule automatique vers le bracket correspondant et saisie sans clavier mobile intempestif.
* **Formules prises en charge (jusqu'à 32 participants, avec équilibrage automatique pour 18, 20, 22 et 24 joueurs) :**
  1. **⚡ Élimination directe :** Préliminaires en *2 de 3* et Finale en *3 de 5*. Tous les joueurs disputent le 1er tour pour 18–24 participants, suivi d'un tour d'équilibrage vers les Quarts de finale (4 matchs).
  2. **🛡️ Double élimination (*Winner & Loser Bracket*) :** *2 de 3* avec repêchage obligatoire contre un adversaire réel (jamais contre un passe-droit), **règle stricte Anti-Rematch** dans le Loser Bracket et Grande Finale *3 de 5*.
  3. **🔄 Championnat Round-Robin.**
* **📺 Mode Téléviseur / Casting TV (16:9 Plein écran & Auto-actualisation) :**
  * Bouton **`📺 Mode TV`** ouvrant un nouvel onglet prêt pour Chromecast / Google Cast / HDMI (`?view=tv&mode=simple` ou `?view=tv&mode=double`).
  * Thème sombre « Dark Stadium », bandeau des tables en cours, rafraîchissement automatique toutes les **20 secondes** (`@st.fragment(run_every=20)`), horloge en direct, bouton `⛶ Plein écran` et bascule Simple/Double.
* **📧 Courriels officiels de tournoi & Approbation en 1 clic :**
  * **Demande d'approbation en 1 clic (`1er admin → joueurs inscrits`) :** génère un lien sécurisé par jeton envoyé au premier administrateur avec **aperçu complet du message** tel qu'il sera reçu, mise en page mobile en cartes mettant en évidence **l'heure du match** (tri chronologique) ; un clic sur le lien approuve et déclenche l'envoi aux joueurs inscrits.
  * **Courriel de lancement & horaire :** inclut le tableau horaire des joueurs actifs (ou des 2 premières rondes), l'arborescence HTML complète en pièce jointe, et notifie automatiquement les administrateurs dès la validation de la finale (`vainqueur_final`, `finaliste` et `historique_tournois.json` en pièce jointe).
* **📲 Convocations SMS automatiques & Contrôle administratif :**
  * **Désactivé par défaut au lancement** du tournoi ; expédition immédiate aux tables dès l'activation, **veille automatique H-30 min** toutes les 30 secondes (`@st.fragment(run_every="30s")`), bouton dédié pour convoquer les **joueurs en attente**, et avis immédiat lors d'une modification d'horaire ou de table (`⏰ TOURNOI_HORAIRE` avec décalage en cascade optionnel).
  * **Respect strict des restrictions SMS de l'administration :** vérifie le statut global `sms_actif`, le consentement SMS coché et le statut actif du joueur dans `joueurs_sms.json` avant tout envoi.
  * Format ultra-concis GSM 7-bit mono-segment (< 150 car.) et badge dynamique `📱 Convoqué`.
* **🔒 Validation séquentielle, ✏️ Reprise / Correction, 📂 Récupération & 🏁 Clôture :**
  * Rondes suivantes verrouillées tant que la ronde précédente n'est pas entièrement validée.
  * Popover **`✏️ Reprendre / Corriger`** sur tout match terminé (correction de score avec répercussion en cascade ou dévalidation avec protection anti-corruption).
  * Option **`⚡ Reprendre un tournoi en cours`** accessible sur grille vide, dans la barre d'actions, lors de la création et dans l'historique.
  * Affichage instantané du podium doré après la finale avec boutons `✏️ Reprendre / Corriger la finale`, `🏁 Clôturer & Libérer la grille`, ou `❌ Annulation complète` (sans persistance de statut actif).

---

### 7. 👁️ Mode Spectateur & Gestion de la Main (Verrouillage multi-utilisateurs)
* **Accès Spectateur sans mot de passe :** consultation en direct des scores de la feuille de match, de l'horaire, des classements et des tournois avec rafraîchissement automatique configurable.
* **Contrôle exclusif du Marqueur / Administrateur :** un seul éditeur détient la main active à la fois (`session_lock.json`) avec boutons **`🔓 Céder la main`** (sauvegarde automatique préalable) et **`⚡ Prendre la main`** (rechargement automatique depuis le disque).

---

### 8. 📈 Statistiques & Progression (Classements & Graphiques sur 14 Semaines)
Le tableau de bord **`📈 Statistiques & Progression`** (calculé sur les matchs de la saison courante) propose une vue claire et rapide en deux grands volets :

* **🏆 1. Classement des Équipes & Graphique 14 Semaines (Max 72 pts / semaine) :**
  * Tableau de classement avec médailles (`🥇`, `🥈`, `🥉`) affichant **les noms des joueurs sous le nom de chaque équipe**, les semaines jouées, victoires, défaites et total de points.
  * Tri au choix par **`Nb de points`** ou **`Nb de victoires`**.
  * **Graphique linéaire Altair sur 14 semaines (`Sem 1` à `Sem 14`) :** axe Y classé par nom d'équipe, courbe de progression hebdomadaire (`/72` pts) et info-bulles détaillant adversaire, résultat et date.
* **👤 2. Classement des Joueurs & Graphique 14 Semaines (Max 24 pts / match) :**
  * **Filtres combinables :** par **équipe** (`Toutes les équipes` ou équipe spécifique) et par **nombre de matchs joués** (`Tous les matchs`, `X matchs`, etc.).
  * **5 modes de tri :**
    1. **`Matchs joués vs Moyenne`** *(par défaut — classe par volume de matchs disputés puis par moyenne individuelle)*
    2. **`Moyenne globale`**
    3. **`Total de points`**
    4. **`Nb de victoires`**
    5. **`Nb de matchs joués`**
  * **2 modes de présentation :** `📋 Tableau complet` ou `🎯 Regrouper par nb de matchs` (affiche des groupes distincts par nombre de matchs joués, classés par moyenne).
  * **Graphique linéaire Altair sur 14 semaines (`Sem 1` à `Sem 14`) :** axe Y par joueur et équipe, points par soirée (`/24` pts) et info-bulles avec bilan de manches (`V - D`) et date.

---

### 9. ⚙️ Espace Administration, API Saphir, Sentinelle SMS & Cloud Hybride
Le volet **`⚙️ Administration`** (réservé exclusivement au rôle **`🛡️ Administrateur`**) est structuré en **5 onglets principaux**, dont **`🔧 Avancé`** qui regroupe 6 sous-onglets spécialisés :

* **Onglets de premier niveau (`⚙️ Administration`) :**
  * **👥 Joueurs & Contraintes :** gestion complète du registre `joueurs.json` (ajout, activation/désactivation, capitaine, téléphone, courriel, disponibilités L-M-M-J et éditeur tabulaire).
  * **🛡️ Équipes de la saison :** éditeur interactif de `equipes-saphir.csv` avec calcul automatique des disponibilités, ajout rapide et import/export CSV.
  * **📝 Match passé :** enregistrement rétroactif d'une rencontre par **Scanner IA (photo/image)** ou par **formulaire manuel** avec date/heure et rotation officielle.
  * **✏️ Rectifications :** correction ciblée des scores, présences ou alignements d'un match archivé (avec motif officiel et régénération HTML) ou suppression sécurisée avec sauvegarde `.bak` horodatée.
  * **🔧 Avancé :** regroupe les 6 modules techniques ci-dessous :
    * **🗓️ Saison :** prérequis de saison, date de début & recalcul des dates, génération/simulation d'horaire, bibliothèque multi-saisons, éditeur manuel d'horaire, et bouton **`🚨 Archiver et démarrer la nouvelle saison`** (archive vers `historique_matchs_saison_X.json` avant remise à zéro).
    * **💾 Sauvegardes :** allègement 100 % JSON pur (`historique_matchs.json` sans HTML verbeux ni base64), téléchargement et envoi du bilan complet des matchs et tournois par courriel SMTP.
    * **🌐 Test POST Saphir :** interconnexion et banc d'essai avec `POST https://saphirbillard.com/index.php?eID=billardImport` (en-têtes `Content-Type: application/json` et `X-API-Key`).
    * **📲 Sentinelle SMS :** gestion des contacts et consentements dans `joueurs_sms.json` (activation/désactivation globale en 1 clic + contrôle individuel), interrupteur global `sms_actif` (`config_sms.json` avec diffusion WebSocket `CONFIG_SMS`), banc d'essai Pub/Sub (`TEST_SMS`, `NOUVEAU_MATCH`, `TOURNOI_CONVOCATION`, `TOURNOI_HORAIRE`, `CHECK_NOW`, `PERSONNALISE`), consultation en direct de `journal_sentinelle.txt`, lien APK Android et générateur Termux (`saphir_sms_poller.py`).
    * **📧 SMTP :** configuration TLS port 587 / SSL port 465 avec repli automatique, nettoyage des mots de passe d'application Gmail et test d'envoi.
    * **🔑 Sécurité :** modification des mots de passe Marqueur/Administrateur (SHA-256 dans `config_auth.json`), clé API **Google Gemini**, identifiants Supabase et sélection du mode de persistance Cloud.

* **📲 Passerelle Sentinelle SMS native Android (`SaphirSMS.apk` v1.1.7 — versionCode 15) :**
  * Architecture Pub/Sub temps réel via WebSocket OkHttp sur le canal `realtime:saphir_sms` (réaction < 1 seconde).
  * Verrou atomique anti-doublon (`AtomicBoolean`), normalisation et découpage optimisé **GSM 7-bit mono-segment** (jusqu'à 160 caractères), suivi d'expédition modem via `PendingIntent` avec repli indicatif `+1`, téléversement en direct de `journal_sentinelle.txt`, service permanent Android 14 (*Foreground Service* + WakeLock + démarrage au boot) et compilation continue par GitHub Actions (`.github/workflows/build-apk.yml`).

* **🚀 Persistance Cloud Hybride (Supabase PostgreSQL Prioritaire + GitHub) & Performances :**
  * **Table relationnelle `public.saphir_files` :** stockage atomique Upsert de tous les fichiers vitaux de la ligue (`historique_matchs.json`, `historique_tournois.json`, `tournois_data.json`, `sauvegarde_saisie_secours.json`, `sauvegarde_annulee_secours.json`, `equipes-saphir.csv`, `joueurs_stats.csv`, `horaire_saphir.json`, `config_email.json`, `config_admin.json`, `config_saison.json`, `joueurs.json`, `joueurs_sms.json`, `config_sms.json`, `commandes_sms.json`, ainsi que les archives/horaires par saison et `journal_sentinelle.txt`).
  * **3 modes au choix :** *Mode 1 — Supabase prioritaire* (zéro commit Git pendant les matchs), *Mode 2 — Hybride (Supabase + Backup GitHub)*, *Mode 3 — GitHub classique*.
  * **Optimisations de performance (Phases 1 à 3) :**
    * **Réveil batch en une seule requête REST** (`telecharger_tous_fichiers_supabase`) avec fusion intelligente anti-écrasement (`receveur + visiteur + date`).
    * **File d'attente `dirty-queue` & cache SHA-1** pour ne synchroniser que les fichiers réellement modifiés, écritures atomiques locales, cache de configuration (`mtime` / `st.cache_data`) et régulation de fréquence du verrou (`lock throttle`).
    * **Keep-Alive Supabase :** requête quotidienne légère `GET` sur `/rest/v1/saphir_files?select=filename&limit=1` (via `cron-job.org`) pour éviter la mise en pause après 7 jours d'inactivité.

---

## 📦 Installation et démarrage local

### 1. Prérequis
* Python 3.10 ou supérieur (environnement GitHub Codespaces préconfiguré via `.devcontainer/devcontainer.json` avec Python 3.11 et lancement automatique de `streamlit run app.py`).

### 2. Installation des dépendances
```bash
pip install -r requirements.txt
```

### 3. Lancement de l'application
```bash
streamlit run app.py
```

L'application est alors accessible dans votre navigateur à l'adresse `http://localhost:8501`.

### 4. Configuration des secrets Streamlit (Local & Streamlit Cloud)
Créez un fichier `.streamlit/secrets.toml` (ou renseignez les variables dans le panneau **Settings → Secrets** sur Streamlit Cloud) :
```toml
# Base de données Cloud Supabase PostgreSQL (Recommandé en production)
[supabase]
url = "https://votre-projet.supabase.co"
key = "votre_cle_supabase_anon_ou_service_role"
mode = "supabase"   # "supabase" (Mode 1), "supabase_github" (Mode 2), ou "github" (Mode 3)

# Synchronisation miroir GitHub (Mode 2 et 3)
[github]
token = "ghp_votre_jeton_personnel_github"
repo = "vezir649-droid/ligue-billard-saphir"
branch = "main"

# Intelligence Artificielle (Scanner photo Gemini Vision)
[gemini]
api_key = "AIzaSy_votre_cle_gemini_vision"

# Administration & Mots de passe
[admin]
mot_de_passe = "saphir2026"
mot_de_passe_admin = "admin2026"

# Notifications SMTP (optionnel)
[email]
smtp_expediteur = "votre_adresse@gmail.com"
smtp_mdp = "votre_mot_de_passe_application"
smtp_serveur = "smtp.gmail.com"
smtp_port = 587
smtp_ssl = false
```

---

## 🗂️ Structure des fichiers principaux

| Fichier / Ressource | Rôle |
| :--- | :--- |
| `app.py` | Code source principal de l'application Streamlit (Horaire, Feuille de match, Scanner IA, Tournois, Stats 14 semaines, Admin, Mode TV, Moteur Cloud Hybride) |
| `README.md` | Documentation officielle complète (affichée et imprimable au format A4 depuis la page d'ouverture) |
| `requirements.txt` | Dépendances Python (`streamlit>=1.30.0`, `Pillow>=10.0.0`, `pandas>=2.0.0`) |
| `SaphirSMS.apk` | Paquet binaire Android APK prêt à installer (v1.1.7 — versionCode 15) de la passerelle Sentinelle SMS |
| `android-saphir-sms/` | Code source complet du projet Android natif Saphir SMS v1.1.7 (verrou atomique, WebSocket Pub/Sub temps réel, service FGS Android 14) |
| `.github/workflows/build-apk.yml` | Workflow GitHub Actions compilant automatiquement `SaphirSMS.apk` (Java 17, Gradle 8.5, Android SDK) |
| `.devcontainer/devcontainer.json` | Configuration GitHub Codespaces (Python 3.11, installation des dépendances et démarrage automatique de `app.py`) |
| `public.saphir_files` | Table relationnelle PostgreSQL hébergée sur Supabase stockant en temps réel les fichiers de données et configurations de la ligue |
| `.streamlit/secrets.toml` | Stockage sécurisé des clés d'accès (Supabase, GitHub, Gemini Vision, SMTP et Admin) |
| `joueurs.json` | Registre officiel des joueurs (coordonnées, statut actif/inactif, capitaine, équipe, disponibilités L-M-M-J et contraintes) |
| `config_saison.json` | Configuration de la saison active (date de début, nombre de semaines, joueurs inscrits, équipes et contraintes) |
| `equipes-saphir.csv` | Liste officielle des équipes (`Alpha` à `Hotel`) et de leurs 3 joueurs réguliers (synchronisée Cloud) |
| `joueurs_stats.csv` | Statistiques de référence et moyennes officielles des joueurs utilisées pour les forfaits d'absence |
| `horaire_saphir.json` | Calendrier officiel actif de la saison régulière (complété par les fichiers archivés/simulés `horaire_saison_X.json`) |
| `historique_matchs.json` | Base de données allégée (100 % JSON pur) des feuilles 3v3 validées de la saison en cours (archivée par saison dans `historique_matchs_saison_X.json`) |
| `historique_tournois.json` | Historique officiel complet des tournois Simples & Doubles (synchronisé Cloud) |
| `tournois_data.json` | État en temps réel des tournois actifs et jetons d'approbation courriel (synchronisé Cloud) |
| `sauvegarde_saisie_secours.json` | Sauvegarde temps réel de la feuille de match 3v3 en cours de saisie (synchronisée Cloud) |
| `sauvegarde_annulee_secours.json` | Corbeille de secours permettant d'annuler un « Nouveau match » |
| `session_lock.json` | Verrouillage multi-utilisateurs de la main active (Marqueur / Administrateur) |
| `joueurs_sms.json` | Répertoire des contacts cellulaires et consentements SMS des membres de la ligue (synchronisé Cloud) |
| `config_sms.json` | Configuration et statut d'activation du service SMS de la ligue (`sms_actif`, synchronisé Cloud) |
| `commandes_sms.json` | File d'attente et historique des commandes d'envoi SMS de résultats, convocations et tests (synchronisé Cloud) |
| `config_auth.json` | Empreintes SHA-256 des mots de passe Marqueur et Administrateur |
| `config_email.json` | Paramètres SMTP pour l'envoi automatique des rapports, feuilles scannées, approbations et sauvegardes (synchronisé Cloud) |
| `config_admin.json` | Configuration administrative locale de la persistance Cloud (Supabase / GitHub) et clé Gemini |
| `GEMINI.md` | Règles du projet (synchronisation GitHub systématique après vérification des modifications) |

---

## 📄 Licence
Projet développé pour la **Ligue de billard Boule en main — Salle Le Saphir**. Libre d'utilisation et d'adaptation (Licence MIT).
