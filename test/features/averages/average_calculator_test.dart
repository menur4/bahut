import 'package:calcul_moyenne/features/averages/domain/services/average_calculator.dart';
import 'package:calcul_moyenne/features/grades/data/models/grade_model.dart';
import 'package:flutter_test/flutter_test.dart';

int _id = 0;
GradeModel g(
  String code,
  String valeur, {
  String sur = '20',
  String coef = '1',
  String? classe,
  String libelle = '',
}) =>
    GradeModel(
      id: _id++,
      devoir: 'Devoir',
      codePeriode: 'A001',
      codeMatiere: code,
      libelleMatiere: libelle.isEmpty ? code : libelle,
      coef: coef,
      noteSur: sur,
      valeur: valeur,
      moyenneClasse: classe,
    );

void main() {
  group('moyenne de classe', () {
    test('ramenée sur 20 : 7,2/10 vaut 14,4', () {
      final avg = AverageCalculator.calculateClassAverage([
        g('MATH', '9', sur: '10', classe: '7,2'),
      ]);
      expect(avg, closeTo(14.4, 1e-9));
    });

    test('pondérée par le coefficient des devoirs', () {
      // 12/20 coef 1 et 16/20 coef 3 → (12 + 48) / 4 = 15
      final avg = AverageCalculator.calculateClassAverage([
        g('MATH', '10', classe: '12'),
        g('MATH', '10', coef: '3', classe: '16'),
      ]);
      expect(avg, closeTo(15, 1e-9));
    });

    test('barèmes mélangés (régression : moyenne de classe trop basse)', () {
      // Avant : (3 + 15) / 2 = 9. Correct : 3/5 → 12/20 et 15/20 → (12+15)/2 = 13,5
      final avg = AverageCalculator.calculateClassAverage([
        g('SVT', '4', sur: '5', classe: '3'),
        g('SVT', '16', classe: '15'),
      ]);
      expect(avg, closeTo(13.5, 1e-9));
    });

    test('null si aucun devoir ne publie de moyenne de classe', () {
      expect(AverageCalculator.calculateClassAverage([g('SVT', '12')]), isNull);
    });
  });

  test('moyenne générale : les sous-matières comptent dans leur matière', () {
    // Anglais écrit 10, Anglais oral 20 (même code AGL1) → Anglais 15 ; Maths 11
    final avg = AverageCalculator.calculateGeneralAverage([
      g('AGL1', '10', libelle: 'ANGLAIS LV1 - ECRIT'),
      g('AGL1', '20', libelle: 'ANGLAIS LV1 - ORAL'),
      g('MATH', '11'),
    ]);
    expect(avg, closeTo(13, 1e-9)); // (15 + 11) / 2, et non (10+20+11)/3
  });
}
