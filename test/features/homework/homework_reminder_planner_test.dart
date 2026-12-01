import 'package:calcul_moyenne/features/homework/data/models/homework_model.dart';
import 'package:calcul_moyenne/features/homework/domain/homework_reminder_planner.dart';
import 'package:flutter_test/flutter_test.dart';

HomeworkModel hw(
  String matiere,
  String pourLe, {
  bool test = false,
  bool done = false,
}) =>
    HomeworkModel(
      matiere: matiere,
      pourLe: pourLe,
      interrogation: test ? 'true' : null,
      effectue: done,
    );

void main() {
  // Lundi 1er décembre 2026, 10 h
  final now = DateTime(2026, 12, 1, 10);

  List<PlannedReminder> plan(
    List<HomeworkModel> list, {
    bool homework = true,
    bool tests = true,
    DateTime? at,
  }) =>
      planHomeworkReminders(
        list,
        homeworkReminders: homework,
        testReminders: tests,
        now: at ?? now,
      );

  test('un rappel groupé la veille à 18 h pour les devoirs du même jour', () {
    final r = plan([
      hw('Maths', '2026-12-03'),
      hw('Anglais', '2026-12-03'),
      hw('Français', '2026-12-03'),
    ]);
    expect(r, hasLength(1));
    expect(r.single.when, DateTime(2026, 12, 2, 18));
    expect(r.single.title, '📚 3 devoirs pour demain');
    expect(r.single.body, 'Maths, Anglais et Français');
    expect(r.single.isTest, isFalse);
  });

  test('une même matière n\'est citée qu\'une fois', () {
    final r = plan([hw('Maths', '2026-12-03'), hw('Maths', '2026-12-03')]);
    expect(r.single.title, '📚 Devoir pour demain');
    expect(r.single.body, 'Maths');
  });

  test('contrôle : rappel 2 jours avant et la veille', () {
    final r = plan([hw('Histoire', '2026-12-05', test: true)]);
    expect(r.map((e) => e.when), [
      DateTime(2026, 12, 3, 18),
      DateTime(2026, 12, 4, 18),
    ]);
    expect(r.first.title, '📝 Contrôle dans 2 jours');
    expect(r.last.title, '📝 Contrôle demain');
    expect(r.every((e) => e.isTest), isTrue);
  });

  test('un contrôle n\'est pas compté comme devoir', () {
    final r = plan(
      [hw('Histoire', '2026-12-05', test: true)],
      tests: false,
    );
    expect(r, isEmpty);
  });

  test('les devoirs effectués et les rappels passés sont ignorés', () {
    final r = plan([
      hw('Maths', '2026-12-03', done: true),
      hw('SVT', '2026-12-01'), // rappel la veille déjà passé
      hw('Physique', '2026-12-02'), // rappel ce soir 18 h : à venir
    ]);
    expect(r.single.body, 'Physique');
    expect(r.single.when, DateTime(2026, 12, 1, 18));
  });

  test('après 18 h, le rappel du soir même n\'est plus programmé', () {
    final r = plan([hw('Physique', '2026-12-02')], at: DateTime(2026, 12, 1, 19));
    expect(r, isEmpty);
  });

  test('changement de mois géré (veille d\'un 1er)', () {
    final r = plan([hw('Maths', '2027-01-01')]);
    expect(r.single.when, DateTime(2026, 12, 31, 18));
  });

  test('tout désactivé : aucun rappel', () {
    final r = plan([hw('Maths', '2026-12-03')], homework: false, tests: false);
    expect(r, isEmpty);
  });

  test('matière en majuscules mise en forme', () {
    final r = plan([hw('MATHEMATIQUES', '2026-12-03')]);
    expect(r.single.body, 'Mathematiques');
  });
}
