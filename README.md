# 🎱 Ligue de billard Boule en main — Salle Le Saphir

Application web officielle développée avec [Streamlit](https://streamlit.io/) pour la gestion complète de la **Ligue de billard Boule en main (Salle Le Saphir)** : **Site classique Saphir intégré au démarrage** (reproduction visuelle fidèle de `saphirbillard.com` 100 % autonome avec 25 portraits de joueurs et PDF de règlements locaux), portail moderne à deux profils (**Spectateur** et **Administrateur**), thème visuel Saphir compatible Clair/Sombre avec écussons d'équipes locaux, navigation sélective haute performance (**5 onglets principaux**), **Horaire officiel de la Saison** (gestion multi-saisons, mode simulation, optimisation des contraintes L-M-M-J et détection exacte de la semaine courante selon la date du jour), **création d'équipes équilibrées (`stats-anterieurs.pdf`) & repêchage par les capitaines**, saisie en direct des feuilles de matchs réguliers (**3 contre 3**) avec **Scanner IA Gemini Vision** (viseur Portrait 3:4 et capture native mobile), **Statistiques & Progression sur 14 semaines**, organisation de **tournois officiels** (Simple 1v1 & Double 2v2, **Mode Téléviseur / Casting TV** et convocations/approbations SMTP), **Jukebox 8 genres**, **Administration réorganisée en 5 pôles sans redondance** incluant un **centre unifié de Sauvegardes & Restaurations globales (PostgreSQL, GitHub `data-backup` et archive complète `.zip`)**, et **hébergement autonome sur VM Ubuntu / VPS**.

---

## ✨ Fonctionnalités principales de l'application

### 1. 🌐 Site classique Saphir (Démarrage par défaut), Portail d'ouverture & Navigation
Par défaut, l'ouverture de l'application bascule **immédiatement sur le Site classique** (100 % Streamlit, sans dépendance externe) :

1. **🌐 Site classique (style `saphirbillard.com` — démarrage par défaut ou `?view=site`) :**
   * Reproduit fidèlement l'esthétique du site officiel : barre de navigation `#menu` sombre (`#333333`) avec filet sarcelle (`#0097A7`), bannière photo pleine largeur (`static/saphir/billardv2.jpg`), titre principal à double filet et tableaux `.tx-billard` (`#E0F7FA` / `#B2EBF2`).
   * **5 pages alimentées en direct par les données locales / PostgreSQL d'`app.py` :**
     * **Accueil** : texte de présentation personnalisable et grille 2×2 des 4 cartes photos cliquables.
     * **Classement des joueurs** + **Fiche individuelle** : classement issu des matchs enregistrés pour la saison active (les moyennes sont remises à **`0.000`** au début de chaque nouvelle saison jusqu'au premier match disputé), fiches individuelles avec **portraits locaux** (`static/saphir/joueurs/`), ruban actif/inactif, filigrane d'écusson, graphique de progression, matchs à l'horaire, coéquipiers affiliés et **bouton `🖨️ Imprimer` (A4)** en bas de page.
     * **Classement par équipe** : écussons officiels, liste des membres, points cumulés et **bouton `🖨️ Imprimer` (A4)**.
     * **Horaire** : affichage compact (**maximum 2 lignes par semaine** : date + `Receveur vs Visiteur` sur une ligne) et **bouton `🖨️ Imprimer` (A4)**.
     * **Communiqués** : annonces de la ligue, liens WPA et lien local vers le **PDF du règlement** (`static/documents/reglements_jeu_8_billard.pdf`).
   * **Basculements discrets dans la barre `#menu` (en haut à droite) :**
     * **Icône officielle du nouveau site** (`?view=spectateur`) : ouvre directement le nouveau site en **mode Spectateur** (sans mot de passe).
     * **Icône discrète `⚙️`** : ouvre un popover de connexion Administrateur (ou bascule immédiatement sur `⚙️ Administration` si déjà authentifié).
     * **Bouton `← Écran d'ouverture`** (en pied de page, ou `?view=accueil`) : affiche le portail complet d'ouverture.
2. **🚪 Écran d'ouverture complet (`?view=accueil`) :**
   * **🌐 Ouvrir le site classique** (`?view=site`)
   * **👁️ Accès Spectateur (sans mot de passe)** + **`📺 Mode Téléviseur (Direct)`** (`?view=tv`)
   * **🛡️ Accès Administrateur** (protégé par mot de passe — par défaut : `admin2026`)
   * **📖 Documentation de l'application (`README.md`) & Impression A4** (consultable et téléchargeable sans connexion)
3. **⚡ Barre de navigation sélective du nouveau site (5 onglets principaux) :**
   * Seul l'onglet actif est rendu côté serveur (aucun rendu caché superflu), accélérant l'affichage sur mobile et ordinateur :
     1. **`📅 Horaire de la Saison`** *(affiché en premier sur la page principale)*
     2. **`🎱 Feuille de match & Consultation`**
     3. **`📈 Statistiques & Progression`**
     4. **`🏆 Tournois`**
     5. **`⚙️ Administration`** *(visible uniquement en mode Administrateur, avec bouton **`🌐 Voir le site classique`** en haut à droite)*

---

### 2. 🎨 Thème Saphir, Mode Clair/Sombre & Logos d'équipes synchronisés
* **Identité visuelle « Ligue Saphir » (`#0097A7`, `#006064`, `#E0F7FA`, `#263238`) :**
  * Contraste soigné en **mode Clair et mode Sombre** sur les onglets (`stTabs`), la barre de navigation principale, les boutons de validation (`primaryFormSubmit`) et les cartes récapitulatives, avec en-têtes épurés sans images décoratives superflues en haut des pages.
* **Synchronisation automatique des logos d'équipes (`static/saphir/equipes/`) :**
  * Les écussons officiels (`alpha.png` à `hotel.png` et équipes découvertes sur `saphirbillard.com/classement-par-equipe`) sont téléchargés/mis en cache localement et synchronisés au démarrage du service Ubuntu.
  * Affichage proportionné (`aspect-ratio` naturel et `object-fit: contain`) dans les cartes **Face-à-Face** (`🏠 Receveur` vs `🚗 Visiteur`), l'horaire hebdomadaire, le bandeau des équipes officielles, les tableaux HTML, la saisie des matchs, l'approbation, les statistiques et les podiums.

---

### 3. 📅 Horaire officiel de la Saison & Registre des Joueurs
* **Vue principale dédiée en tête d'application (`📅 Horaire de la Saison`) :**
  * Affiche les dates de début et de fin prévues de la saison ainsi que le tableau complet des 14 semaines (`Match 1 (Lundi)` à `Match 4 (Jeudi)`, plus colonne `Semaine vacante` si le nombre d'équipes est impair).
  * **Mise en évidence automatique selon la date du jour (avec gestion du changement d'année décembre → janvier–juin) :** la **semaine courante** est soulignée avec badge `En cours`, le **match programmé aujourd'hui** (ou la prochaine rencontre à venir, dès la Semaine 1 d'une nouvelle saison générée en avance) est mis en avant en haut de page avec ses écussons d'équipes, et toute équipe exemptée (`Semaine vacante / BYE`) est clairement identifiée.
* **Registre officiel des joueurs (`joueurs.json`) & Contraintes (`⚙️ Administration → 👥 Joueurs & Contraintes`) :**
  * Fiche complète par joueur : **Nom complet**, **Téléphone**, **Courriel**, statut **Actif / Inactif**, statut **Capitaine 👑**, **Équipe assignée**, **Moyenne évaluée initiale (`moyenne_initiale`)** utilisée pour les nouveaux joueurs dans le Site classique, les statistiques et le repêchage, **disponibilités par jour (`Lundi`, `Mardi`, `Mercredi`, `Jeudi`)** et **notes/contraintes spécifiques**.
  * Synchronisation automatique et immédiate avec `equipes-saphir.csv`, `config_saison.json` et toutes les listes déroulantes de l'application sans affecter l'historique passé.

#### 📝 Comment renseigner le champ « Contraintes / Notes » (analysé par l'horaire)
En complément des cases à cocher **Lundi–Jeudi**, le générateur d'horaire analyse automatiquement le champ **« Contraintes / Notes »**. Séparez plusieurs contraintes par un **point-virgule `;`** (ex. `Vacances du 12/01 au 26/01; Absent le 18 février; Absent sem. 11`) :

| Type de contrainte | Exemples reconnus automatiquement |
| :--- | :--- |
| **Plage de dates d'absence** | `Vacances du 5 au 19 octobre` · `Du 28 janvier au 10 février` · `Du 12/01 au 26/01` *(format `JJ/MM`)* |
| **Journée spécifique d'absence** | `Absent le 15 février` · `15/02/2027` · `2027-02-15` |
| **Semaines précises / plage** | `Absent semaine 4` · `Pas semaines 4 et 6` · `Vacances sem. 3-5` |
| **Jours indisponibles** | `Pas le lundi` · `Indispo mardi/jeudi` · `Jeudi impossible` |
| **Jours exclusifs** | `Seulement mardi et jeudi` · `Uniquement mercredi` |

* **Dates = absences uniquement :** toute date inscrite dans ce champ est interprétée comme une indisponibilité (ne pas écrire `Disponible le 15 février`).
* **Format numérique :** utiliser **`JJ/MM`** ou **`JJ/MM/AAAA`** (ex. `05/03` = 5 mars), jamais `MM/JJ`. Pour une plage de dates, utiliser `du JJ/MM au JJ/MM` ou les mois en français plutôt que `AAAA-MM-JJ au AAAA-MM-JJ`.
* **Préférences souples :** les mentions de type `Préfère mardi` ou `Éviter jeudi si possible` servent actuellement de notes informatives et ne sont pas pondérées automatiquement par le moteur d'horaire.
* **Formation des équipes & Saison (`⚙️ Administration → 🛡️ Équipes & Saison`) :**
  * **Formation des équipes (3 méthodes dans un sélecteur unique) :**
    1. **⚖️ Création équilibrée (`stats-anterieurs.pdf`)** : calcul automatique par *Moyenne/An*, tri croissant, remixage sélectif de 1 à 4 équipes (avec choix du joueur à remixer hors capitaine en minimisant l'écart global) et approbation officielle.
    2. **🎯 Repêchage par les capitaines** : assistant tour par tour respectant les capitaines et équipes définis dans *Joueurs inscrits*.
    3. **🛡️ Composition manuelle (CSV)** : éditeur interactif de `equipes-saphir.csv` calculant les jours possibles selon les contraintes L-M-M-J, aperçu des écussons et import/export CSV.
  * **📅 Début de saison & Horaire :** vérification des prérequis, optimisation des contraintes L-M-M-J, **option de semaine de relâche** (insérée après la semaine n° choisie avec décalage automatique des semaines suivantes), gestion des nombres impairs d'équipes (`BYE`), **🧪 Mode Simulation sans impact** et bibliothèque multi-saisons (`horaire_saison_X.json`).
  * **🚨 Nouvelle saison / Réinitialiser :** archivage automatique de l'historique complet (`historique_matchs_saison_X.json`) et de toutes les statistiques joueurs (`joueurs_stats_saison_X.csv`) sur disque, PostgreSQL et GitHub, passage automatique à la nouvelle saison (`Saison N+1`), puis remise à zéro de `historique_matchs.json` et de **toutes les statistiques joueurs (`0` match, `0` point, `0` victoire, `0` défaite, moyenne `0.000`)** pour la nouvelle saison (les stats de la saison antérieure restent consultables dans l'historique des saisons).

---

### 4. 📷 Scanner Intelligent de Feuilles de Match (IA Multimodale Gemini Vision)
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
  3. **`📱 Appareil photo natif (Capture avec flash)` :** configuration dynamique des attributs HTML (`capture="environment"`, `accept="image/*"`) par `MutationObserver` assurant l'ouverture directe de l'appareil photo natif du téléphone (sans affecter le mode Galerie).
* **Retouche rapide après capture (en 1 clic) :**
  * Rotation **↺ 90° Gauche**, **↻ 90° Droite**, **↕️ 180°** et **✨ Netteté & Contraste Auto**.
* **Extraction exhaustive, Corrélation par cédule & Date réelle :**
  * **Déduction selon les équipes cédulées :** le prompt IA reçoit la liste officielle des équipes et de leurs 3 joueurs réguliers afin d'identifier et déduire automatiquement les joueurs exacts même si les noms manuscrits sont abrégés ou peu lisibles.
  * **Date réelle de la feuille :** extraction stricte de la date manuscrite inscrite sur la feuille de match pour le classement chronologique dans l'historique.
  * **Alignement sur les 9 manches :** réconciliation de l'ordre des duels, calcul du total individuel (`/24`), du bilan `V-D` et du score d'équipe (`/72`).
  * **Interface focalisée :** masquage automatique du formulaire de saisie en direct pendant la numérisation pour une validation simplifiée.
* **Vérification automatique de l'historique, Scans partiels & Diagnostic :**
  * **🛑 Détection des doublons (équipe + date du match) :** si la rencontre existe déjà dans `historique_matchs.json` (y compris à la même date), les boutons d'injection et d'archivage direct sont verrouillés avec lien direct vers `⚙️ Administration → 🎱 Matchs → ✏️ Rectifier un match archivé`.
  * **⏳ Scans partiels (match en cours) :** affiche les manches déjà jouées vs à venir, bloque l'archivage prématuré et permet **`📥 Injecter dans la saisie en direct`**.
  * **🔍 Diagnostic d'incertitudes :** signale les chiffres manuscrits ambigus, les écarts arithmétiques avec les totaux inscrits, les manches sans gagnant à 8 points et les joueurs remplaçants hors liste officielle.
* **Mini-éditeur, Feuille HTML A4, Courriel SMTP & Deux modes d'action :**
  * **✏️ Mini-éditeur intégré** pour corriger date, équipes, alignement ou scores `M1`–`M9` avant validation, avec tableaux HTML natifs 100 % compatibles Android / iOS.
  * **Feuille officielle HTML A4** générée automatiquement et envoyée par **courriel SMTP** aux administrateurs (avec photo originale et feuille HTML en pièces jointes, protégée contre les doublons par empreinte SHA-1).
  * **`📥 Injecter dans la saisie du match en direct`** (synchronise aussi le sélecteur calendrier de date) ou **`💾 Archiver directement dans l'historique officiel`** (sauvegarde locale + PostgreSQL/GitHub + courriel SMTP + **transmission HTTP POST vers `https://saphirbillard.com/`**).

---

### 5. 📝 Feuille de Match Officielle (3 contre 3 — Jeu au 8) & Ergonomie Mobile
* **Bandeau « Sticky Live Scoreboard » épinglé en haut lors du défilement :**
  * Affichage permanent en temps réel du score global (**Équipe Receveuse vs Équipe Visiteuse** avec écussons), de l'écart en cours et de la progression (`X / 9 manches complétées`).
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

### 6. 📋 Paramètres du Match & 🎵 Jukebox (Barre latérale permanente)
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
* **Sécurité de saisie & Navigation rapide :**
  * **🌐 Ouvrir le Site classique** (bascule directe en 1 clic vers la vue classique `saphirbillard.com`), **🔄 Restaurer saisie** (`sauvegarde_saisie_secours.json`), **🗑️ Nouveau match & ↩️ Annuler effacement** (`sauvegarde_annulee_secours.json`, tout en préservant la saison active) et **🚪 Déconnexion / Accueil** (sauvegarde automatique, libération du verrou exclusif et retour sur le Site classique).

---

### 7. 🏆 Module de Tournois Officiels (Simple 1v1 & Double 2v2) & Mode Téléviseur
* **Deux catégories totalement indépendantes & chargement automatique :**
  * **👤 Tournoi en Simple (1 contre 1)** et **👥 Tournoi en Double / Équipes (2 contre 2)**.
  * L'ordre des onglets (*Tournoi Simple*, *Tournoi Double*, *Créer un nouveau tournoi*, *Historique*) demeure fixe et chaque mode est isolé.
  * **Chargement automatique du tournoi actif en mode saisie** dès l'accès à l'onglet `🏆 Tournois`, avec **bouton `💾 Sauvegarder le tournoi` (sauvegarde sur demande)** lors de la saisie des scores et ordonnancement selon l'horaire.
* **Tournoi en Double — Jumelage Haut/Bas & Étape d'ajustement équilibré des duos :**
  * Lors de la constitution des duos à partir des joueurs inscrits sélectionnés, le jumelage initial associe automatiquement un joueur de la moitié haute du classement avec un joueur de la moitié basse.
  * **Tableau de bord d'équilibre (`⚖️ Révision, équilibre et ajustements des duos`) :** affiche en direct le respect de la règle **Haut / Bas**, la fourchette des **moyennes combinées**, l'**écart global (`Max − Min`)** par rapport au jumelage pur, le nombre d'ajustements et le décalage maximal de rang.
  * **Permutations équilibrées (`🔄 Ajuster un duo`) :** propose jusqu'à 4 échanges recommandés (`⭐ Recommandé`) avec les duos voisins pour modifier un jumelage tout en préservant l'équilibre, complété par un **échange manuel ciblé sans doublon** et les boutons **`↩️ Annuler le dernier ajustement`** / **`⚖️ Revenir au jumelage initial`**.
* **Formules prises en charge (jusqu'à 32 participants, avec équilibrage automatique pour 18, 20, 22 et 24 joueurs) :**
  1. **⚡ Élimination directe :** Préliminaires en *2 de 3* et Finale en *3 de 5*. Tous les joueurs disputent le 1er tour pour 18–24 participants, suivi d'un tour d'équilibrage vers les Quarts de finale (4 matchs).
  2. **🛡️ Double élimination (*Winner & Loser Bracket*) :** *2 de 3* avec repêchage obligatoire contre un adversaire réel (jamais contre un passe-droit), **règle stricte Anti-Rematch** dans le Loser Bracket et Grande Finale *3 de 5*.
  3. **🔄 Championnat Round-Robin.**
* **👁️ Prévisualisation HTML du 1ᵉʳ tour avant lancement :**
  * Bouton **`👁️ Voir le 1ᵉʳ tour (HTML) avant de lancer`** générant un aperçu compact sur **1 seule page** (rencontres, équipes/joueurs avec passe-droit regroupés en haut, horaires et tables), tout en conservant le tirage exact lors du lancement.
  * Actions directes : **`🎲 Nouveau tirage`**, **`🌐 Nouvel onglet`**, **`🖨️ Imprimer (A4)`**, **`📧 Envoyer par courriel`** (à des adresses saisies manuellement) et **`✖️ Masquer`**.
* **📺 Mode Téléviseur / Casting TV (16:9 Plein écran & Auto-actualisation) :**
  * Bouton **`📺 Mode TV`** ouvrant une vue prête pour Chromecast / Google Cast / HDMI (`?view=tv&mode=simple` ou `?view=tv&mode=double`).
  * Thème sombre « Dark Stadium », bandeau des tables en cours, rafraîchissement automatique toutes les **20 secondes** (`@st.fragment(run_every=20)`), horloge en direct, bouton `⛶ Plein écran` et bascule Simple/Double.
* **📧 Courriels officiels, Convocations automatiques & Approbation en 1 clic :**
  * **Demande d'approbation en 1 clic (`1er administrateur → joueurs inscrits`) :** génère un lien sécurisé par jeton envoyé au premier administrateur avec **aperçu complet du message** tel qu'il sera reçu, mise en page mobile en cartes mettant en évidence **l'heure du match** (tri chronologique) ; un clic sur le lien approuve et déclenche l'envoi aux joueurs inscrits.
  * **Convocations courriel automatiques (`🔔 Convocations courriel auto (1/2 h)`) :** désactivées par défaut au lancement ; lorsque l'option est activée, expédie l'horaire et les convocations par courriel aux joueurs cédulés puis assure la veille automatique 30 minutes avant chaque partie (`@st.fragment(run_every="30s")`).
  * **Envoi du 1ᵉʳ tour & de la finale :** possibilité d'envoyer le fichier HTML du 1ᵉʳ tour (`📋 Envoyer le 1ᵉʳ tour (HTML)`) ou l'arborescence complète à tout moment ; notification automatique aux administrateurs dès la validation du match final (avec `historique_tournois.json` en pièce jointe).
* **🔒 Validation séquentielle, ✏️ Reprise / Correction, 📂 Récupération & 🏁 Clôture :**
  * Rondes suivantes verrouillées tant que la ronde précédente n'est pas entièrement validée.
  * Popover **`✏️ Reprendre / Corriger`** sur tout match terminé (correction de score avec répercussion en cascade ou dévalidation avec protection anti-corruption).
  * Option **`⚡ Reprendre un tournoi en cours`** accessible sur grille vide, dans la barre d'actions (`📂 Récupérer`), lors de la création et dans l'historique.
  * Affichage instantané du podium doré après la finale avec boutons `✏️ Reprendre / Corriger la finale`, `🏁 Clôturer & Libérer la grille`, ou `❌ Annulation complète`.

---

### 8. 👁️ Mode Spectateur & Gestion de la Main (Verrouillage multi-utilisateurs)
* **Accès Spectateur sans mot de passe :** consultation en direct des scores de la feuille de match, de l'horaire, des classements et des tournois avec rafraîchissement automatique configurable.
* **Contrôle exclusif de l'Administrateur :** un seul administrateur détient la main active à la fois (`session_lock.json`) avec boutons **`🔓 Céder la main`** (sauvegarde automatique préalable des matchs et tournois) et **`⚡ Prendre la main`** (rechargement automatique depuis le disque).

---

### 9. 📈 Statistiques & Progression (Classements & Graphiques sur 14 Semaines)
Le tableau de bord **`📈 Statistiques & Progression`** (calculé sur les matchs de la saison courante, avec sélecteur **`📅 Saison consultée`** permettant de consulter en lecture seule les statistiques archivées des saisons antérieures) propose deux grands volets :

* **🏆 1. Classement des Équipes & Graphique 14 Semaines (Max 72 pts / semaine) :**
  * Tableau de classement avec médailles (`🥇`, `🥈`, `🥉`) et **écussons d'équipes**, affichant les noms des joueurs sous le nom de chaque équipe, les semaines jouées, victoires, défaites et total de points.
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
  * **2 modes de présentation :** `📋 Tableau complet` ou `🎯 Regrouper par nb de matchs`.
  * **Graphique linéaire Altair sur 14 semaines (`Sem 1` à `Sem 14`) :** axe Y par joueur et équipe, points par soirée (`/24` pts) et info-bulles avec bilan de manches (`V - D`) et date.

---

### 10. ⚙️ Espace Administration (5 pôles unifiés), Sauvegardes globales & Infrastructure Ubuntu
Le volet **`⚙️ Administration`** (réservé exclusivement au rôle **`🛡️ Administrateur`**) est organisé en **5 pôles clairs et sans redondance**, avec un bouton rapide **`🌐 Voir le site classique`** en haut à droite :

1. **👥 Joueurs & Contraintes :**
   * *📋 Joueurs inscrits & Capitaines* : gestion complète de `joueurs.json` (ajout, actif/inactif, capitaine, équipe, moyenne évaluée `moyenne_initiale`, coordonnées).
   * *📆 Contraintes & Disponibilités* : gestion des disponibilités L-M-M-J et notes spécifiques.
2. **🛡️ Équipes & Saison :**
   * *🛡️ Formation des équipes* : Création équilibrée (`stats-anterieurs.pdf`), Repêchage par les capitaines, ou Composition manuelle (`equipes-saphir.csv`).
   * *📅 Début de saison & Horaire* : configuration des dates, génération/simulation et édition d'horaire multi-saisons.
   * *🚨 Nouvelle saison / Réinitialiser* : archivage complet vers `historique_matchs_saison_X.json` et `joueurs_stats_saison_X.csv`, puis remise à zéro de `historique_matchs.json` et des moyennes joueurs (`0.000` dans `joueurs_stats.csv`) pour la nouvelle saison.
3. **🎱 Matchs :**
   * *📝 Saisir un match passé* : enregistrement rétroactif par **Scanner IA** ou formulaire manuel.
   * *✏️ Rectifier un match archivé* : correction ciblée des scores/alignements avec motif officiel ou suppression sécurisée `.bak`.
4. **💾 Sauvegardes & Restaurations *(centre unifié)* :**
   * **🌐 Globale (PG / GitHub / ZIP) :**
     * **`💾 Tout sauvegarder (PostgreSQL + GitHub)`** et **`📦 Télécharger l'archive complète (.zip)`** (tous les fichiers JSON/CSV de la ligue hors secrets + option portraits, écussons, images et PDF de règlements).
     * **`🐘 Tout restaurer depuis PostgreSQL`**, **`🐙 Tout restaurer depuis GitHub`** *(incluant option médias & PDF en 1 clic)* et **`📤 Restaurer depuis une archive (.zip)`** (aperçu préalable, validation JSON, protection anti-path-traversal, copies `.bak` et invalidation globale des caches).
   * **📁 Par fichier & Médias :** sauvegarde/restauration ciblée de `historique_matchs.json` (+ archives de saisons), `historique_tournois.json`, `joueurs.json`, `horaire_saphir.json` et récupération des portraits/écussons/PDF depuis GitHub.
   * **📧 Bilans par courriel :** envoi des bilans complets des matchs et tournois par SMTP.
5. **🔧 Système & Site classique :**
   * **🌐 Site classique & Passerelle Saphir :** personnalisation des textes d'accueil et des communiqués (`communiques_saphir.json`), visibilité de l'icône discrète `⚙️ Admin`, gestion/téléversement des photos de joueurs (`static/saphir/joueurs/` avec synchronisation GitHub), **import manuel à la demande** des stats officielles `saphirbillard.com` (aucun écrasement silencieux au démarrage), et **module unique** `Test POST API Saphir (billardImport)`.
   * **📧 Courriel / SMTP :** configuration TLS 587 / SSL 465 avec repli automatique, gestion des destinataires dans `config_email.json` et test d'envoi.
   * **🔑 Sécurité & Connexions :** mot de passe Administrateur (SHA-256 dans `config_auth.json`), sélection et tests de connexion PostgreSQL local / GitHub (`data-backup`), URL publique (`[app].public_url`) et bouton **`🔄 Quitter et redémarrer app.py (Mise à jour GitHub)`**.

* **🏗️ Persistance PostgreSQL local + Sauvegarde GitHub (`data-backup`) & Déploiement VM Ubuntu / VPS :**
  * **Table relationnelle `public.saphir_files` (PostgreSQL local) :** stockage atomique Upsert des fichiers vitaux de la ligue (`schema_postgres.sql`, `migrate_to_postgres.py`).
  * **3 modes de persistance au choix (`storage_mode`) :**
    * *Mode 1 — `postgres_github` (Recommandé)* : écriture atomique locale + persistance **PostgreSQL local réactive** (connexion persistante réutilisable et file rapide `0,35 s` / plafond anti-famine `1,5 s`), couplée à une **sauvegarde distante asynchrone regroupée** des données `.json`/`.csv` (sans aucun secret) vers la branche GitHub **`data-backup`** (debounce `2,5–12 s`, plafond `25 s`, reprise exponentielle sans jamais figer l'interface).
    * *Mode 2 — `postgres_local`* : 100 % local dans PostgreSQL sur la VM Ubuntu.
    * *Mode 3 — `github`* : lecture/écriture directe via GitHub (mode secours/reprise).
  * **Portabilité & Sécurité VM Ubuntu / VPS (`MIGRATION_UBUNTU.md`, `ubuntu.txt`) :**
    * Démarrage automatique par `systemd` (`scripts/start_saphir_ubuntu.sh`), mettant à jour `app.py` et `static/` depuis GitHub avant de lancer Streamlit.
    * **Accès distant sécurisé via Tailscale (VPN maillé, MagicDNS, Serve / Funnel HTTPS) :** accès chiffré à la VM Ubuntu / VPS sans ouverture de port sur le routeur, avec configuration de l'URL publique dans `[app].public_url`.
    * **Sauvegardes 3 niveaux & arrêt propre :** dump quotidien `pg_dump` + export `data-backup` (`saphir-backup.timer` à 03h30 avec `Persistent=true`), sauvegarde automatique à l'arrêt de la VM (`saphir-shutdown-backup.service`), déploiement avec rollback automatique (`scripts/deploy_ubuntu.sh`), script hôte Windows VirtualBox (`scripts/setup_windows_host.ps1` pour arrêt ACPI et export `.ova`), et restauration (`scripts/restore_saphir.sh`).

---

## 📦 Installation et démarrage

### 1. Déploiement sur VM Ubuntu / VPS Cloud (Recommandé)
Consultez le guide complet [MIGRATION_UBUNTU.md](MIGRATION_UBUNTU.md). Installation 1-commande sur Ubuntu vierge :
```bash
curl -fsSL https://raw.githubusercontent.com/vezir649-droid/ligue-billard-saphir/migration-ubuntu-pg/scripts/bootstrap_ubuntu.sh | bash
```

### 2. Démarrage local (Développement)
```bash
pip install -r requirements.txt
streamlit run app.py
```
L'application est alors accessible dans votre navigateur à l'adresse `http://localhost:8501`.

### 3. Configuration des secrets Streamlit (`.streamlit/secrets.toml`)
Copiez `.streamlit/secrets.toml.example` vers `.streamlit/secrets.toml` et renseignez vos valeurs :
```toml
# Mode de persistance : "postgres_github" (recommandé), "postgres_local" ou "github"
storage_mode = "postgres_github"

[app]
# URL publique accessible aux joueurs (utilisée dans les courriels de tournoi et liens d'approbation)
public_url = "https://billard.votredomaine.com"

[postgres]
host = "localhost"
port = 5432
dbname = "saphir"
user = "saphir_user"
password = "CHANGEZ_MOI_MOT_DE_PASSE"

[github]
# Jeton GitHub Fine-Grained PAT avec droit "Contents: Read and write" sur ce dépôt
token = "github_pat_..."
repo = "vezir649-droid/ligue-billard-saphir"
branch = "main"
backup_branch = "data-backup"

[gemini]
api_key = "AIzaSy_votre_cle_gemini_vision"

[admin]
mot_de_passe_admin = "admin2026"

[email]
smtp_serveur = "smtp.gmail.com"
smtp_port = 587
smtp_expediteur = "votre_adresse@gmail.com"
smtp_mdp = "votre_mot_de_passe_application"
smtp_ssl = false
destinataires = "admin@exemple.com"
```

---

## 🗂️ Structure des fichiers principaux

| Fichier / Ressource | Rôle |
| :--- | :--- |
| `app.py` | Code source principal de l'application Streamlit (Horaire, Feuille de match, Scanner IA, Tournois & ajustement duos, Stats 14 semaines, Admin, Mode TV, Logos Saphir, Persistance PostgreSQL/GitHub) |
| `README.md` | Documentation officielle complète (affichée et imprimable au format A4 depuis la page d'ouverture) |
| `MIGRATION_UBUNTU.md` | Guide complet d'installation, portabilité `.ova`, déploiement, sauvegarde 3 niveaux et restauration sur VM Ubuntu / VPS |
| `requirements.txt` | Dépendances Python (`streamlit>=1.30.0`, `Pillow>=10.0.0`, `pandas>=2.0.0`, `altair>=5.0.0`, `psycopg2-binary>=2.9.9`) |
| `schema_postgres.sql` | Schéma de la table PostgreSQL `public.saphir_files` |
| `migrate_to_postgres.py` | Utilitaire d'import/export entre fichiers locaux (`.json`/`.csv`) et PostgreSQL |
| `scripts/` | Scripts d'installation et d'exploitation Ubuntu (`bootstrap_ubuntu.sh`, `install_ubuntu.sh`, `install_tailscale.sh`, `start_saphir_ubuntu.sh`, `deploy_ubuntu.sh`, `backup_saphir.sh`, `restore_saphir.sh`, `install_systemd_backups.sh`, modèles `systemd` et `setup_windows_host.ps1` pour hôte VirtualBox Windows) |
| `static/saphir/` | Ressources visuelles locales du Site classique : bannières (`billardv2.jpg`, `billard2.jpg` à `billard5.jpg`), écussons d'équipes (`equipes/alpha.png` à `hotel.png`) et **25 portraits de joueurs (`joueurs/*.jpg`)** |
| `static/documents/` | Documents officiels servis localement par Streamlit, dont `reglements_jeu_8_billard.pdf` |
| `communiques_saphir.json` | Textes d'accueil, communiqués/annonces, lien du règlement et visibilité de l'icône discrète Admin du Site classique |
| `stats-anterieurs.pdf` | Statistiques des saisons antérieures (*Moyenne/An*) utilisées pour la création d'équipes équilibrées |
| `repechage_saison.json` | État sauvegardé de l'assistant de repêchage par les capitaines |
| `ubuntu.txt` | Guide condensé d'installation Python / PostgreSQL / Streamlit et service `systemd` sur Ubuntu |
| `.streamlit/secrets.toml.example` | Modèle de configuration locale (PostgreSQL, GitHub, Gemini, SMTP, Admin et URL publique) |
| `.devcontainer/devcontainer.json` | Configuration GitHub Codespaces (Python 3.11 et lancement automatique de `app.py`) |
| `joueurs.json` | Registre officiel des joueurs (coordonnées, statut actif/inactif, capitaine, équipe, moyenne évaluée `moyenne_initiale`, disponibilités L-M-M-J et contraintes) |
| `config_saison.json` | Configuration de la saison active (date de début, nombre de semaines, joueurs inscrits, équipes et contraintes) |
| `equipes-saphir.csv` | Liste officielle des équipes (`Alpha` à `Hotel`) et de leurs 3 joueurs réguliers |
| `joueurs_stats.csv` | Statistiques de référence et moyennes officielles des joueurs utilisées pour les forfaits d'absence et le jumelage en Double |
| `horaire_saphir.json` | Calendrier officiel actif de la saison régulière (complété par `horaire_saison_X.json`) |
| `historique_matchs.json` | Base de données allégée (100 % JSON pur) des feuilles 3v3 validées de la saison en cours (archivée par saison dans `historique_matchs_saison_X.json`) |
| `historique_tournois.json` | Historique officiel complet des tournois Simples & Doubles |
| `tournois_data.json` | État en temps réel des tournois actifs et jetons d'approbation courriel |
| `sauvegarde_saisie_secours.json` | Sauvegarde temps réel de la feuille de match 3v3 en cours de saisie |
| `sauvegarde_annulee_secours.json` | Corbeille de secours permettant d'annuler un « Nouveau match » |
| `session_lock.json` | Verrouillage multi-utilisateurs de la main active (Administrateur) |
| `config_auth.json` | Empreinte SHA-256 du mot de passe Administrateur |
| `config_email.json` | Paramètres SMTP et adresses administrateurs pour l'envoi des résultats, feuilles scannées, convocations, approbations et sauvegardes |
| `config_admin.json` | Configuration administrative de la persistance (`storage_mode`, dépôt/branche GitHub `data-backup`, URL publique) et clé Gemini |
| `GEMINI.md` | Règles du projet (synchronisation GitHub systématique après vérification des modifications) |

---

## 📄 Licence
Projet développé pour la **Ligue de billard Boule en main — Salle Le Saphir**. Libre d'utilisation et d'adaptation (Licence MIT).
