import 'package:calcul_moyenne/features/dashboard/domain/average_evolution.dart';
import 'package:calcul_moyenne/features/grades/data/models/grade_model.dart';
import 'package:flutter_test/flutter_test.dart';

int _id = 0;
GradeModel g(String matiere, String valeur, String dateSaisie,
        {String coef = '1', String sur = '20'}) =>
    GradeModel(
      id: _id++,
      devoir: 'Devoir',
      codePeriode: 'A001',
      codeMatiere: matiere,
      libelleMatiere: matiere,
      coef: coef,
      noteSur: sur,
      valeur: valeur,
      dateSaisie: dateSaisie,
    );

void main() {
  test('moyenne des moyennes par matière (comme le dashboard)', () {
    // Maths : (10×1 + 16×2)/3 = 14 ; Français : 12 → (14 + 12)/2 = 13
    final avg = generalAverageOf([
      g('MATH', '10', '2026-11-02'),
      g('MATH', '16', '2026-11-03', coef: '2'),
      g('FRAN', '12', '2026-11-04'),
    ]);
    expect(avg, closeTo(13, 1e-9));
  });

  test('un point par semaine, dernier point = moyenne affichée', () {
    final grades = [
      g('MATH', '10', '2026-11-03'), // semaine 1
      g('FRAN', '16', '2026-11-12'), // semaine 2
      g('MATH', '8', '2026-11-12', sur: '10'), // 16/20, semaine 2
    ];
    final points = averageEvolution(grades);
    expect(points, hasLength(2));
    expect(points.first.value, closeTo(10, 1e-9));
    expect(points.last.value, closeTo(generalAverageOf(grades)!, 1e-9));
    expect(points.first.date.weekday, DateTime.sunday);
  });

  test('notes absentes / non significatives ignorées', () {
    final grades = [
      g('MATH', '12', '2026-11-03'),
      g('MATH', 'Abs', '2026-11-04'),
    ];
    expect(generalAverageOf(grades), 12);
  });

  test('tendance sur 30 jours', () {
    final points = [
      AveragePoint(DateTime(2026, 10, 4), 11),
      AveragePoint(DateTime(2026, 10, 25), 12),
      AveragePoint(DateTime(2026, 11, 29), 12.5),
    ];
    final t = averageTrend(points, now: DateTime(2026, 12, 1))!;
    expect(t.delta, closeTo(0.5, 1e-9)); // vs point du 25/10
    expect(t.sinceStart, isFalse);
  });

  test('tendance depuis le début si la courbe a moins de 30 jours', () {
    final points = [
      AveragePoint(DateTime(2026, 11, 15), 13),
      AveragePoint(DateTime(2026, 11, 29), 12),
    ];
    final t = averageTrend(points, now: DateTime(2026, 12, 1))!;
    expect(t.delta, closeTo(-1, 1e-9));
    expect(t.sinceStart, isTrue);
  });

  test('pas de tendance avec un seul point', () {
    expect(averageTrend([AveragePoint(DateTime(2026, 11, 1), 12)],
        now: DateTime(2026, 12, 1)), isNull);
  });
}
