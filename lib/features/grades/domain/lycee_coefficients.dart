/// Projection de la moyenne avec des coefficients « façon seconde générale ».
///
/// Il n'existe pas de coefficients nationaux pour la moyenne en seconde :
/// chaque lycée fixe les siens. Les valeurs par défaut reprennent l'horaire
/// hebdomadaire officiel de la classe de seconde générale, base la plus
/// courante quand un lycée pondère ; l'utilisateur peut les ajuster.
enum LyceeSubject {
  francais('Français', 4),
  maths('Mathématiques', 4),
  histGeo('Histoire-géographie', 3),
  physChim('Physique-chimie', 3),
  lva('Langue vivante A', 3),
  lvb('Langue vivante B', 2.5),
  eps('EPS', 2),
  svt('SVT', 1.5),
  emc('EMC', 0.5),
  languesAnciennes('Langues anciennes (option)', 1),
  techno('Technologie', 1, collegeOnly: true),
  arts('Arts plastiques', 1, collegeOnly: true),
  musique('Éducation musicale', 1, collegeOnly: true),
  autre('Autre matière', 1);

  const LyceeSubject(this.label, this.defaultCoef, {this.collegeOnly = false});

  /// Libellé affiché dans l'éditeur de coefficients
  final String label;

  /// Coefficient par défaut (heures hebdomadaires en seconde générale,
  /// 1 pour les matières sans équivalent)
  final double defaultCoef;

  /// Matière de collège qui n'existe plus en seconde générale
  final bool collegeOnly;
}

/// Range une matière École Directe (code + libellé) dans une matière de
/// seconde. Ordre des tests important : « ED. PHYSIQUE & SPORT. » est de
/// l'EPS, pas de la physique-chimie.
LyceeSubject lyceeSubjectOf(String code, String name) {
  final c = code.toUpperCase().trim();
  final key = '$c ${name.toUpperCase()}';
  bool has(List<String> words) => words.any(key.contains);

  if (has(['EPS', 'SPORT'])) return LyceeSubject.eps;
  if (has(['MATH'])) return LyceeSubject.maths;
  if (has(['LATIN', 'GREC', 'LCA', 'ANCIENNE'])) {
    return LyceeSubject.languesAnciennes;
  }
  if (has(['FRAN', 'LETTR'])) return LyceeSubject.francais;
  if (has(['HI-GE', 'HIST', 'GEO'])) return LyceeSubject.histGeo;
  if (has(['EMC', 'MORAL', 'CIVI'])) return LyceeSubject.emc;
  if (has(['PH-CH', 'PHYS', 'CHIM'])) return LyceeSubject.physChim;
  if (has(['SVT', 'VIE ET', 'BIOL'])) return LyceeSubject.svt;
  if (has(['AGL', 'ANGL', 'ALL', 'ESP', 'CHI', 'ITA', 'LV', 'LANG', 'PORT',
      'RUS', 'ARAB'])) {
    // LV2 : code terminé par 2 (CHI2, ESP2…) ou mention explicite
    final isLvb = c.endsWith('2') || has(['LV2', 'LVB']);
    return isLvb ? LyceeSubject.lvb : LyceeSubject.lva;
  }
  if (has(['TECH'])) return LyceeSubject.techno;
  if (has(['A-PLA', 'ARTS', 'PLAST'])) return LyceeSubject.arts;
  if (has(['MUS'])) return LyceeSubject.musique;
  return LyceeSubject.autre;
}

/// Coefficient d'une matière : valeur ajustée par l'utilisateur, sinon défaut
double lyceeCoefOf(
  LyceeSubject subject,
  Map<LyceeSubject, double> overrides,
) =>
    overrides[subject] ?? subject.defaultCoef;
