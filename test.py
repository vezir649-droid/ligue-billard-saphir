import streamlit as st
import pandas as pd
import numpy as np
import time

# Configuration de la page
st.set_page_config(
    page_title="Démo Capacités Streamlit",
    page_icon="🚀",
    layout="wide",
    initial_sidebar_state="expanded"
)

# Titre et introduction
st.title("🚀 Démonstration des Capacités de Streamlit")
st.markdown("""
Cette petite application interactive présente plusieurs fonctionnalités clés de **Streamlit** :
- **Mise en page** (barre latérale, colonnes, onglets)
- **Widgets interactifs** (curseurs, sélecteurs, boutons, champs texte)
- **Visualisation de données** (tableaux dynamiques, graphiques natifs)
- **Gestion de l'état** (`st.session_state`) et effets visuels
""")

# --- BARRE LATÉRALE (SIDEBAR) ---
with st.sidebar:
    st.header("⚙️ Paramètres Globaux")
    nom_utilisateur = st.text_input("Votre nom :", value="Visiteur")
    theme_couleur = st.selectbox("Choisissez un thème :", ["Bleu", "Vert", "Orange", "Violet"])
    nb_points = st.slider("Nombre de points de données :", min_value=10, max_value=200, value=50, step=10)
    st.divider()
    st.info(f"Bonjour **{nom_utilisateur}** ! Modifiez les contrôles pour voir l'interface réagir en direct.")

# --- ONGLETS PRINCIPAUX ---
tab1, tab2, tab3 = st.tabs(["📊 Données & Graphiques", "🎛️ Widgets & État", "📝 Formulaire & Médias"])

# === ONGLET 1 : DONNÉES & GRAPHIQUES ===
with tab1:
    st.subheader("Génération et visualisation de données aléatoires")
    
    # Génération de données
    np.random.seed(42)
    df = pd.DataFrame({
        "Série A": np.random.randn(nb_points).cumsum(),
        "Série B": np.random.randn(nb_points).cumsum(),
        "Série C": np.random.randn(nb_points).cumsum()
    })
    
    # Affichage de métriques (KPIs)
    col1, col2, col3 = st.columns(3)
    col1.metric("Moyenne Série A", f"{df['Série A'].mean():.2f}", f"{df['Série A'].iloc[-1] - df['Série A'].iloc[0]:.2f}")
    col2.metric("Moyenne Série B", f"{df['Série B'].mean():.2f}", f"{df['Série B'].iloc[-1] - df['Série B'].iloc[0]:.2f}")
    col3.metric("Moyenne Série C", f"{df['Série C'].mean():.2f}", f"{df['Série C'].iloc[-1] - df['Série C'].iloc[0]:.2f}")
    
    # Choix du type de graphique
    type_graph = st.radio("Type de graphique :", ["Ligne", "Aire", "Barres"], horizontal=True)
    
    if type_graph == "Ligne":
        st.line_chart(df)
    elif type_graph == "Aire":
        st.area_chart(df)
    else:
        st.bar_chart(df)
        
    with st.expander("Voir les données brutes (Tableau interactif)"):
        st.dataframe(df, use_container_width=True)

# === ONGLET 2 : WIDGETS & SESSION STATE ===
with tab2:
    st.subheader("Gestion de la mémoire de session (`st.session_state`)")
    st.write("Streamlit réexécute le script à chaque interaction. `session_state` permet de conserver des variables entre les clics.")
    
    if "compteur" not in st.session_state:
        st.session_state.compteur = 0
    if "historique" not in st.session_state:
        st.session_state.historique = []
        
    c1, c2, c3 = st.columns([1, 1, 2])
    with c1:
        if st.button("➕ Incrémenter"):
            st.session_state.compteur += 1
            st.session_state.historique.append(f"+1 -> {st.session_state.compteur}")
    with c2:
        if st.button("🔄 Réinitialiser"):
            st.session_state.compteur = 0
            st.session_state.historique.append("Reset -> 0")
    with c3:
        st.metric("Valeur du compteur", st.session_state.compteur)
        
    if st.session_state.historique:
        st.caption("Historique des actions :")
        st.code(" | ".join(st.session_state.historique[-10:]))

# === ONGLET 3 : FORMULAIRE & EFFETS ===
with tab3:
    st.subheader("Formulaire groupé et barre de progression")
    
    with st.form("mon_formulaire"):
        langage = st.selectbox("Langage préféré :", ["Python", "JavaScript", "C++", "Rust", "Go"])
        niveau = st.select_slider("Niveau d'expérience :", options=["Débutant", "Intermédiaire", "Avancé", "Expert"])
        commentaire = st.text_area("Vos impressions sur Streamlit :", "C'est rapide et intuitif !")
        soumis = st.form_submit_button("Envoyer le formulaire")
        
    if soumis:
        barre = st.progress(0, text="Traitement en cours...")
        for pourcentage in range(100):
            time.sleep(0.01)
            barre.progress(pourcentage + 1, text=f"Traitement en cours... {pourcentage + 1}%")
        barre.empty()
        st.success(f"Merci {nom_utilisateur} ! Profil enregistré : **{langage}** ({niveau}).")
        st.balloons()
