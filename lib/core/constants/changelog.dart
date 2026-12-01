/// Entrée de changelog
class ChangelogEntry {
  final String version;
  final String date;
  final List<String> changes;

  const ChangelogEntry({
    required this.version,
    required this.date,
    required this.changes,
  });
}

/// Historique des versions de Bahut
const List<ChangelogEntry> appChangelog = [
  ChangelogEntry(
    version: '1.7.0',
    date: 'Décembre 2026',
    changes: [
      'Messagerie : lisez les messages de l\'établissement directement dans l\'application',
      'Notification à l\'arrivée d\'un nouveau message',
      'Nouvel onglet Agenda qui réunit l\'emploi du temps et les devoirs',
      'Barre du bas réorganisée : Accueil, Notes, Agenda, Messages, Profil',
    ],
  ),
  ChangelogEntry(
    version: '1.6.1',
    date: 'Décembre 2026',
    changes: [
      'Vos badges, objectifs et réglages sont sauvegardés avec la sauvegarde Google du téléphone et restaurés après une réinstallation',
      'Après une réinstallation, il suffit de se reconnecter',
    ],
  ),
  ChangelogEntry(
    version: '1.6.0',
    date: 'Décembre 2026',
    changes: [
      'Nouvelle interface « Sauge » : couleurs douces, nouvelle police, cartes arrondies et barre de navigation flottante',
      'Accueil repensé : photo de l\'élève, courbe de la moyenne et tendance sur 30 jours',
      'Rappels de devoirs la veille et de contrôles 2 jours avant (à activer dans les réglages)',
      'Profil : chiffres clés et choix de l\'apparence clair / sombre',
      'Plus besoin de refaire le QCM après une déconnexion',
      'Moyennes de classe corrigées : elles ne s\'affichent plus quand l\'établissement ne les publie pas',
      'Corrections : prénom et photo de l\'élève, notifications en arrière-plan, blocage au déverrouillage par empreinte',
    ],
  ),
  ChangelogEntry(
    version: '1.5.2',
    date: 'Décembre 2026',
    changes: [
      'Correction de la connexion : le QCM de vérification École Directe se charge de nouveau',
      'Votre téléphone est mémorisé comme appareil de confiance pour éviter de refaire le QCM à chaque connexion',
      'Synchronisation en arrière-plan plus prudente : en cas d\'échec de reconnexion, elle se met en pause jusqu\'à votre prochaine connexion (évite le blocage du compte)',
      'Message d\'erreur plus précis en cas de problème de connexion',
    ],
  ),
  ChangelogEntry(
    version: '1.5.0',
    date: 'Décembre 2026',
    changes: [
      'Nouvel écran « Nouvelles notes » : les notes dans l\'ordre où elles arrivent, groupées par jour, avec les nouveautés depuis votre dernière visite (bouton « Tout voir » sur l\'accueil)',
      'Toucher une notification de note ouvre directement l\'écran « Nouvelles notes »',
      'Les notifications de nouvelles notes fonctionnent en arrière-plan, sans ouvrir l\'application',
      'Suivi de la dernière vérification en arrière-plan dans les réglages',
      'Bouton « Recalculer les badges » sur la page des badges',
    ],
  ),
  ChangelogEntry(
    version: '1.4.0',
    date: 'Mars 2026',
    changes: [
      'Détail des devoirs : touchez un devoir pour voir son contenu complet',
      'Nouvelle icône de l\'application',
      'Correction du badge « Progression »',
    ],
  ),
  ChangelogEntry(
    version: '1.3.0',
    date: 'Mars 2026',
    changes: [
      'Navigation entre les trimestres en swipant la carte de moyenne',
      'Message informatif quand aucune note n\'est disponible pour le trimestre en cours',
      'Les dernières notes sont maintenant triées par date de réception',
      'Correction des badges de régularité qui ne se débloquaient pas malgré des notes consécutives au-dessus de 12',
    ],
  ),
  ChangelogEntry(
    version: '1.2.2',
    date: 'Mars 2026',
    changes: [
      'Gestion multi-comptes : sauvegarde, changement et suppression de comptes directement depuis le profil',
      'Support des comptes élèves : connexion directe sans compte parent',
      'Correction de la boucle de redirections lors du changement de compte',
      'Correction des badges de progression (calcul de l\'amélioration de moyenne sur 30 jours)',
      'Correction des badges de régularité (calcul des notes consécutives au-dessus de 12)',
    ],
  ),
  ChangelogEntry(
    version: '1.2.1',
    date: 'Février 2026',
    changes: [
      'Correction de l\'affichage des notifications',
      'Ajout d\'un bouton de test des notifications dans les paramètres',
    ],
  ),
  ChangelogEntry(
    version: '1.2.0',
    date: 'Janvier 2026',
    changes: [
      'Notifications en arrière-plan pour les nouvelles notes',
      'Corrections de l\'authentification biométrique',
      'Améliorations des statistiques',
      'Correction de la synchronisation du calendrier',
    ],
  ),
  ChangelogEntry(
    version: '1.1.0',
    date: 'Décembre 2025',
    changes: [
      'Gamification et système de badges',
      'Statistiques avancées et objectifs de moyenne',
      'Interface unifiée Material / Cupertino',
    ],
  ),
  ChangelogEntry(
    version: '1.0.0',
    date: 'Novembre 2025',
    changes: [
      'Lancement initial de Bahut',
      'Consultation des notes et moyennes via École Directe',
      'Emploi du temps, devoirs et vie scolaire',
    ],
  ),
];
