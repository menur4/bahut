import 'package:flutter/material.dart';

import '../../../../core/theme/app_themes.dart';
import '../../data/models/grade_model.dart';

/// Sélecteur de période (trimestre)
class PeriodSelector extends StatelessWidget {
  final List<PeriodModel> periods;
  final String? selectedPeriod;
  final ValueChanged<String?> onPeriodChanged;
  final AppColorPalette? palette;

  const PeriodSelector({
    super.key,
    required this.periods,
    required this.selectedPeriod,
    required this.onPeriodChanged,
    this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette ?? AppThemes.sauge;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: periods.map((period) {
          final isSelected = period.codePeriode == selectedPeriod;

          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Semantics(
              button: true,
              selected: isSelected,
              child: GestureDetector(
                onTap: () => onPeriodChanged(period.codePeriode),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 44,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: BoxDecoration(
                    color: isSelected ? p.primary : p.backgroundCard,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: isSelected
                          ? p.primary
                          : p.borderLight.withValues(alpha: 0.8),
                    ),
                  ),
                  child: Text(
                    period.periode,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? p.textInverse : p.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
