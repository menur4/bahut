import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_themes.dart';
import '../../../../core/theme/chanel_theme.dart';
import '../../../grades/presentation/providers/lycee_average_provider.dart';
import '../../domain/average_evolution.dart';

/// Carte « Moyenne générale » du dashboard : chiffre, tendance sur 30 jours
/// et courbe d'évolution dans le trimestre.
///
/// Swipe horizontal pour changer de trimestre ; tap sur l'objectif pour le
/// définir. Bascule Collège / Seconde : projection de la moyenne avec les
/// coefficients « façon seconde ».
class AverageTrendCard extends StatelessWidget {
  final double? average;
  final String? periodName;
  final double? goal;
  final List<AveragePoint> evolution;
  final AppColorPalette palette;
  final VoidCallback onSetGoal;
  final VoidCallback? onPreviousPeriod;
  final VoidCallback? onNextPeriod;
  final int? periodIndex;
  final int periodCount;
  final AverageMode mode;
  final ValueChanged<AverageMode> onModeChanged;
  final VoidCallback onEditCoefficients;

  const AverageTrendCard({
    super.key,
    required this.average,
    required this.periodName,
    required this.goal,
    required this.evolution,
    required this.palette,
    required this.onSetGoal,
    this.onPreviousPeriod,
    this.onNextPeriod,
    this.periodIndex,
    this.periodCount = 0,
    required this.mode,
    required this.onModeChanged,
    required this.onEditCoefficients,
  });

  static String _fmt(double v, {int digits = 2}) =>
      v.toStringAsFixed(digits).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final accent =
        average != null ? palette.gradeColor(average!) : palette.primary;
    final trend = averageTrend(evolution, now: DateTime.now());

    return GestureDetector(
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity;
        if (v == null) return;
        if (v < -200) onNextPeriod?.call();
        if (v > 200) onPreviousPeriod?.call();
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
        decoration: BoxDecoration(
          color: palette.backgroundCard,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: palette.borderLight.withValues(alpha: 0.6)),
          boxShadow: [
            BoxShadow(
              color: palette.textPrimary.withValues(alpha: 0.06),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Titre + badge de tendance
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    [
                      mode == AverageMode.seconde
                          ? 'Projection seconde'
                          : 'Moyenne générale',
                      ?periodName,
                    ].join(' · '),
                    style: TextStyle(
                      fontSize: 14,
                      color: palette.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (trend != null) ...[
                  const SizedBox(width: ChanelTheme.spacing2),
                  _TrendPill(
                    delta: trend.delta,
                    sinceStart: trend.sinceStart,
                    palette: palette,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),

            // Gros chiffre
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  average != null ? _fmt(average!) : '--',
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                    letterSpacing: -1,
                    height: 1.1,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '/20',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),

            const SizedBox(height: ChanelTheme.spacing2),

            // Bascule Collège / Seconde (+ accès aux coefficients)
            Row(
              children: [
                _ModeToggle(
                  mode: mode,
                  onChanged: onModeChanged,
                  palette: palette,
                ),
                const Spacer(),
                if (mode == AverageMode.seconde)
                  TextButton.icon(
                    onPressed: onEditCoefficients,
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: const Text('Coefficients'),
                    style: TextButton.styleFrom(
                      foregroundColor: palette.primary,
                      minimumSize: const Size(44, 44),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: ChanelTheme.spacing2),

            // Courbe
            SizedBox(
              height: 130,
              child: evolution.length >= 2
                  ? _EvolutionChart(
                      points: evolution,
                      goal: goal,
                      accent: accent,
                      palette: palette,
                    )
                  : Center(
                      child: Text(
                        'La courbe apparaîtra après quelques notes',
                        style: TextStyle(
                          fontSize: 13,
                          color: palette.textMuted,
                        ),
                      ),
                    ),
            ),

            const SizedBox(height: ChanelTheme.spacing2),

            // Objectif + navigation entre trimestres
            Row(
              children: [
                _GoalChip(
                  goal: goal,
                  average: average,
                  palette: palette,
                  onTap: onSetGoal,
                ),
                const Spacer(),
                if (periodCount > 1)
                  _PeriodDots(
                    index: periodIndex,
                    count: periodCount,
                    canPrevious: onPreviousPeriod != null,
                    canNext: onNextPeriod != null,
                    onPrevious: onPreviousPeriod,
                    onNext: onNextPeriod,
                    palette: palette,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Bascule compacte « Collège | Seconde »
class _ModeToggle extends StatelessWidget {
  final AverageMode mode;
  final ValueChanged<AverageMode> onChanged;
  final AppColorPalette palette;

  const _ModeToggle({
    required this.mode,
    required this.onChanged,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    Widget option(AverageMode value, String label) {
      final selected = mode == value;
      return Semantics(
        button: true,
        selected: selected,
        label: 'Moyenne $label',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: selected ? palette.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(ChanelTheme.radiusFull),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? palette.textInverse
                        : palette.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: palette.textPrimary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(ChanelTheme.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          option(AverageMode.college, 'Collège'),
          option(AverageMode.seconde, 'Seconde'),
        ],
      ),
    );
  }
}

/// Pastille « ↗ +0,42 en 30 j »
class _TrendPill extends StatelessWidget {
  final double delta;
  final bool sinceStart;
  final AppColorPalette palette;

  const _TrendPill({
    required this.delta,
    required this.sinceStart,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final stable = delta.abs() < 0.05;
    final up = delta > 0;
    final color = stable
        ? palette.textSecondary
        : up
            ? palette.success
            : palette.error;
    final icon = stable
        ? Icons.trending_flat_rounded
        : up
            ? Icons.trending_up_rounded
            : Icons.trending_down_rounded;
    final value = stable
        ? 'Stable'
        : '${up ? '+' : '−'}${AverageTrendCard._fmt(delta.abs())}';
    final suffix = sinceStart ? ' ce trimestre' : ' en 30 j';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(ChanelTheme.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            stable ? value : '$value$suffix',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Courbe lissée avec dégradé, point final et bulle de valeur
class _EvolutionChart extends StatelessWidget {
  final List<AveragePoint> points;
  final double? goal;
  final Color accent;
  final AppColorPalette palette;

  const _EvolutionChart({
    required this.points,
    required this.goal,
    required this.accent,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final spots = [
      for (var i = 0; i < points.length; i++)
        FlSpot(i.toDouble(), points[i].value),
    ];
    final lastX = spots.last.x;

    // Échelle verticale serrée autour des valeurs (et de l'objectif)
    final values = [...points.map((p) => p.value), if (goal != null) goal!];
    var minY = values.reduce((a, b) => a < b ? a : b);
    var maxY = values.reduce((a, b) => a > b ? a : b);
    if (maxY - minY < 2) {
      final mid = (maxY + minY) / 2;
      minY = mid - 1;
      maxY = mid + 1;
    }
    final pad = (maxY - minY) * 0.25;
    minY = (minY - pad).clamp(0, 20).toDouble();
    maxY = (maxY + pad * 2).clamp(0, 20).toDouble(); // place pour la bulle

    final bar = LineChartBarData(
      spots: spots,
      isCurved: true,
      curveSmoothness: 0.35,
      preventCurveOverShooting: true,
      color: accent,
      barWidth: 3,
      isStrokeCapRound: true,
      dotData: FlDotData(
        checkToShowDot: (spot, _) => spot.x == lastX,
        getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
          radius: 5,
          color: palette.backgroundCard,
          strokeWidth: 3,
          strokeColor: accent,
        ),
      ),
      belowBarData: BarAreaData(
        show: true,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.22),
            accent.withValues(alpha: 0.0),
          ],
        ),
      ),
    );

    // Étiquettes : premier point de chaque mois
    final monthLabels = <int, String>{};
    for (var i = 0; i < points.length; i++) {
      final d = points[i].date;
      if (i == 0 || points[i - 1].date.month != d.month) {
        monthLabels[i] = DateFormat('MMM', 'fr_FR').format(d).replaceAll('.', '');
      }
    }

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: lastX,
        minY: minY,
        maxY: maxY,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        clipData: const FlClipData.none(),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          topTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              interval: 1,
              getTitlesWidget: (value, meta) {
                final label = monthLabels[value.toInt()];
                if (label == null || value != value.roundToDouble()) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textMuted,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            if (goal != null)
              HorizontalLine(
                y: goal!,
                color: palette.textMuted.withValues(alpha: 0.5),
                strokeWidth: 1,
                dashArray: [4, 4],
              ),
          ],
          verticalLines: [
            VerticalLine(
              x: lastX,
              color: accent.withValues(alpha: 0.35),
              strokeWidth: 1.5,
            ),
          ],
        ),
        lineTouchData: LineTouchData(
          enabled: false,
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => palette.textPrimary,
            tooltipBorderRadius: BorderRadius.circular(12),
            tooltipPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            tooltipMargin: 10,
            fitInsideHorizontally: true,
            getTooltipItems: (spots) => spots
                .map((s) => LineTooltipItem(
                      AverageTrendCard._fmt(s.y),
                      TextStyle(
                        color: palette.backgroundCard,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ))
                .toList(),
          ),
        ),
        showingTooltipIndicators: [
          ShowingTooltipIndicators([LineBarSpot(bar, 0, spots.last)]),
        ],
        lineBarsData: [bar],
      ),
    );
  }
}

/// « 🏁 Objectif 15,0 · encore 0,48 » ou « Définir un objectif »
class _GoalChip extends StatelessWidget {
  final double? goal;
  final double? average;
  final AppColorPalette palette;
  final VoidCallback onTap;

  const _GoalChip({
    required this.goal,
    required this.average,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    String label;
    Color color = palette.textSecondary;
    if (goal == null) {
      label = 'Définir un objectif';
      color = palette.primary;
    } else if (average == null) {
      label = 'Objectif ${AverageTrendCard._fmt(goal!, digits: 1)}';
    } else if (average! >= goal!) {
      label = 'Objectif ${AverageTrendCard._fmt(goal!, digits: 1)} atteint';
      color = palette.success;
    } else {
      label =
          'Objectif ${AverageTrendCard._fmt(goal!, digits: 1)} · encore ${AverageTrendCard._fmt(goal! - average!)}';
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(ChanelTheme.radiusFull),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.flag_outlined, size: 16, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Points de période + flèches (tap ou swipe)
class _PeriodDots extends StatelessWidget {
  final int? index;
  final int count;
  final bool canPrevious;
  final bool canNext;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final AppColorPalette palette;

  const _PeriodDots({
    required this.index,
    required this.count,
    required this.canPrevious,
    required this.canNext,
    required this.onPrevious,
    required this.onNext,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    Color arrow(bool enabled) => enabled
        ? palette.textSecondary
        : palette.textTertiary.withValues(alpha: 0.3);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: onPrevious,
          icon: Icon(Icons.chevron_left, size: 20, color: arrow(canPrevious)),
          visualDensity: VisualDensity.compact,
          tooltip: 'Trimestre précédent',
        ),
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == index ? 16 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == index
                  ? palette.primary
                  : palette.textTertiary.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(ChanelTheme.radiusFull),
            ),
          ),
        IconButton(
          onPressed: onNext,
          icon: Icon(Icons.chevron_right, size: 20, color: arrow(canNext)),
          visualDensity: VisualDensity.compact,
          tooltip: 'Trimestre suivant',
        ),
      ],
    );
  }
}
