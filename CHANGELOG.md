# Changelog — Bahut

## [1.5.2] — 2026-12-01

### Corrections
- 🐛 Connexion : le QCM de double authentification ne se chargeait plus (« Token invalide ! ») — le jeton renvoyé par École Directe est désormais correctement utilisé
- 🐛 Appareil de confiance (cn/cv) envoyé dans le format attendu par École Directe, pour ne plus redemander le QCM à chaque connexion
- 🐛 Synchronisation en arrière-plan : une seule tentative de reconnexion automatique, puis pause jusqu'à la prochaine connexion dans l'app (évite le blocage du compte École Directe)
- 🐛 Message d'erreur du QCM plus précis (raison renvoyée par École Directe)

---

## [1.5.1] — 2026-12-01

### Publication
- 📦 Version technique pour le Play Store : nouveau numéro de build (11), contenu fonctionnel identique à la 1.5.0 (écran « Nouvelles notes », notifications en arrière-plan)

---

## [1.5.0] — 2026-12-01

### Nouveautés
- ✨ Navigation entre trimestres en swipant la carte de moyenne sur le dashboard
- ✨ Bannière informative quand aucune note n'est disponible pour la période active
- ✨ Bouton "Recalculer les badges" sur la page badges (appui long = diagnostic streak)
- ✨ Écran « Nouvelles notes » : les notes dans l'ordre où elles arrivent dans l'app, groupées par jour, avec indicateur « nouveau » depuis la dernière visite (accès via « Tout voir » sur le dashboard)
- ✨ Un tap sur une notification de note ouvre directement l'écran « Nouvelles notes »

### Corrections
- 🐛 Notifications de nouvelles notes en arrière-plan (Android) : reconnexion automatique quand la session École Directe a expiré
- 🐛 Plus de notification en double pour une même note
- 🐛 Diagnostic de la dernière vérification en arrière-plan dans les réglages
- 🐛 Tri des dernières notes par date de saisie + id (plus fiable que la date d'examen)
- 🐛 Indicateurs visuels (points animés + flèches) pour le swipe de trimestres

---

## [1.4.0] — 2026-03-14

### Nouveautés
- ✨ Détail des devoirs : tap sur un devoir pour voir son contenu complet (récupéré depuis l'API École Directe)
- 🎨 Nouvelle icône de l'application

### Corrections
- 🐛 Badge "Progression" ne se déclenche plus à chaque connexion (correction de la condition de timing)
- 🐛 Badge "Progression" fonctionne désormais de façon rétroactive (ancrage sur la date de la dernière note reçue)
- 🐛 Badges de régularité (streak) débloqués correctement même avec des notes sans date d'examen

---

## [1.3.0] — 2026-03-14

### Nouveautés
- ✨ Carte moyenne swipeable sur le dashboard pour naviguer entre les trimestres
- ✨ Bannière "nouveau trimestre" quand aucune note n'est disponible pour la période active

### Corrections
- 🐛 Tri des dernières notes par date de réception (`dateSaisie`) au lieu de la date d'examen
- 🐛 Badges de régularité (`streak_3`, `streak_5`, `streak_10`) désormais correctement débloqués — une note sans date ne coupait plus le comptage

---

## [1.2.2] — 2026-02-XX

### Nouveautés
- Multi-comptes
- Badges et gamification
- Correctifs routeur

## [1.2.1] — 2026-02-XX

### Corrections
- Correction notifications
- Bouton de test des notifications

## [1.2.0] — 2026-02-XX

### Nouveautés
- Notifications en arrière-plan
- Correctifs biométrie

## [1.1.0] — 2026-01-XX

### Nouveautés
- Gamification
- Statistiques avancées
- Interface unifiée

## [1.0.0] — 2025-XX-XX

- Version initiale
