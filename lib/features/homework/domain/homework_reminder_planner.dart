import '../data/models/homework_model.dart';

/// Un rappel à programmer
class PlannedReminder {
  final DateTime when;
  final String title;
  final String body;
  final bool isTest;

  const PlannedReminder({
    required this.when,
    required this.title,
    required this.body,
    required this.isTest,
  });

  @override
  String toString() => 'PlannedReminder($when, $title, $body)';
}

/// Heure d'envoi des rappels (la veille / J-2)
const int reminderHour = 18;

/// Calcule les rappels à programmer à partir des devoirs.
///
/// - Devoirs (hors contrôles) : UNE notification la veille à 18 h, regroupant
///   les matières du lendemain.
/// - Contrôles : une notification 2 jours avant et une la veille, à 18 h,
///   regroupant les contrôles du même jour.
/// - Les devoirs effectués et les rappels déjà passés sont ignorés.
///
/// Fonction pure (sans effet de bord) pour pouvoir être testée.
List<PlannedReminder> planHomeworkReminders(
  List<HomeworkModel> homeworks, {
  required bool homeworkReminders,
  required bool testReminders,
  required DateTime now,
}) {
  if (!homeworkReminders && !testReminders) return const [];

  // Regrouper les matières par jour d'échéance
  final homeworkByDay = <DateTime, List<String>>{};
  final testsByDay = <DateTime, List<String>>{};

  for (final hw in homeworks) {
    if (hw.effectue) continue;
    final due = hw.dueDate;
    if (due == null) continue;
    final day = DateTime(due.year, due.month, due.day);
    final subject = _subjectOf(hw);
    final target = hw.isInterrogation ? testsByDay : homeworkByDay;
    final subjects = target.putIfAbsent(day, () => []);
    if (!subjects.contains(subject)) subjects.add(subject);
  }

  final reminders = <PlannedReminder>[];

  DateTime at(DateTime day, int daysBefore) =>
      DateTime(day.year, day.month, day.day - daysBefore, reminderHour);

  if (homeworkReminders) {
    for (final entry in homeworkByDay.entries) {
      final when = at(entry.key, 1);
      if (!when.isAfter(now)) continue;
      final n = entry.value.length;
      reminders.add(PlannedReminder(
        when: when,
        title: n == 1 ? '📚 Devoir pour demain' : '📚 $n devoirs pour demain',
        body: _joinSubjects(entry.value),
        isTest: false,
      ));
    }
  }

  if (testReminders) {
    for (final entry in testsByDay.entries) {
      final n = entry.value.length;
      final subjects = _joinSubjects(entry.value);
      final label = n == 1 ? 'Contrôle' : '$n contrôles';

      final twoDaysBefore = at(entry.key, 2);
      if (twoDaysBefore.isAfter(now)) {
        reminders.add(PlannedReminder(
          when: twoDaysBefore,
          title: '📝 $label dans 2 jours',
          body: '$subjects — pensez à réviser',
          isTest: true,
        ));
      }

      final dayBefore = at(entry.key, 1);
      if (dayBefore.isAfter(now)) {
        reminders.add(PlannedReminder(
          when: dayBefore,
          title: '📝 $label demain',
          body: subjects,
          isTest: true,
        ));
      }
    }
  }

  reminders.sort((a, b) => a.when.compareTo(b.when));
  return reminders;
}

String _subjectOf(HomeworkModel hw) {
  final subject = hw.matiere?.trim();
  if (subject == null || subject.isEmpty) return 'Devoir';
  // « MATHEMATIQUES » → « Mathematiques »
  if (subject == subject.toUpperCase()) {
    return subject[0] + subject.substring(1).toLowerCase();
  }
  return subject;
}

/// « Maths », « Maths et Anglais », « Maths, Français et Anglais »
String _joinSubjects(List<String> subjects) {
  if (subjects.length <= 1) return subjects.join();
  return '${subjects.sublist(0, subjects.length - 1).join(', ')} et ${subjects.last}';
}
