import '../../grades/data/models/grade_model.dart';

/// Un point de la courbe d'évolution de la moyenne générale
class AveragePoint {
  final DateTime date;
  final double value;

  const AveragePoint(this.date, this.value);

  @override
  String toString() => 'AveragePoint($date, $value)';
}

/// Évolution de la moyenne générale, semaine par semaine.
///
/// Même méthode que la moyenne affichée (GradesState.generalAverage) :
/// moyenne pondérée par matière, puis moyenne des matières. Chaque point
/// vaut la moyenne générale connue à la fin de la semaine (date de saisie
/// de la note, à défaut date du devoir). Les notes sans date sont comptées
/// à partir du dernier point, pour qu'il corresponde au chiffre affiché.
///
/// [subjectWeight] : coefficient de chaque matière (par codeMatiere), voir
/// [generalAverageOf].
List<AveragePoint> averageEvolution(
  List<GradeModel> grades, {
  double Function(String codeMatiere)? subjectWeight,
}) {
  final valid = grades.where((g) => g.isValidForCalculation).toList();
  if (valid.isEmpty) return const [];

  DateTime? dateOf(GradeModel g) => g.dateSaisieTime ?? g.dateTime;

  // Fins de semaine (dimanche) où au moins une note a été saisie
  final weekEnds = <DateTime>{};
  for (final g in valid) {
    final d = dateOf(g);
    if (d != null) weekEnds.add(_weekEnd(d));
  }
  final sortedWeeks = weekEnds.toList()..sort();
  if (sortedWeeks.isEmpty) return const [];

  final points = <AveragePoint>[];
  for (var i = 0; i < sortedWeeks.length; i++) {
    final end = sortedWeeks[i];
    final isLast = i == sortedWeeks.length - 1;
    final known = valid.where((g) {
      final d = dateOf(g);
      if (d == null) return isLast;
      return !d.isAfter(end);
    }).toList();
    final avg = generalAverageOf(known, subjectWeight: subjectWeight);
    if (avg != null) points.add(AveragePoint(end, avg));
  }
  return points;
}

/// Moyenne générale = moyenne des moyennes pondérées par matière.
///
/// Sans [subjectWeight], toutes les matières pèsent autant (calcul affiché
/// par défaut). Avec, chaque moyenne de matière est pondérée par
/// `subjectWeight(codeMatiere)` ; un poids nul ou négatif exclut la matière.
double? generalAverageOf(
  List<GradeModel> grades, {
  double Function(String codeMatiere)? subjectWeight,
}) {
  final bySubject = <String, List<GradeModel>>{};
  for (final g in grades) {
    if (!g.isValidForCalculation) continue;
    bySubject.putIfAbsent(g.codeMatiere, () => []).add(g);
  }
  var sum = 0.0;
  var totalWeight = 0.0;
  for (final entry in bySubject.entries) {
    var weighted = 0.0;
    var coefs = 0.0;
    for (final g in entry.value) {
      weighted += g.valeurSur20! * g.coefDouble;
      coefs += g.coefDouble;
    }
    if (coefs <= 0) continue;
    final weight = subjectWeight?.call(entry.key) ?? 1.0;
    if (weight <= 0) continue;
    sum += weight * weighted / coefs;
    totalWeight += weight;
  }
  return totalWeight == 0 ? null : sum / totalWeight;
}

/// Variation de la moyenne sur ~30 jours (ou depuis le premier point si la
/// courbe est plus courte). `sinceStart` indique ce second cas.
({double delta, bool sinceStart})? averageTrend(
  List<AveragePoint> points, {
  required DateTime now,
}) {
  if (points.length < 2) return null;
  final last = points.last;
  final cutoff = now.subtract(const Duration(days: 30));
  final reference = points.lastWhere(
    (p) => !p.date.isAfter(cutoff),
    orElse: () => points.first,
  );
  if (identical(reference, last)) return null;
  return (
    delta: last.value - reference.value,
    sinceStart: identical(reference, points.first) &&
        points.first.date.isAfter(cutoff),
  );
}

DateTime _weekEnd(DateTime d) {
  final day = DateTime(d.year, d.month, d.day);
  return day.add(Duration(days: DateTime.sunday - day.weekday));
}
