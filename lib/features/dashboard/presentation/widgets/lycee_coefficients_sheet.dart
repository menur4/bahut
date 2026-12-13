import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/chanel_theme.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../grades/data/models/grade_model.dart';
import '../../../grades/domain/lycee_coefficients.dart';
import '../../../grades/presentation/providers/grades_provider.dart';
import '../../../grades/presentation/providers/lycee_average_provider.dart';

/// Ouvre l'éditeur des coefficients « façon seconde »
void showLyceeCoefficientsSheet(BuildContext context, WidgetRef ref) {
  final palette = ref.read(currentPaletteProvider);
  showModalBottomSheet(
    context: context,
    backgroundColor: palette.backgroundCard,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius:
          BorderRadius.vertical(top: Radius.circular(ChanelTheme.radiusLg)),
    ),
    builder: (_) => const _LyceeCoefficientsSheet(),
  );
}

class _LyceeCoefficientsSheet extends ConsumerWidget {
  const _LyceeCoefficientsSheet();

  static const double _step = 0.5;
  static const double _max = 10;

  static String _fmt(double v) => v == v.roundToDouble()
      ? v.toStringAsFixed(0)
      : v.toStringAsFixed(1).replaceAll('.', ',');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = ref.watch(currentPaletteProvider);
    final overrides = ref.watch(lyceeCoefficientsProvider);
    final notifier = ref.read(lyceeCoefficientsProvider.notifier);
    final gradesState = ref.watch(gradesStateProvider);

    // Matières de l'élève regroupées par matière de seconde
    final present = <LyceeSubject, Set<String>>{};
    for (final g in gradesState.grades) {
      final name =
          gradesState.baseSubjectInfos[g.codeMatiere]?.name ?? g.mainSubjectName;
      present
          .putIfAbsent(lyceeSubjectOf(g.codeMatiere, name), () => {})
          .add(name);
    }
    final subjects = LyceeSubject.values.where(present.containsKey).toList();

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Coefficients façon seconde',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Il n\'y a pas de coefficients officiels en seconde : '
                    'chaque lycée fixe les siens. Par défaut, chaque matière '
                    'compte selon ses heures de cours par semaine en seconde '
                    'générale. Ajuste-les selon le lycée visé '
                    '(0 = matière ignorée).',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final subject in subjects)
                    _CoefRow(
                      title: subject.label,
                      subtitle: [
                        present[subject]!.join(', '),
                        if (subject.collegeOnly) 'pas en seconde générale',
                      ].join(' · '),
                      value: lyceeCoefOf(subject, overrides),
                      isDefault: !overrides.containsKey(subject),
                      valueLabel: _fmt(lyceeCoefOf(subject, overrides)),
                      onMinus: () {
                        final v = lyceeCoefOf(subject, overrides);
                        if (v > 0) notifier.setCoef(subject, v - _step);
                      },
                      onPlus: () {
                        final v = lyceeCoefOf(subject, overrides);
                        if (v < _max) notifier.setCoef(subject, v + _step);
                      },
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: TextButton(
                onPressed: overrides.isEmpty ? null : notifier.reset,
                child: const Text('Revenir aux coefficients par défaut'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoefRow extends ConsumerWidget {
  final String title;
  final String subtitle;
  final double value;
  final bool isDefault;
  final String valueLabel;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  const _CoefRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.isDefault,
    required this.valueLabel,
    required this.onMinus,
    required this.onPlus,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = ref.watch(currentPaletteProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: palette.textMuted),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: value > 0 ? onMinus : null,
            icon: const Icon(Icons.remove_circle_outline),
            color: palette.textSecondary,
            tooltip: 'Diminuer le coefficient de $title',
          ),
          SizedBox(
            width: 36,
            child: Text(
              valueLabel,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: isDefault ? palette.textPrimary : palette.primary,
              ),
            ),
          ),
          IconButton(
            onPressed: onPlus,
            icon: const Icon(Icons.add_circle_outline),
            color: palette.textSecondary,
            tooltip: 'Augmenter le coefficient de $title',
          ),
        ],
      ),
    );
  }
}
