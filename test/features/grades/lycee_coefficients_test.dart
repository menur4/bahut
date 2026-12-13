import 'package:calcul_moyenne/features/dashboard/domain/average_evolution.dart';
import 'package:calcul_moyenne/features/grades/data/models/grade_model.dart';
import 'package:calcul_moyenne/features/grades/domain/lycee_coefficients.dart';
import 'package:flutter_test/flutter_test.dart';

int _id = 0;
GradeModel g(String matiere, String valeur, {String date = '2026-10-01'}) =>
    GradeModel(
      id: _id++,
      devoir: 'Devoir',
      codePeriode: 'A001',
      codeMatiere: matiere,
      libelleMatiere: matiere,
      coef: '1',
      noteSur: '20',
      valeur: valeur,
      dateSaisie: date,
    );

void main() {
  group('lyceeSubjectOf', () {
    test('matières de 3ème École Directe', () {
      expect(lyceeSubjectOf('FRANC', 'FRANCAIS'), LyceeSubject.francais);
      expect(lyceeSubjectOf('MATHS', 'MATHEMATIQUES'), LyceeSubject.maths);
      expect(lyceeSubjectOf('HI-GE', 'HISTOIRE-GEOGRAPHIE'),
          LyceeSubject.histGeo);
      expect(lyceeSubjectOf('EMC', 'ENSEIGNEMENT MORAL ET CIVIQUE'),
          LyceeSubject.emc);
      expect(lyceeSubjectOf('PH-CH', 'PHYSIQUE-CHIMIE'), LyceeSubject.physChim);
      expect(lyceeSubjectOf('SVT', 'SCIENCES VIE & TERRE'), LyceeSubject.svt);
      expect(lyceeSubjectOf('TECHN', 'TECHNOLOGIE'), LyceeSubject.techno);
      expect(lyceeSubjectOf('A-PLA', 'ARTS PLASTIQUES'), LyceeSubject.arts);
      expect(lyceeSubjectOf('EDMUS', 'EDUCATION MUSICALE'),
          LyceeSubject.musique);
      expect(lyceeSubjectOf('LATIN', 'LATIN'), LyceeSubject.languesAnciennes);
    });

    test('EPS avant physique (« ED. PHYSIQUE & SPORT. »)', () {
      expect(lyceeSubjectOf('EPS', 'ED.PHYSIQUE & SPORT.'), LyceeSubject.eps);
    });

    test('LV A / LV B selon le code', () {
      expect(lyceeSubjectOf('AGL1', 'ANGLAIS LV1'), LyceeSubject.lva);
      expect(lyceeSubjectOf('CHI2', 'CHINOIS LV2'), LyceeSubject.lvb);
      expect(lyceeSubjectOf('ESP2', 'ESPAGNOL'), LyceeSubject.lvb);
    });

    test('matière inconnue', () {
      expect(lyceeSubjectOf('XYZ', 'ATELIER'), LyceeSubject.autre);
    });
  });

  test('coefficient ajusté prioritaire sur le défaut', () {
    expect(lyceeCoefOf(LyceeSubject.maths, const {}), 4);
    expect(
      lyceeCoefOf(LyceeSubject.maths, const {LyceeSubject.maths: 6}),
      6,
    );
  });

  group('generalAverageOf avec coefficients de matière', () {
    final grades = [g('MATHS', '16'), g('EMC', '8')];

    test('sans poids : moyenne simple des matières', () {
      expect(generalAverageOf(grades), 12);
    });

    test('pondérée : (16×4 + 8×0,5) / 4,5', () {
      final avg = generalAverageOf(
        grades,
        subjectWeight: (code) =>
            lyceeCoefOf(lyceeSubjectOf(code, code), const {}),
      );
      expect(avg, closeTo((16 * 4 + 8 * 0.5) / 4.5, 1e-9));
    });

    test('poids nul : matière ignorée', () {
      final avg = generalAverageOf(
        grades,
        subjectWeight: (code) => code == 'EMC' ? 0 : 1,
      );
      expect(avg, 16);
    });

    test('tous les poids nuls : pas de moyenne', () {
      expect(generalAverageOf(grades, subjectWeight: (_) => 0), isNull);
    });

    test('la courbe finit sur la moyenne pondérée', () {
      double weight(String code) =>
          lyceeCoefOf(lyceeSubjectOf(code, code), const {});
      final points = averageEvolution(grades, subjectWeight: weight);
      expect(points.last.value,
          closeTo(generalAverageOf(grades, subjectWeight: weight)!, 1e-9));
    });
  });
}
