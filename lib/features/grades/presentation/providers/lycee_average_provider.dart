import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/grade_model.dart';
import '../../domain/lycee_coefficients.dart';
import 'grades_provider.dart';

const String _averageModeKey = 'average_mode';
const String _lyceeCoefficientsKey = 'lycee_coefficients';

/// Mode de calcul de la moyenne affichée sur l'accueil
enum AverageMode {
  /// Calcul actuel : toutes les matières pèsent autant
  college,

  /// Projection avec les coefficients « façon seconde »
  seconde,
}

/// Mode affiché (Collège / Seconde), mémorisé
final averageModeProvider =
    StateNotifierProvider<AverageModeNotifier, AverageMode>(
  (ref) => AverageModeNotifier(),
);

class AverageModeNotifier extends StateNotifier<AverageMode> {
  AverageModeNotifier() : super(AverageMode.college) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(_averageModeKey);
      final mode = AverageMode.values.where((m) => m.name == name).firstOrNull;
      if (mode != null && mounted) state = mode;
    } catch (e) {
      debugPrint('[LYCEE] Erreur chargement mode: $e');
    }
  }

  Future<void> setMode(AverageMode mode) async {
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_averageModeKey, mode.name);
    } catch (e) {
      debugPrint('[LYCEE] Erreur sauvegarde mode: $e');
    }
  }
}

/// Coefficients ajustés par l'utilisateur (seules les valeurs modifiées ;
/// les autres matières gardent leur coefficient par défaut)
final lyceeCoefficientsProvider = StateNotifierProvider<
    LyceeCoefficientsNotifier, Map<LyceeSubject, double>>(
  (ref) => LyceeCoefficientsNotifier(),
);

class LyceeCoefficientsNotifier
    extends StateNotifier<Map<LyceeSubject, double>> {
  LyceeCoefficientsNotifier() : super(const {}) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_lyceeCoefficientsKey);
      if (raw == null) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final loaded = <LyceeSubject, double>{};
      for (final entry in decoded.entries) {
        final subject =
            LyceeSubject.values.where((s) => s.name == entry.key).firstOrNull;
        final value = entry.value;
        if (subject != null && value is num) {
          loaded[subject] = value.toDouble();
        }
      }
      if (mounted) state = loaded;
    } catch (e) {
      debugPrint('[LYCEE] Erreur chargement coefficients: $e');
    }
  }

  /// Fixe le coefficient d'une matière (0 = matière ignorée)
  Future<void> setCoef(LyceeSubject subject, double value) async {
    final next = Map<LyceeSubject, double>.of(state);
    if (value == subject.defaultCoef) {
      next.remove(subject);
    } else {
      next[subject] = value;
    }
    state = next;
    await _save();
  }

  /// Revient aux coefficients par défaut
  Future<void> reset() async {
    state = const {};
    await _save();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (state.isEmpty) {
        await prefs.remove(_lyceeCoefficientsKey);
      } else {
        await prefs.setString(
          _lyceeCoefficientsKey,
          jsonEncode(state.map((k, v) => MapEntry(k.name, v))),
        );
      }
    } catch (e) {
      debugPrint('[LYCEE] Erreur sauvegarde coefficients: $e');
    }
  }
}

/// Poids de chaque matière (par codeMatiere) selon les coefficients seconde
final lyceeSubjectWeightProvider =
    Provider<double Function(String codeMatiere)>((ref) {
  final overrides = ref.watch(lyceeCoefficientsProvider);
  final names = ref.watch(
    gradesStateProvider.select((s) => s.baseSubjectInfos),
  );
  final grades = ref.watch(gradesStateProvider.select((s) => s.grades));
  // Libellé de repli si la matière n'a pas d'info de discipline
  final fallbackNames = <String, String>{
    for (final g in grades) g.codeMatiere: g.mainSubjectName,
  };
  return (code) {
    final name = names[code]?.name ?? fallbackNames[code] ?? '';
    return lyceeCoefOf(lyceeSubjectOf(code, name), overrides);
  };
});
