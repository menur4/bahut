import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/services/share_service.dart';
import '../../../../core/theme/app_themes.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/utils/text_format.dart';
import '../../../../shared/widgets/soft_ui.dart';
import '../../../../shared/widgets/subject_icon.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../grades/presentation/providers/grades_provider.dart';
import '../../../grades/presentation/widgets/period_selector.dart';
import '../../domain/services/average_calculator.dart';

/// Partage le bulletin
Future<void> _shareBulletin(
  BuildContext context,
  WidgetRef ref, {
  required String childName,
  required String periodName,
  required double generalAverage,
  required Map<String, SubjectAverage> subjectAverages,
}) async {
  final box = context.findRenderObject() as RenderBox?;
  final shareService = ref.read(shareServiceProvider);

  // Convertir les moyennes par matière
  final averagesMap = <String, double>{};
  final namesMap = <String, String>{};
  for (final entry in subjectAverages.entries) {
    if (entry.value.average != null) {
      averagesMap[entry.key] = entry.value.average!;
      namesMap[entry.key] = entry.value.subjectName;
    }
  }

  await shareService.shareBulletin(
    childName: childName,
    periodName: periodName,
    generalAverage: generalAverage,
    subjectAverages: averagesMap,
    subjectNames: namesMap,
    sharePositionOrigin: box != null
        ? box.localToGlobal(Offset.zero) & box.size
        : null,
  );
}

/// Écran des moyennes (standalone, depuis le raccourci du dashboard)
class AveragesScreen extends ConsumerWidget {
  const AveragesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = ref.watch(currentPaletteProvider);
    final gradesState = ref.watch(gradesStateProvider);
    final selectedChild = ref.watch(authStateProvider).selectedChild;

    final generalAverage = AverageCalculator.calculateGeneralAverage(
      gradesState.filteredGrades,
    );
    final subjectAverages = AverageCalculator.calculateSubjectAverages(
      gradesState.gradesBySubject,
    );

    return SubPageScaffold(
      title: 'Moyennes',
      palette: palette,
      onBack: () => context.canPop() ? context.pop() : context.go('/dashboard'),
      action: generalAverage != null && subjectAverages.isNotEmpty
          ? RoundIconButton(
              icon: Icons.ios_share_rounded,
              palette: palette,
              tooltip: 'Partager le bulletin',
              onPressed: () => _shareBulletin(
                context,
                ref,
                childName: selectedChild?.prenom ?? 'Élève',
                periodName: gradesState.selectedPeriodName ?? 'Période',
                generalAverage: generalAverage,
                subjectAverages: subjectAverages,
              ),
            )
          : null,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (gradesState.periods.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: PeriodSelector(
                periods: gradesState.periods,
                selectedPeriod: gradesState.selectedPeriod,
                onPeriodChanged: (period) {
                  ref.read(gradesStateProvider.notifier).selectPeriod(period);
                },
                palette: palette,
              ),
            ),
          const Expanded(child: AveragesScreenContent()),
        ],
      ),
    );
  }
}

/// Contenu de l'écran moyennes (réutilisable dans tabs)
class AveragesScreenContent extends ConsumerWidget {
  const AveragesScreenContent({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = ref.watch(currentPaletteProvider);
    final gradesState = ref.watch(gradesStateProvider);

    final generalAverage = AverageCalculator.calculateGeneralAverage(
      gradesState.filteredGrades,
    );
    final subjectAverages = AverageCalculator.calculateSubjectAverages(
      gradesState.gradesBySubject,
    );

    if (gradesState.filteredGrades.isEmpty) {
      return Center(
        child: Text(
          'Aucune note pour cette période',
          style: TextStyle(fontSize: 15, color: palette.textSecondary),
        ),
      );
    }

    // Code matière de chaque matière (pour l'icône)
    final codes = {
      for (final e in gradesState.gradesBySubject.entries)
        e.key: e.value.isNotEmpty ? e.value.first.codeMatiere : '',
    };
    final ranked = subjectAverages.values
        .where((s) => s.average != null)
        .toList()
      ..sort((a, b) => b.average!.compareTo(a.average!));

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        _SummaryCard(
          average: generalAverage,
          best: ranked.isNotEmpty ? ranked.first : null,
          weakest: ranked.length > 1 ? ranked.last : null,
          subjectCount: subjectAverages.length,
          gradeCount: subjectAverages.values
              .fold(0, (sum, s) => sum + s.gradesCount),
          palette: palette,
        ),
        const SizedBox(height: 24),
        SectionTitle(title: 'Par matière', palette: palette),
        const SizedBox(height: 12),
        for (final entry in subjectAverages.entries)
          _SubjectAverageCard(
            subjectAverage: entry.value,
            code: codes[entry.key] ?? '',
            palette: palette,
          ),
      ],
    );
  }
}

String _fmt(double v, [int digits = 2]) =>
    v.toStringAsFixed(digits).replaceAll('.', ',');

/// Synthèse : anneau de la moyenne générale + légende
class _SummaryCard extends StatelessWidget {
  final double? average;
  final SubjectAverage? best;
  final SubjectAverage? weakest;
  final int subjectCount;
  final int gradeCount;
  final AppColorPalette palette;

  const _SummaryCard({
    required this.average,
    required this.best,
    required this.weakest,
    required this.subjectCount,
    required this.gradeCount,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final color =
        average != null ? palette.gradeColor(average!) : palette.textMuted;

    return SoftCard(
      palette: palette,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Moyenne générale',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              // Anneau
              SizedBox(
                width: 124,
                height: 124,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: average != null
                            ? (average! / 20).clamp(0.0, 1.0)
                            : 0,
                        strokeWidth: 12,
                        strokeCap: StrokeCap.round,
                        backgroundColor:
                            palette.textPrimary.withValues(alpha: 0.06),
                        valueColor: AlwaysStoppedAnimation(color),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          average != null ? _fmt(average!) : '--',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: palette.textPrimary,
                          ),
                        ),
                        Text(
                          'sur 20',
                          style: TextStyle(
                            fontSize: 13,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              // Légende
              Expanded(
                child: Column(
                  children: [
                    if (best != null)
                      _LegendRow(
                        color: palette.success,
                        label: prettySubject(best!.subjectName),
                        value: _fmt(best!.average!, 1),
                        caption: 'Meilleure',
                        palette: palette,
                      ),
                    if (weakest != null)
                      _LegendRow(
                        color: palette.secondary,
                        label: prettySubject(weakest!.subjectName),
                        value: _fmt(weakest!.average!, 1),
                        caption: 'À renforcer',
                        palette: palette,
                      ),
                    _LegendRow(
                      color: palette.primary,
                      label: 'Matières',
                      value: '$subjectCount',
                      palette: palette,
                    ),
                    _LegendRow(
                      color: palette.accent,
                      label: 'Notes',
                      value: '$gradeCount',
                      palette: palette,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  final Color color;
  final String label;
  final String value;
  final String? caption;
  final AppColorPalette palette;

  const _LegendRow({
    required this.color,
    required this.label,
    required this.value,
    this.caption,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (caption != null)
                  Text(
                    caption!,
                    style: TextStyle(fontSize: 11, color: palette.textTertiary),
                  ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: palette.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Carte de moyenne par matière (icône, moyenne, barre de progression)
class _SubjectAverageCard extends StatelessWidget {
  final SubjectAverage subjectAverage;
  final String code;
  final AppColorPalette palette;

  const _SubjectAverageCard({
    required this.subjectAverage,
    required this.code,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final average = subjectAverage.average;
    final color = average != null ? palette.gradeColor(average) : palette.textMuted;
    final visual = subjectVisual(code, subjectAverage.subjectName, palette);
    final diff = subjectAverage.differenceWithClass;
    final count = subjectAverage.gradesCount;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SoftCard(
        palette: palette,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                TintedIcon(icon: visual.icon, color: visual.color, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        prettySubject(subjectAverage.subjectName),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                      Text(
                        '$count note${count > 1 ? 's' : ''}',
                        style: TextStyle(
                          fontSize: 13,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  average != null ? _fmt(average) : '--',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                Text(
                  ' /20',
                  style: TextStyle(fontSize: 13, color: palette.textTertiary),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: average != null ? (average / 20).clamp(0.0, 1.0) : 0,
                minHeight: 8,
                backgroundColor: palette.textPrimary.withValues(alpha: 0.06),
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
            if (subjectAverage.classAverage != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.groups_outlined, size: 15, color: palette.textTertiary),
                  const SizedBox(width: 4),
                  Text(
                    'Classe ${_fmt(subjectAverage.classAverage!, 1)}',
                    style: TextStyle(fontSize: 13, color: palette.textTertiary),
                  ),
                  if (diff != null) ...[
                    const SizedBox(width: 6),
                    Text(
                      '${diff >= 0 ? '+' : '−'}${_fmt(diff.abs(), 1)}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: diff >= 0 ? palette.success : palette.error,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
