import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/text_format.dart';
import '../../../../core/theme/app_themes.dart';
import '../../../../core/theme/chanel_theme.dart';
import '../../../../core/theme/chanel_typography.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../shared/widgets/flip_card.dart';
import '../../../../shared/widgets/loading_screen.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/providers/child_photo_provider.dart';
import '../../../grades/data/models/grade_model.dart';
import '../../../grades/presentation/providers/grades_provider.dart';
import '../../../messages/presentation/providers/messages_provider.dart';
import '../../../new_grades/presentation/providers/new_grades_provider.dart';
import '../../domain/average_evolution.dart';
import '../../../grades/presentation/providers/lycee_average_provider.dart';
import '../widgets/lycee_coefficients_sheet.dart';
import '../widgets/average_trend_card.dart';
import '../widgets/dashboard_header.dart';
import '../widgets/quick_actions_grid.dart';
import '../../../../shared/widgets/soft_ui.dart';
import '../../../statistics/presentation/providers/goals_provider.dart';
import '../../../homework/presentation/providers/homework_provider.dart';
import '../../../schedule/presentation/providers/schedule_provider.dart';
import '../../../vie_scolaire/presentation/providers/vie_scolaire_provider.dart';

/// Écran d'accueil / Dashboard
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  bool _isRefreshing = false;
  bool _initialLoadComplete = false;

  @override
  void initState() {
    super.initState();
    // Déclencher le chargement immédiatement après le premier frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startLoading();
    });
  }

  /// Démarre le chargement des données
  void _startLoading() {
    final gradesState = ref.read(gradesStateProvider);
    final hasCache = gradesState.grades.isNotEmpty || gradesState.lastSync != null;

    if (hasCache) {
      // Données en cache disponibles - afficher immédiatement
      setState(() => _initialLoadComplete = true);
      ref.read(authStateProvider.notifier).completePostAuthLoading();
      // Rafraîchir en arrière-plan
      _refreshInBackground();
    } else {
      // Pas de cache - charger depuis l'API
      _loadData();
    }
  }

  /// Rafraîchit les données en arrière-plan sans bloquer l'UI
  Future<void> _refreshInBackground() async {
    // Messagerie (non-lus de l'enveloppe), sans bloquer le reste
    ref.read(messagesProvider.notifier).refresh();
    try {
      await Future.wait<void>([
        ref.read(gradesStateProvider.notifier).fetchGrades(),
        ref.read(homeworkStateProvider.notifier).fetchHomework(),
        ref.read(scheduleStateProvider.notifier).fetchSchedule(),
        ref.read(vieScolaireStateProvider.notifier).fetchVieScolaire(),
      ]);
    } catch (_) {
      // Ignorer les erreurs de rafraîchissement en arrière-plan
    }
  }

  Future<void> _loadData() async {
    if (_isRefreshing) return;
    ref.read(messagesProvider.notifier).refresh();
    setState(() => _isRefreshing = true);

    try {
      await Future.wait<void>([
        ref.read(gradesStateProvider.notifier).fetchGrades(),
        ref.read(homeworkStateProvider.notifier).fetchHomework(),
        ref.read(scheduleStateProvider.notifier).fetchSchedule(),
        ref.read(vieScolaireStateProvider.notifier).fetchVieScolaire(),
      ]);
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
          _initialLoadComplete = true;
        });
        ref.read(authStateProvider.notifier).completePostAuthLoading();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(currentPaletteProvider);
    final authState = ref.watch(authStateProvider);
    final gradesState = ref.watch(gradesStateProvider);
    final homeworkState = ref.watch(homeworkStateProvider);
    final scheduleState = ref.watch(scheduleStateProvider);
    final vieScolaireState = ref.watch(vieScolaireStateProvider);

    // Afficher le loading pendant le chargement initial
    // On reste sur le loading tant que:
    // 1. isPostAuthLoading est actif (vient du login)
    // 2. OU le chargement initial n'est pas terminé
    if (authState.isPostAuthLoading || !_initialLoadComplete) {
      return const LoadingScreen(
        message: 'Chargement de vos données...',
      );
    }

    // Élève sélectionné (repli sur l'enfant unique, comme les autres écrans)
    final selectedChild = authState.selectedChild;
    final childName = selectedChild?.prenom ?? 'Élève';

    // Moyenne générale et objectif (synchronisé avec la section Stats)
    // Collège : calcul habituel ; Seconde : coefficients « façon seconde »
    final averageMode = ref.watch(averageModeProvider);
    final lyceeWeight = averageMode == AverageMode.seconde
        ? ref.watch(lyceeSubjectWeightProvider)
        : null;
    final average = lyceeWeight == null
        ? gradesState.generalAverage
        : generalAverageOf(
            gradesState.filteredGrades,
            subjectWeight: lyceeWeight,
          );
    final goalsState = ref.watch(goalsProvider);
    final goal = goalsState.generalGoal?.targetAverage;

    // Nom de la période (ex: "Trimestre 1" au lieu de "A001")
    final periodName = gradesState.selectedPeriodName ?? gradesState.selectedPeriod;

    // Nouvelles notes
    final newGradesCount = gradesState.newGradeIds.length;

    // Devoirs à faire
    final pendingHomework = homeworkState.pendingCount;

    // Prochain cours
    final nextCourse = scheduleState.data?.nextCourse;

    // Absences/retards
    final absences = vieScolaireState.data?.absences.length ?? 0;
    final retards = vieScolaireState.data?.retards.length ?? 0;

    final childPhoto = selectedChild == null
        ? null
        : ref.watch(childPhotoProvider(selectedChild)).valueOrNull;
    final unreadGrades = ref.watch(unreadGradesCountProvider);

    // Fond transparent : le dégradé est peint par MainScaffold
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
        onRefresh: _loadData,
        color: palette.primary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DashboardHeader(
                firstName: childName,
                subtitle: selectedChild?.classe,
                photo: childPhoto,
                unreadGrades: unreadGrades,
                palette: palette,
                onNotifications: () => context.push('/new-grades'),
                onSettings: () => context.push('/settings'),
              ),
              const SizedBox(height: 20),

              // Carte principale : moyenne, tendance et courbe d'évolution
              AverageTrendCard(
                average: average,
                periodName: periodName,
                goal: goal,
                evolution: averageEvolution(
                  gradesState.filteredGrades,
                  subjectWeight: lyceeWeight,
                ),
                mode: averageMode,
                onModeChanged: (mode) =>
                    ref.read(averageModeProvider.notifier).setMode(mode),
                onEditCoefficients: () =>
                    showLyceeCoefficientsSheet(context, ref),
                palette: palette,
                onSetGoal: () => _showGoalDialog(context, ref, goal, palette),
                onPreviousPeriod: _previousPeriodIndex(gradesState) != null
                    ? () => ref.read(gradesStateProvider.notifier).selectPeriod(
                          gradesState.periods[_previousPeriodIndex(gradesState)!].codePeriode,
                        )
                    : null,
                onNextPeriod: _nextPeriodIndex(gradesState) != null
                    ? () => ref.read(gradesStateProvider.notifier).selectPeriod(
                          gradesState.periods[_nextPeriodIndex(gradesState)!].codePeriode,
                        )
                    : null,
                periodIndex: _currentPeriodIndex(gradesState),
                periodCount: gradesState.periods.length,
              ),

              const SizedBox(height: ChanelTheme.spacing4),

              // Bannière nouveau trimestre (aucune note pour la période sélectionnée)
              if (gradesState.filteredGrades.isEmpty &&
                  !gradesState.isLoading &&
                  gradesState.periods.isNotEmpty) ...[
                _NewPeriodBanner(periodName: periodName, palette: palette),
                const SizedBox(height: ChanelTheme.spacing4),
              ],

              // Alertes et notifications importantes (dynamique)
              ..._buildAlertCards(
                context: context,
                palette: palette,
                newGradesCount: newGradesCount,
                pendingHomework: pendingHomework,
                absences: absences,
                retards: retards,
                nextCourse: nextCourse,
              ),

              // Raccourcis
              SectionTitle(title: 'Raccourcis', palette: palette),
              const SizedBox(height: ChanelTheme.spacing3),
              QuickActionsGrid(
                palette: palette,
                actions: [
                  QuickAction(
                    icon: Icons.school_outlined,
                    label: 'Moyennes',
                    color: palette.primary,
                    onTap: () => context.go('/averages'),
                  ),
                  QuickAction(
                    icon: Icons.insights_rounded,
                    label: 'Statistiques',
                    color: palette.secondary,
                    onTap: () => context.go('/statistics'),
                  ),
                  QuickAction(
                    icon: Icons.calculate_outlined,
                    label: 'Simulateur',
                    color: palette.accent,
                    onTap: () => context.go('/simulation'),
                  ),
                  QuickAction(
                    icon: Icons.emoji_events_outlined,
                    label: 'Badges',
                    color: palette.secondary,
                    onTap: () => context.go('/badges'),
                  ),
                ],
              ),

              const SizedBox(height: ChanelTheme.spacing6),

              // Dernières notes
              if (gradesState.grades.isNotEmpty) ...[
                _buildRecentGradesHeader(palette),
                const SizedBox(height: ChanelTheme.spacing3),
                _buildRecentGrades(gradesState, palette),
              ],

              const SizedBox(height: ChanelTheme.spacing8),
            ],
          ),
        ),
      ),
      ),
    );
  }

  int? _currentPeriodIndex(GradesState state) {
    if (state.selectedPeriod == null) return null;
    final idx = state.periods.indexWhere((p) => p.codePeriode == state.selectedPeriod);
    return idx == -1 ? null : idx;
  }

  int? _previousPeriodIndex(GradesState state) {
    final idx = _currentPeriodIndex(state);
    if (idx == null || idx <= 0) return null;
    return idx - 1;
  }

  int? _nextPeriodIndex(GradesState state) {
    final idx = _currentPeriodIndex(state);
    if (idx == null || idx >= state.periods.length - 1) return null;
    return idx + 1;
  }

  void _showGoalDialog(BuildContext context, WidgetRef ref, double? currentGoal, AppColorPalette palette) {
    final controller = TextEditingController(
      text: currentGoal?.toStringAsFixed(1) ?? '',
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: palette.backgroundCard,
        title: Text(
          'Objectif de moyenne',
          style: TextStyle(color: palette.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Définissez votre objectif de moyenne générale (entre 0 et 20)',
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: ChanelTheme.spacing4),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                hintText: 'Ex: 14.5',
                suffixText: '/ 20',
                filled: true,
                fillColor: palette.backgroundTertiary,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(ChanelTheme.radiusMd),
                  borderSide: BorderSide.none,
                ),
              ),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: palette.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          if (currentGoal != null)
            TextButton(
              onPressed: () {
                ref.read(goalsProvider.notifier).removeGeneralGoal();
                Navigator.pop(context);
              },
              child: Text(
                'Supprimer',
                style: TextStyle(color: palette.error),
              ),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Annuler',
              style: TextStyle(color: palette.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              final text = controller.text.replaceAll(',', '.');
              final value = double.tryParse(text);
              if (value != null && value > 0 && value <= 20) {
                ref.read(goalsProvider.notifier).setGeneralGoal(value);
              }
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: palette.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
  }

  Widget _buildAverageDetails(GradesState gradesState, AppColorPalette palette) {
    final bySubject = gradesState.gradesBySubject;
    if (bySubject.isEmpty) {
      return Center(
        child: Text(
          'Aucune note pour le moment',
          style: TextStyle(color: palette.textMuted),
        ),
      );
    }

    // Calculer les moyennes par matière
    final subjectAverages = <String, double>{};
    for (final entry in bySubject.entries) {
      double sum = 0;
      double coef = 0;
      for (final grade in entry.value) {
        final val = grade.valeurSur20;
        if (val != null && grade.isValidForCalculation) {
          sum += val * grade.coefDouble;
          coef += grade.coefDouble;
        }
      }
      if (coef > 0) {
        subjectAverages[entry.key] = sum / coef;
      }
    }

    // Trier par moyenne décroissante
    final sorted = subjectAverages.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: sorted.length.clamp(0, 6),
      separatorBuilder: (_, __) => Divider(height: 1, color: palette.borderLight),
      itemBuilder: (context, index) {
        final entry = sorted[index];
        final avg = entry.value;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: ChanelTheme.spacing2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  entry.key,
                  style: TextStyle(
                    fontSize: 13,
                    color: palette.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: ChanelTheme.spacing2,
                  vertical: ChanelTheme.spacing1,
                ),
                decoration: BoxDecoration(
                  color: palette.gradeColor(avg).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(ChanelTheme.radiusSm),
                ),
                child: Text(
                  avg.toStringAsFixed(1),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: palette.gradeColor(avg),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildAlertCards({
    required BuildContext context,
    required AppColorPalette palette,
    required int newGradesCount,
    required int pendingHomework,
    required int absences,
    required int retards,
    required dynamic nextCourse,
  }) {
    final cards = <Widget>[];

    // Carte nouvelles notes (seulement si > 0)
    if (newGradesCount > 0) {
      cards.add(
        _AlertCard(
          icon: Icons.star,
          iconColor: palette.info,
          title: 'Nouvelles notes',
          value: newGradesCount.toString(),
          subtitle: newGradesCount == 1 ? 'note à découvrir' : 'notes à découvrir',
          onTap: () => context.go('/grades'),
          palette: palette,
        ),
      );
    }

    // Carte devoirs (seulement si > 0)
    if (pendingHomework > 0) {
      cards.add(
        _AlertCard(
          icon: Icons.assignment_outlined,
          iconColor: palette.warning,
          title: 'Devoirs à faire',
          value: pendingHomework.toString(),
          subtitle: pendingHomework == 1 ? 'devoir en attente' : 'devoirs en attente',
          onTap: () => context.go('/homework'),
          palette: palette,
        ),
      );
    }

    // Carte absences/retards (seulement si > 0)
    if (absences > 0 || retards > 0) {
      final parts = <String>[];
      if (absences > 0) parts.add('$absences absence${absences > 1 ? 's' : ''}');
      if (retards > 0) parts.add('$retards retard${retards > 1 ? 's' : ''}');

      cards.add(
        _AlertCard(
          icon: Icons.warning_amber_outlined,
          iconColor: palette.error,
          title: 'Vie scolaire',
          value: (absences + retards).toString(),
          subtitle: parts.join(' • '),
          onTap: () => context.go('/vie-scolaire'),
          palette: palette,
        ),
      );
    }

    // Carte prochain cours (toujours affichée si disponible)
    if (nextCourse != null) {
      cards.add(
        _AlertCard(
          icon: Icons.schedule,
          iconColor: palette.primary,
          title: 'Prochain cours',
          value: prettySubject(nextCourse.displayMatiere),
          subtitle: '${nextCourse.startTimeFormatted} • ${nextCourse.salle ?? ""}',
          onTap: () => context.go('/schedule'),
          palette: palette,
          isLarge: true,
        ),
      );
    }

    // Si aucune alerte, ne rien afficher
    if (cards.isEmpty) {
      return [];
    }

    // Ajouter espacement entre les cartes
    final result = <Widget>[];
    for (var i = 0; i < cards.length; i++) {
      result.add(cards[i]);
      if (i < cards.length - 1) {
        result.add(const SizedBox(height: ChanelTheme.spacing3));
      }
    }

    // Ajouter titre de section et espacement final
    return [
      SectionTitle(title: 'À suivre', palette: palette),
      const SizedBox(height: ChanelTheme.spacing3),
      ...result,
      const SizedBox(height: ChanelTheme.spacing6),
    ];
  }

  /// Titre « Dernières notes » + accès au fil complet avec compteur de non lues
  Widget _buildRecentGradesHeader(AppColorPalette palette) {
    final unread = ref.watch(unreadGradesCountProvider);
    return SectionTitle(
      title: 'Dernières notes',
      palette: palette,
      actionLabel: 'Tout voir',
      onAction: () => context.push('/new-grades'),
      trailing: unread > 0
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: palette.secondary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(ChanelTheme.radiusFull),
              ),
              child: Text(
                unread == 1 ? '1 nouvelle' : '$unread nouvelles',
                style: TextStyle(
                  color: palette.secondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildRecentGrades(GradesState gradesState, AppColorPalette palette) {
    // Même ordre que l'écran « Nouvelles notes » : ordre d'arrivée dans l'app
    // (à défaut, date de saisie par le professeur puis id)
    final recentItems = ref.watch(gradeFeedProvider).take(5).toList();
    final lastViewed = ref.watch(gradeArrivalProvider).lastViewed;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: palette.backgroundCard,
        borderRadius: BorderRadius.circular(kSoftRadius),
        border: Border.all(color: palette.borderLight.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: palette.textPrimary.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: recentItems.length,
        separatorBuilder: (_, __) => Divider(height: 1, indent: 16, color: palette.borderLight),
        itemBuilder: (context, index) {
          final item = recentItems[index];
          final grade = item.grade;
          final isNew = item.isUnreadSince(lastViewed);
          final subjectName = prettySubject(item.subjectName);

          return InkWell(
            onTap: () => context.push('/new-grades'),
            child: Padding(
              padding: const EdgeInsets.all(ChanelTheme.spacing4),
              child: Row(
                children: [
                  // Badge nouvelle note
                  if (isNew)
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(right: ChanelTheme.spacing2),
                      decoration: BoxDecoration(
                        color: palette.info,
                        shape: BoxShape.circle,
                      ),
                    ),

                  // Infos matière
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subjectName,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: palette.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (grade.dateTime != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            DateFormat('d MMM', 'fr_FR').format(grade.dateTime!),
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.textTertiary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Note
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: ChanelTheme.spacing3,
                      vertical: ChanelTheme.spacing2,
                    ),
                    decoration: BoxDecoration(
                      color: grade.valeurSur20 != null
                          ? palette.gradeColor(grade.valeurSur20!)
                              .withValues(alpha: 0.1)
                          : palette.backgroundTertiary,
                      borderRadius: BorderRadius.circular(ChanelTheme.radiusMd),
                    ),
                    child: Text(
                      gradeLabel(grade.valeur, grade.noteSur),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: grade.valeurSur20 != null
                            ? palette.gradeColor(grade.valeurSur20!)
                            : palette.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Bannière affichée quand un nouveau trimestre vient de commencer (aucune note)
class _NewPeriodBanner extends StatelessWidget {
  final String? periodName;
  final AppColorPalette palette;

  const _NewPeriodBanner({required this.periodName, required this.palette});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(ChanelTheme.spacing4),
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(kSoftRadius),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: palette.info, size: 22),
          const SizedBox(width: ChanelTheme.spacing3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  periodName != null
                      ? 'Début de $periodName'
                      : 'Nouveau trimestre',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Aucune note disponible pour le moment.\nElles apparaîtront ici dès que vos professeurs les auront saisies.',
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Carte d'alerte pour le dashboard
class _AlertCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;
  final String subtitle;
  final VoidCallback onTap;
  final AppColorPalette palette;
  final bool isLarge;

  const _AlertCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.onTap,
    required this.palette,
    this.isLarge = false,
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      palette: palette,
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          TintedIcon(icon: icon, color: iconColor),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 13, color: palette.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: isLarge ? 17 : 20,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 13, color: palette.textTertiary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: palette.textTertiary),
        ],
      ),
    );
  }
}

/// Carte de statistique compacte
class DashboardStatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? subtitle;
  final Color? accentColor;
  final AppColorPalette palette;
  final VoidCallback? onTap;

  const DashboardStatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.subtitle,
    this.accentColor,
    required this.palette,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = accentColor ?? palette.textPrimary;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(ChanelTheme.spacing4),
        decoration: BoxDecoration(
          color: palette.backgroundCard,
          borderRadius: BorderRadius.circular(ChanelTheme.radiusLg),
          border: Border.all(color: palette.borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: ChanelTheme.spacing2),
                Text(
                  label,
                  style: ChanelTypography.labelSmall.copyWith(
                    color: palette.textTertiary,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: ChanelTheme.spacing2),
            Text(
              value,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(
                subtitle!,
                style: TextStyle(
                  fontSize: 12,
                  color: palette.textMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

