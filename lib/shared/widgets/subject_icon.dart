import 'package:flutter/material.dart';

import '../../core/theme/app_themes.dart';

/// Icône et couleur d'une matière, devinées depuis son code / libellé
/// École Directe (MATHS, FRANC, HI-GE, AGL1, PH-CH, SVT, EPS…).
({IconData icon, Color color}) subjectVisual(
  String code,
  String name,
  AppColorPalette palette,
) {
  final key = '${code.toUpperCase()} ${name.toUpperCase()}';
  bool has(List<String> words) => words.any(key.contains);

  // Sport avant physique (« ED. PHYSIQUE & SPORT. »)
  if (has(['EPS', 'SPORT'])) return (icon: Icons.sports_basketball_outlined, color: palette.warning);
  if (has(['MATH'])) return (icon: Icons.calculate_outlined, color: palette.primary);
  if (has(['FRAN', 'LETTR', 'LATIN', 'GREC'])) {
    return (icon: Icons.menu_book_outlined, color: palette.secondary);
  }
  if (has(['AGL', 'ANGL', 'ALL', 'ESP', 'CHI', 'ITA', 'LV1', 'LV2', 'LANG'])) {
    return (icon: Icons.translate_rounded, color: palette.info);
  }
  if (has(['HI-GE', 'HIST', 'GEO'])) return (icon: Icons.public_rounded, color: palette.accent);
  if (has(['EMC', 'MORAL', 'CIVI'])) return (icon: Icons.balance_rounded, color: palette.accent);
  if (has(['PH-CH', 'PHYS', 'CHIM'])) return (icon: Icons.science_outlined, color: palette.info);
  if (has(['SVT', 'VIE ET', 'BIOL'])) return (icon: Icons.eco_outlined, color: palette.success);
  if (has(['TECH', 'NSI', 'INFO'])) return (icon: Icons.memory_rounded, color: palette.primary);
  if (has(['A-PLA', 'ARTS', 'PLAST'])) return (icon: Icons.palette_outlined, color: palette.secondary);
  if (has(['MUS'])) return (icon: Icons.music_note_rounded, color: palette.secondary);
  if (has(['VISCO', 'VIE SCOL'])) return (icon: Icons.badge_outlined, color: palette.textTertiary);
  if (has(['DECOUV', 'DÉCOUV', 'PROF'])) return (icon: Icons.work_outline_rounded, color: palette.accent);
  return (icon: Icons.school_outlined, color: palette.primary);
}
