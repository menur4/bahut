import '../../../grades/data/models/grade_model.dart';

/// Service de calcul des moyennes
class AverageCalculator {
  AverageCalculator._();

  /// Calcule la moyenne pondérée d'une liste de notes
  /// Formule: Σ(note × coefficient) / Σ(coefficients)
  static double? calculateWeightedAverage(List<GradeModel> grades) {
    final validGrades = grades.where((g) => g.isValidForCalculation).toList();
    if (validGrades.isEmpty) return null;

    double sumWeighted = 0.0;
    double sumCoefficients = 0.0;

    for (final grade in validGrades) {
      final valeur = grade.valeurSur20;
      if (valeur == null) continue;

      final coef = grade.coefDouble;
      sumWeighted += valeur * coef;
      sumCoefficients += coef;
    }

    if (sumCoefficients == 0) return null;
    return sumWeighted / sumCoefficients;
  }

  /// Calcule les moyennes par matière
  static Map<String, SubjectAverage> calculateSubjectAverages(
    Map<String, List<GradeModel>> gradesBySubject,
  ) {
    final result = <String, SubjectAverage>{};

    for (final entry in gradesBySubject.entries) {
      final subjectName = entry.key;
      final grades = entry.value;

      final average = calculateWeightedAverage(grades);
      final validGrades = grades.where((g) => g.isValidForCalculation).toList();

      final classAverage = calculateClassAverage(validGrades);

      result[subjectName] = SubjectAverage(
        subjectName: subjectName,
        average: average,
        classAverage: classAverage,
        gradesCount: validGrades.length,
        totalCoefficient: validGrades.fold(0.0, (sum, g) => sum + g.coefDouble),
      );
    }

    // Trier par nom de matière
    final sorted = Map.fromEntries(
      result.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );

    return sorted;
  }

  /// Moyenne de classe d'une matière à partir des moyennes de classe de
  /// chaque devoir : chacune est ramenée sur 20 (une moyenne de 7,2 sur un
  /// devoir noté /10 vaut 14,4) puis pondérée par le coefficient du devoir.
  /// Null si aucun devoir n'a de moyenne de classe.
  static double? calculateClassAverage(List<GradeModel> grades) {
    double sumWeighted = 0;
    double sumCoef = 0;
    for (final g in grades) {
      if (!g.isValidForCalculation) continue;
      final classAvg = g.moyenneClasseDouble;
      final scale = g.noteSurDouble;
      if (classAvg == null || scale <= 0) continue;
      sumWeighted += (classAvg / scale) * 20 * g.coefDouble;
      sumCoef += g.coefDouble;
    }
    if (sumCoef == 0) return null;
    return sumWeighted / sumCoef;
  }

  /// Calcule la moyenne générale
  /// = Moyenne des moyennes par matière principale (codeMatiere : les
  /// sous-matières, ex. Anglais écrit/oral, comptent dans leur matière),
  /// même méthode que le dashboard.
  static double? calculateGeneralAverage(List<GradeModel> grades) {
    // Grouper par matière principale
    final bySubject = <String, List<GradeModel>>{};
    for (final grade in grades) {
      bySubject.putIfAbsent(grade.codeMatiere, () => []).add(grade);
    }

    // Calculer les moyennes par matière
    final subjectAverages = <double>[];
    for (final subjectGrades in bySubject.values) {
      final avg = calculateWeightedAverage(subjectGrades);
      if (avg != null) {
        subjectAverages.add(avg);
      }
    }

    if (subjectAverages.isEmpty) return null;

    // Moyenne simple des moyennes par matière
    // (l'API École Directe ne fournit pas toujours les coefficients par matière)
    return subjectAverages.reduce((a, b) => a + b) / subjectAverages.length;
  }
}

/// Résultat du calcul de moyenne par matière
class SubjectAverage {
  final String subjectName;
  final double? average;
  final double? classAverage;
  final int gradesCount;
  final double totalCoefficient;

  const SubjectAverage({
    required this.subjectName,
    this.average,
    this.classAverage,
    required this.gradesCount,
    required this.totalCoefficient,
  });

  /// Différence avec la moyenne de classe
  double? get differenceWithClass {
    if (average == null || classAverage == null) return null;
    return average! - classAverage!;
  }
}
