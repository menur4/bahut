# Changelog — Bahut

## [1.7.1] — 2026-12-13

### Nouveautés
- 🎓 Projection « façon seconde » : sur la carte moyenne de l'accueil, une bascule Collège / Seconde recalcule la moyenne (chiffre, courbe et tendance) avec des coefficients de seconde générale. Par défaut, chaque matière compte selon ses heures de cours en seconde (français et maths 4, histoire-géo, physique-chimie et LV A 3, LV B 2,5, EPS 2, SVT 1,5, EMC 0,5, autres 1) ; coefficients réglables matière par matière
- 📎 Pièces jointes des messages ouvertes directement dans l'application

### Corrections
- 🐛 Connexion impossible sur Android (« École Directe a refusé la connexion », erreur 403) : l'application passe désormais par la pile réseau native du téléphone
- 🐛 « Messagerie indisponible » après une reconnexion en arrière-plan : reconnexion automatique puis nouvel essai ; une boîte en erreur ne bloque plus l'autre
- 🐛 Messages d'erreur de connexion plus explicites

---

## [1.7.0] — 2026-12-01

### Nouveautés
- ✉️ Messagerie École Directe dans l'application : messages de la famille et de l'élève, non-lus, lecture avec mise en forme et liens
- 🔔 Notification à l'arrivée d'un nouveau message (activable dans Réglages → Synchronisation)
- 🗓️ Nouvel onglet Agenda : emploi du temps (Cours) et cahier de texte (Devoirs) réunis
- 🎨 Barre du bas réorganisée : Accueil · Notes · Agenda · Messages · Profil

### Limites connues
- Pas encore de réponse ni d'écriture de message
- Pièces jointes listées, à ouvrir sur le site École Directe

---

## [1.6.1] — 2026-12-01

### Nouveautés
- 💾 Sauvegarde automatique Android : badges (et dates de déblocage), objectif de moyenne, réglages et historique des notes sont restaurés après une réinstallation ou sur un nouveau téléphone (sauvegarde Google du téléphone activée)

### Corrections
- 🔒 Les identifiants et jetons ne sont plus inclus dans la sauvegarde Android (illisibles après restauration, sources d'erreurs) : il suffit de se reconnecter après une réinstallation

---

## [1.6.0] — 2026-12-01

### Nouveautés
- 🎨 Nouvelle interface « Sauge » : thème par défaut vert sauge, police Urbanist, fond en dégradé, cartes arrondies, barre de navigation flottante (les autres thèmes restent disponibles)
- 🎨 Tous les écrans refaits : connexion, verrouillage biométrique, accueil, Notes, Moyennes, Stats, Nouvelles notes, Devoirs, Planning, Profil et Réglages
- ✨ Accueil : salutation avec la photo de l'élève, carte moyenne avec courbe d'évolution et tendance sur 30 jours, raccourcis
- ✨ Rappels de devoirs (la veille vers 18 h) et de contrôles (2 jours avant et la veille), activables dans les réglages
- ✨ Profil : chiffres clés de l'élève et choix de l'apparence (système, clair, sombre)
- ✨ Fenêtre d'empreinte en français, avec le prénom de l'élève
- ✨ Appareil de confiance conservé à la déconnexion, par compte : plus de QCM à la reconnexion

### Corrections
- 🐛 Moyennes de classe fausses : elles ne sont plus affichées quand l'établissement ne les publie pas, et sont calculées correctement (sur 20, avec coefficients) quand elles le sont
- 🐛 Le prénom et la photo de l'élève s'affichent toujours (comptes à un seul enfant)
- 🐛 Notifications de nouvelles notes en arrière-plan rétablies pour les comptes à un seul enfant
- 🐛 Plus de blocage sur « Chargement de vos données » quand la fenêtre d'empreinte est annulée
- 🐛 Notes déjà vues mémorisées par élève (plus de notifications en rafale en changeant d'élève)
- 🐛 Widgets d'écran d'accueil Android de nouveau mis à jour
- 🔒 Plus aucune donnée sensible dans les journaux de l'application

---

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
