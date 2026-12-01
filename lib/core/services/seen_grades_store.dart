import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';

/// Notes déjà vues (déjà notifiées), mémorisées PAR ÉLÈVE.
///
/// Une liste commune faisait passer toutes les notes d'un autre élève pour
/// « nouvelles » lors d'un changement de compte ou d'enfant (notification
/// groupée, écran « Nouvelles notes » pollué).
///
/// Sans dépendance à Riverpod : utilisable depuis l'isolate WorkManager.
class SeenGradesStore {
  SeenGradesStore._();

  static String _key(int studentId) =>
      '${AppConstants.prefSeenGradeIds}_$studentId';

  /// Notes déjà vues pour [studentId], ou `null` si c'est la première
  /// synchronisation de cet élève (rien ne doit alors être notifié).
  ///
  /// [currentIds] sert à la migration de l'ancienne liste commune : elle n'est
  /// reprise que si elle contient des notes de cet élève.
  static Future<Set<int>?> read(
    SharedPreferences prefs,
    int studentId,
    Set<int> currentIds,
  ) async {
    final json = prefs.getString(_key(studentId));
    if (json != null) return _decode(json);

    // Migration de l'ancienne liste commune (≤ 1.5.2)
    final legacyJson = prefs.getString(AppConstants.prefSeenGradeIds);
    if (legacyJson == null) return null;
    final legacy = _decode(legacyJson);
    if (legacy.intersection(currentIds).isEmpty) {
      // Liste d'un autre élève : ne pas l'attribuer à celui-ci
      return null;
    }
    await write(prefs, studentId, legacy);
    await prefs.remove(AppConstants.prefSeenGradeIds);
    return legacy;
  }

  static Future<void> write(
    SharedPreferences prefs,
    int studentId,
    Set<int> ids,
  ) async {
    await prefs.setString(_key(studentId), jsonEncode(ids.toList()));
  }

  static Set<int> _decode(String json) {
    try {
      return Set<int>.from((jsonDecode(json) as List).map((e) => e as int));
    } catch (_) {
      return <int>{};
    }
  }
}
