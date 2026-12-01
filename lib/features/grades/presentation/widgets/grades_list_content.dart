import 'package:flutter/material.dart';
import 'package:flutter_platform_widgets/flutter_platform_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_themes.dart';
import '../../../../core/theme/chanel_theme.dart';
import '../../../../core/theme/chanel_typography.dart';
import '../../../../core/utils/text_format.dart';
import '../../../../shared/widgets/skeleton_widgets.dart';
import '../../../../shared/widgets/soft_ui.dart';
import '../../../../shared/widgets/subject_icon.dart';
import '../../data/models/grade_model.dart';
import '../providers/grades_provider.dart';
import 'grade_card.dart';

/// Contenu de la liste des notes (réutilisable dans différents contextes)
class GradesListContent extends ConsumerStatefulWidget {
  final AppColorPalette palette;

  const GradesListContent({super.key, required this.palette});

  @override
  ConsumerState<GradesListContent> createState() => _GradesListContentState();
}

class _GradesListContentState extends ConsumerState<GradesListContent> {
  final Map<String, bool> _expandedSubjects = {};

  Future<void> _refresh() async {
    await ref.read(gradesStateProvider.notifier).fetchGrades(forceRefresh: true);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gradesStateProvider);
    return _buildContent(state, widget.palette);
  }

  Widget _buildContent(GradesState state, AppColorPalette palette) {
    if (state.isLoading && state.grades.isEmpty) {
      return const SkeletonGradesScreen();
    }

    if (state.errorMessage != null && state.grades.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 48,
              color: palette.textMuted,
            ),
            const SizedBox(height: ChanelTheme.spacing4),
            Text(
              state.errorMessage!,
              style: ChanelTypography.bodyMedium.copyWith(
                color: palette.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: ChanelTheme.spacing4),
            PlatformTextButton(
              onPressed: _refresh,
              child: const Text('Réessayer'),
            ),
          ],
        ),
      );
    }

    if (state.filteredGrades.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.school_outlined,
              size: 48,
              color: palette.textMuted,
            ),
            const SizedBox(height: ChanelTheme.spacing4),
            Text(
              'Aucune note pour cette période',
              style: ChanelTypography.bodyMedium.copyWith(
                color: palette.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    final gradesBySubject = state.gradesBySubject;
    final generalAverage = state.generalAverage;
    final classGeneralAverage = state.classGeneralAverage;

    return RefreshIndicator(
      onRefresh: _refresh,
      color: palette.primary,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        itemCount: gradesBySubject.length + (generalAverage != null ? 1 : 0),
        itemBuilder: (context, index) {
          // Premier élément : moyenne générale
          if (generalAverage != null && index == 0) {
            return _GeneralAverageCard(
              average: generalAverage,
              classAverage: classGeneralAverage,
              palette: palette,
            );
          }

          // Ajuster l'index si la moyenne générale est affichée
          final adjustedIndex = generalAverage != null ? index - 1 : index;
          final entry = gradesBySubject.entries.elementAt(adjustedIndex);
          final subjectName = entry.key;
          final grades = entry.value;
          final isExpanded = _expandedSubjects[subjectName] ?? false;

          // Récupérer les infos de la matière
          final codeMatiere = grades.isNotEmpty ? grades.first.codeMatiere : '';
          final subjectInfo = state.getSubjectInfo(codeMatiere);

          return _SubjectSection(
            subjectName: subjectName,
            grades: grades,
            isExpanded: isExpanded,
            newGradeIds: state.newGradeIds,
            subjectInfo: subjectInfo,
            palette: palette,
            onToggle: () {
              setState(() {
                _expandedSubjects[subjectName] = !isExpanded;
              });
            },
          );
        },
      ),
    );
  }
}

class _SubjectSection extends StatelessWidget {
  final String subjectName;
  final List<GradeModel> grades;
  final bool isExpanded;
  final Set<int> newGradeIds;
  final SubjectInfo? subjectInfo;
  final VoidCallback onToggle;
  final AppColorPalette palette;

  const _SubjectSection({
    required this.subjectName,
    required this.grades,
    required this.isExpanded,
    required this.newGradeIds,
    this.subjectInfo,
    required this.onToggle,
    required this.palette,
  });

  Map<String?, List<GradeModel>> get _gradesBySubSubject {
    final map = <String?, List<GradeModel>>{};
    for (final grade in grades) {
      final subSubject = grade.subSubjectName;
      map.putIfAbsent(subSubject, () => []).add(grade);
    }
    return map;
  }

  bool get _hasSubSubjects {
    return grades.any((g) => g.subSubjectName != null);
  }

  List<Widget> _buildGradesList() {
    if (!_hasSubSubjects) {
      return grades.map((grade) => GradeCard(
        grade: grade,
        isNew: newGradeIds.contains(grade.id),
        palette: palette,
      )).toList();
    }

    final widgets = <Widget>[];
    final bySubSubject = _gradesBySubSubject;

    final sortedKeys = bySubSubject.keys.toList()
      ..sort((a, b) {
        if (a == null) return -1;
        if (b == null) return 1;
        return a.compareTo(b);
      });

    for (final subSubject in sortedKeys) {
      final subGrades = bySubSubject[subSubject]!;

      if (subSubject != null) {
        widgets.add(
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: ChanelTheme.spacing4,
              vertical: ChanelTheme.spacing2,
            ),
            color: palette.backgroundTertiary,
            child: Row(
              children: [
                Text(
                  subSubject,
                  style: ChanelTypography.labelMedium.copyWith(
                    color: palette.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        );
      }

      widgets.addAll(subGrades.map((grade) => GradeCard(
        grade: grade,
        isNew: newGradeIds.contains(grade.id),
        palette: palette,
      )));
    }

    return widgets;
  }

  @override
  Widget build(BuildContext context) {
    double? subjectAverage;
    double sumWeighted = 0;
    double sumCoef = 0;
    for (final grade in grades) {
      final val = grade.valeurSur20;
      if (val != null && grade.isValidForCalculation) {
        sumWeighted += val * grade.coefDouble;
        sumCoef += grade.coefDouble;
      }
    }
    if (sumCoef > 0) {
      subjectAverage = sumWeighted / sumCoef;
    }

    final code = grades.isNotEmpty ? grades.first.codeMatiere : '';
    final visual = subjectVisual(code, subjectName, palette);
    final details = <String>[
      if (subjectInfo?.teacher != null) prettyPersonName(subjectInfo!.teacher!),
      '${grades.length} note${grades.length > 1 ? 's' : ''}',
    ];
    final radius = BorderRadius.circular(kSoftRadius);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: palette.backgroundCard,
        borderRadius: radius,
        border: Border.all(color: palette.borderLight.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: palette.textPrimary.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    TintedIcon(icon: visual.icon, color: visual.color, size: 46),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            prettySubject(subjectName),
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            details.join(' · '),
                            style: TextStyle(
                              fontSize: 13,
                              color: palette.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (subjectAverage != null) ...[
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: palette.gradeColor(subjectAverage)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              _fmt(subjectAverage),
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: palette.gradeColor(subjectAverage),
                              ),
                            ),
                          ),
                          if (subjectInfo?.classAverage != null) ...[
                            const SizedBox(height: 3),
                            Text(
                              'Classe ${_fmt(subjectInfo!.classAverage!)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.textTertiary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: isExpanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: palette.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (isExpanded) ...[
            Divider(height: 1, color: palette.borderLight),
            ..._buildGradesList(),
          ],
        ],
      ),
    );
  }
}

String _fmt(double v, [int digits = 1]) =>
    v.toStringAsFixed(digits).replaceAll('.', ',');

/// Carte « Moyenne générale » : chiffre + barre de progression sur 20
class _GeneralAverageCard extends StatelessWidget {
  final double average;
  final double? classAverage;
  final AppColorPalette palette;

  const _GeneralAverageCard({
    required this.average,
    this.classAverage,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final color = palette.gradeColor(average);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SoftCard(
        palette: palette,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Moyenne générale',
                        style: TextStyle(
                          fontSize: 14,
                          color: palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            _fmt(average, 2),
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w800,
                              color: palette.textPrimary,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '/20',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (classAverage != null)
                  Text(
                    'Classe ${_fmt(classAverage!, 2)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: palette.textSecondary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (average / 20).clamp(0.0, 1.0),
                minHeight: 10,
                backgroundColor: palette.textPrimary.withValues(alpha: 0.06),
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
