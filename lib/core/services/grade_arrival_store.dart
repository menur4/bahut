import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Mémorise le moment où chaque note est apparue dans l'application.
///
/// École Directe ne fournit que la date du devoir (`date`) et la date de
/// saisie (`dateSaisie`, sans heure). Pour afficher les notes « dans l'ordre
/// où elles sont arrivées », on enregistre l'instant où l'app (premier plan
/// ou tâche d'arrière-plan) a détecté chaque nouvelle note.
///
/// Sans dépendance à Riverpod : utilisable depuis l'isolate WorkManager.
class GradeArrivalStore {
  GradeArrivalStore._();

  static const String _arrivalsKey = 'grade_arrival_times';
  static const String _lastViewedKey = 'new_grades_last_viewed';

  /// Nombre maximal d'entrées conservées (les plus anciennes sont purgées)
  static const int _maxEntries = 500;

  /// Lit les dates d'arrivée connues (id de note → instant de détection)
  static Map<int, DateTime> readArrivals(SharedPreferences prefs) {
    final json = prefs.getString(_arrivalsKey);
    if (json == null) return {};
    try {
      final raw = jsonDecode(json) as Map<String, dynamic>;
      return raw.map(
        (k, v) => MapEntry(
          int.parse(k),
          DateTime.fromMillisecondsSinceEpoch(v as int),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  /// Enregistre l'arrivée des notes [ids] (les notes déjà connues sont ignorées)
  static Future<void> recordArrivals(
    SharedPreferences prefs,
    Iterable<int> ids, {
    DateTime? at,
  }) async {
    if (ids.isEmpty) return;
    final arrivals = readArrivals(prefs);
    final now = at ?? DateTime.now();
    var changed = false;
    for (final id in ids) {
      if (!arrivals.containsKey(id)) {
        arrivals[id] = now;
        changed = true;
      }
    }
    if (!changed) return;

    // Purger les plus anciennes au-delà de la limite
    var entries = arrivals.entries.toList();
    if (entries.length > _maxEntries) {
      entries.sort((a, b) => b.value.compareTo(a.value));
      entries = entries.take(_maxEntries).toList();
    }

    await prefs.setString(
      _arrivalsKey,
      jsonEncode({
        for (final e in entries)
          e.key.toString(): e.value.millisecondsSinceEpoch,
      }),
    );
  }

  /// Dernière ouverture de l'écran « Nouvelles notes »
  static DateTime? readLastViewed(SharedPreferences prefs) {
    final ms = prefs.getInt(_lastViewedKey);
    return ms != null ? DateTime.fromMillisecondsSinceEpoch(ms) : null;
  }

  static Future<void> writeLastViewed(
    SharedPreferences prefs,
    DateTime time,
  ) async {
    await prefs.setInt(_lastViewedKey, time.millisecondsSinceEpoch);
  }
}
