import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/text_format.dart';
import '../../../../shared/widgets/soft_ui.dart';
import '../../../../shared/widgets/subject_icon.dart';
import '../../../../core/services/share_service.dart';
import '../../../../core/theme/app_themes.dart';
import '../../../../core/theme/chanel_theme.dart';
import '../../../../core/theme/chanel_typography.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/schedule_model.dart';
import '../providers/schedule_provider.dart';

/// Palette de couleurs désaturées pour les matières
class SubjectColors {
  static const Map<String, Color> colors = {
    'math': Color(0xFF86A789),      // Vert sauge
    'francais': Color(0xFF7BA7BC),  // Bleu ardoise
    'anglais': Color(0xFFC4A4A4),   // Vieux rose
    'histoire': Color(0xFFD4A574),  // Caramel
    'geo': Color(0xFFD4A574),       // Caramel
    'physique': Color(0xFFA5A0C4),  // Lavande
    'chimie': Color(0xFFA5A0C4),    // Lavande
    'svt': Color(0xFF8FBC8F),       // Vert d'eau
    'bio': Color(0xFF8FBC8F),       // Vert d'eau
    'sport': Color(0xFFCC8F7C),     // Terracotta
    'eps': Color(0xFFCC8F7C),       // Terracotta
    'musique': Color(0xFFB4A7D6),   // Mauve
    'art': Color(0xFFE6B8A2),       // Pêche
    'techno': Color(0xFF9DB4C0),    // Bleu gris
    'allemand': Color(0xFFD4B896),  // Sable
    'espagnol': Color(0xFFE8C4A4),  // Abricot
    'latin': Color(0xFFC9B99A),     // Beige
    'philo': Color(0xFFB8C4B8),     // Gris vert
    'eco': Color(0xFF9EB89E),       // Vert olive clair
    'default': Color(0xFFB0B0B0),   // Gris neutre
  };

  static Color getColor(String matiere) {
    final lower = matiere.toLowerCase();
    for (final entry in colors.entries) {
      if (lower.contains(entry.key)) {
        return entry.value;
      }
    }
    return colors['default']!;
  }
}

/// Ecran de l'emploi du temps - Design Glassmorphism
class ScheduleScreen extends ConsumerStatefulWidget {
  /// Intégré à l'Agenda : sans grand titre (porté par l'Agenda)
  final bool embedded;

  const ScheduleScreen({super.key, this.embedded = false});

  @override
  ConsumerState<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends ConsumerState<ScheduleScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(scheduleStateProvider.notifier).fetchSchedule();
    });
  }

  Future<void> _refresh() async {
    await ref
        .read(scheduleStateProvider.notifier)
        .fetchSchedule(forceRefresh: true);
  }

  void _goToPreviousDay() {
    final state = ref.read(scheduleStateProvider);
    final newDate = state.selectedDate.subtract(const Duration(days: 1));
    ref.read(scheduleStateProvider.notifier).selectDate(newDate);
    // Si on change de semaine, recharger les données
    if (newDate.weekday > state.selectedDate.weekday ||
        newDate.difference(state.selectedDate).inDays.abs() > 1) {
      ref.read(scheduleStateProvider.notifier).fetchSchedule();
    }
  }

  void _goToNextDay() {
    final state = ref.read(scheduleStateProvider);
    final newDate = state.selectedDate.add(const Duration(days: 1));
    ref.read(scheduleStateProvider.notifier).selectDate(newDate);
    // Si on change de semaine, recharger les données
    if (newDate.weekday < state.selectedDate.weekday ||
        newDate.difference(state.selectedDate).inDays.abs() > 1) {
      ref.read(scheduleStateProvider.notifier).fetchSchedule();
    }
  }

  Future<void> _shareSchedule() async {
    final state = ref.read(scheduleStateProvider);
    final authState = ref.read(authStateProvider);
    final courses = state.selectedDayCourses;

    if (courses.isEmpty) return;

    final box = context.findRenderObject() as RenderBox?;
    final shareService = ref.read(shareServiceProvider);

    // Convertir les cours en format de partage
    final coursesData = courses.map((course) {
      return {
        'time': '${course.startTimeFormatted} - ${course.endTimeFormatted}',
        'subject': course.displayMatiere,
        'room': course.salle ?? '',
        'teacher': course.displayProf,
      };
    }).toList();

    await shareService.shareSchedule(
      childName: authState.selectedChild?.prenom ?? 'Élève',
      date: state.selectedDate,
      courses: coursesData,
      sharePositionOrigin: box != null
          ? box.localToGlobal(Offset.zero) & box.size
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(currentPaletteProvider);
    final state = ref.watch(scheduleStateProvider);
    final isDark = palette.isDark;
    final now = DateTime.now();
    final isToday = state.selectedDate.year == now.year &&
        state.selectedDate.month == now.month &&
        state.selectedDate.day == now.day;

    // Fond transparent : le dégradé est peint par MainScaffold
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        top: !widget.embedded,
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Titre + actions (intégré : actions seules, alignées à droite)
            Padding(
              padding: widget.embedded
                  ? const EdgeInsets.fromLTRB(20, 0, 16, 8)
                  : const EdgeInsets.fromLTRB(20, 12, 16, 14),
              child: Row(
                children: [
                  Expanded(
                    child: widget.embedded ? const SizedBox(height: 40) : Text(
                      'Planning',
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  if (!isToday)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: TextButton(
                        onPressed: () {
                          ref.read(scheduleStateProvider.notifier).goToToday();
                          ref.read(scheduleStateProvider.notifier).fetchSchedule();
                        },
                        style: TextButton.styleFrom(
                          backgroundColor: palette.primary.withValues(alpha: 0.12),
                          foregroundColor: palette.primaryDark,
                          minimumSize: const Size(0, 40),
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        child: const Text(
                          'Aujourd\'hui',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  if (state.selectedDayCourses.isNotEmpty)
                    RoundIconButton(
                      icon: Icons.ios_share_rounded,
                      palette: palette,
                      tooltip: 'Partager la journée',
                      onPressed: _shareSchedule,
                    ),
                ],
              ),
            ),

            // Semaine : navigation + jours
            _WeekCard(
              selectedDate: state.selectedDate,
              onPreviousWeek: () {
                ref.read(scheduleStateProvider.notifier).previousWeek();
                ref.read(scheduleStateProvider.notifier).fetchSchedule();
              },
              onNextWeek: () {
                ref.read(scheduleStateProvider.notifier).nextWeek();
                ref.read(scheduleStateProvider.notifier).fetchSchedule();
              },
              onDaySelected: (date) {
                ref.read(scheduleStateProvider.notifier).selectDate(date);
              },
              palette: palette,
            ),

            // Cours du jour (balayer pour changer de jour)
            Expanded(
              child: GestureDetector(
                onHorizontalDragEnd: (details) {
                  if (details.primaryVelocity == null) return;
                  if (details.primaryVelocity! > 300) {
                    _goToPreviousDay();
                  } else if (details.primaryVelocity! < -300) {
                    _goToNextDay();
                  }
                },
                child: _buildContent(state, palette, isDark),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(ScheduleState state, AppColorPalette palette, bool isDark) {
    if (state.isLoading && state.data == null) {
      return Center(
        child: CircularProgressIndicator(
          color: palette.primary,
          strokeWidth: 2,
        ),
      );
    }

    if (state.errorMessage != null && state.data == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 56,
              color: palette.textMuted.withValues(alpha: 0.5),
            ),
            const SizedBox(height: ChanelTheme.spacing4),
            Text(
              'Connexion impossible',
              style: ChanelTypography.titleSmall.copyWith(
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: ChanelTheme.spacing2),
            Text(
              state.errorMessage!,
              style: ChanelTypography.bodySmall.copyWith(
                color: palette.textMuted,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: ChanelTheme.spacing4),
            TextButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      );
    }

    final courses = state.selectedDayCourses;

    if (courses.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refresh,
        color: palette.primary,
        child: ListView(
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.45,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: palette.primary.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.wb_sunny_outlined,
                        size: 40,
                        color: palette.primary.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: ChanelTheme.spacing4),
                    Text(
                      'Journée libre',
                      style: ChanelTypography.titleLarge.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: ChanelTheme.spacing2),
                    Text(
                      'Pas de cours prévu ce jour',
                      style: ChanelTypography.bodyMedium.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Construire la liste avec les pauses intercalées
    final items = _buildScheduleItems(courses);

    return RefreshIndicator(
      onRefresh: _refresh,
      color: palette.primary,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          if (item is CourseModel) {
            return _GlassCourseCard(
              course: item,
              onTap: () => _showCourseDetails(context, item),
              palette: palette,
              isDark: isDark,
            );
          } else if (item is _BreakItem) {
            return _BreakCard(
              breakItem: item,
              palette: palette,
              isDark: isDark,
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }

  /// Construit la liste des éléments (cours + pauses)
  List<dynamic> _buildScheduleItems(List<CourseModel> courses) {
    final items = <dynamic>[];

    for (var i = 0; i < courses.length; i++) {
      final course = courses[i];
      items.add(course);

      // Vérifier s'il y a une pause avant le prochain cours
      if (i < courses.length - 1) {
        final nextCourse = courses[i + 1];
        final currentEnd = course.endDateTime;
        final nextStart = nextCourse.startDateTime;

        if (currentEnd != null && nextStart != null) {
          final gapMinutes = nextStart.difference(currentEnd).inMinutes;

          // Détecter le type de pause
          if (gapMinutes >= 10) {
            final breakItem = _detectBreakType(currentEnd, nextStart, gapMinutes);
            if (breakItem != null) {
              items.add(breakItem);
            }
          }
        }
      }
    }

    return items;
  }

  /// Détecte le type de pause selon l'heure et la durée
  _BreakItem? _detectBreakType(DateTime start, DateTime end, int durationMinutes) {
    final startHour = start.hour;
    final endHour = end.hour;

    // Pause méridienne (entre 11h30 et 14h, durée > 30 min)
    if (durationMinutes >= 30 &&
        ((startHour >= 11 && start.minute >= 30) || startHour >= 12) &&
        endHour <= 14) {
      return _BreakItem(
        type: _BreakType.lunch,
        startTime: start,
        endTime: end,
        durationMinutes: durationMinutes,
      );
    }

    // Récréation du matin (entre 9h30 et 11h, durée 10-30 min)
    if (durationMinutes >= 10 && durationMinutes <= 30 &&
        startHour >= 9 && endHour <= 11) {
      return _BreakItem(
        type: _BreakType.morningBreak,
        startTime: start,
        endTime: end,
        durationMinutes: durationMinutes,
      );
    }

    // Récréation de l'après-midi (entre 14h30 et 16h30, durée 10-30 min)
    if (durationMinutes >= 10 && durationMinutes <= 30 &&
        startHour >= 14 && endHour <= 17) {
      return _BreakItem(
        type: _BreakType.afternoonBreak,
        startTime: start,
        endTime: end,
        durationMinutes: durationMinutes,
      );
    }

    // Pause générique si > 15 min
    if (durationMinutes >= 15) {
      return _BreakItem(
        type: _BreakType.generic,
        startTime: start,
        endTime: end,
        durationMinutes: durationMinutes,
      );
    }

    return null;
  }

  void _showCourseDetails(BuildContext context, CourseModel course) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _GlassCourseDetailsSheet(course: course),
    );
  }
}

/// Carte semaine : flèches de semaine, plage de dates, et les 7 jours
class _WeekCard extends StatelessWidget {
  final DateTime selectedDate;
  final VoidCallback onPreviousWeek;
  final VoidCallback onNextWeek;
  final ValueChanged<DateTime> onDaySelected;
  final AppColorPalette palette;

  const _WeekCard({
    required this.selectedDate,
    required this.onPreviousWeek,
    required this.onNextWeek,
    required this.onDaySelected,
    required this.palette,
  });

  static int _weekNumber(DateTime date) {
    // Numéro de semaine ISO 8601
    final thursday = date.add(Duration(days: 4 - date.weekday));
    final firstJan = DateTime(thursday.year, 1, 1);
    return (thursday.difference(firstJan).inDays ~/ 7) + 1;
  }

  @override
  Widget build(BuildContext context) {
    final monday = DateTime(selectedDate.year, selectedDate.month,
        selectedDate.day - (selectedDate.weekday - 1));
    final days = List.generate(7, (i) => DateTime(monday.year, monday.month, monday.day + i));
    final sunday = days.last;
    final fmt = DateFormat('d MMM', 'fr_FR');
    final range = monday.month == sunday.month
        ? '${monday.day} – ${fmt.format(sunday)}'
        : '${fmt.format(monday)} – ${fmt.format(sunday)}';
    const letters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    final today = DateTime.now();

    bool same(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: SoftCard(
        palette: palette,
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 14),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: onPreviousWeek,
                  tooltip: 'Semaine précédente',
                  icon: Icon(Icons.chevron_left_rounded, color: palette.textPrimary),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        range,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                      Text(
                        'Semaine ${_weekNumber(monday)}',
                        style: TextStyle(fontSize: 13, color: palette.textSecondary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onNextWeek,
                  tooltip: 'Semaine suivante',
                  icon: Icon(Icons.chevron_right_rounded, color: palette.textPrimary),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: same(days[i], selectedDate),
                      label: DateFormat('EEEE d MMMM', 'fr_FR').format(days[i]),
                      excludeSemantics: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onDaySelected(days[i]),
                        child: _DayPill(
                          letter: letters[i],
                          day: days[i].day,
                          selected: same(days[i], selectedDate),
                          isToday: same(days[i], today),
                          isWeekend: i >= 5,
                          palette: palette,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DayPill extends StatelessWidget {
  final String letter;
  final int day;
  final bool selected;
  final bool isToday;
  final bool isWeekend;
  final AppColorPalette palette;

  const _DayPill({
    required this.letter,
    required this.day,
    required this.selected,
    required this.isToday,
    required this.isWeekend,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? palette.textInverse
        : isWeekend
            ? palette.textTertiary
            : palette.textPrimary;
    return Center(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 42,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? palette.primary
              : isToday
                  ? palette.primary.withValues(alpha: 0.12)
                  : Colors.transparent,
          borderRadius: BorderRadius.circular(21),
        ),
        child: Column(
          children: [
            Text(
              letter,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? palette.textInverse : palette.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$day',
              style: TextStyle(
                fontSize: 17,
                fontWeight: selected || isToday ? FontWeight.w800 : FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Carte de cours avec effet glassmorphism
class _GlassCourseCard extends StatelessWidget {
  final CourseModel course;
  final VoidCallback? onTap;
  final AppColorPalette palette;
  final bool isDark;

  const _GlassCourseCard({
    required this.course,
    this.onTap,
    required this.palette,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final hasContent = course.contenuDeSeance;
    final hasHomework = course.devoirAFaire;
    final visual = subjectVisual('', course.displayMatiere, palette);
    final iconColor = course.isAnnule ? palette.error : visual.color;
    final place = [
      if (course.displayProf.isNotEmpty) prettyPersonName(course.displayProf),
      if (course.salle != null && course.salle!.isNotEmpty) course.salle!,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        palette: palette,
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Horaires
            SizedBox(
              width: 50,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.startTimeFormatted,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: palette.textPrimary,
                    ),
                  ),
                  Text(
                    course.endTimeFormatted,
                    style: TextStyle(fontSize: 13, color: palette.textTertiary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TintedIcon(icon: visual.icon, color: iconColor, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    prettySubject(course.displayMatiere),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: course.isAnnule ? palette.textTertiary : palette.textPrimary,
                      decoration: course.isAnnule ? TextDecoration.lineThrough : null,
                      decorationColor: palette.textTertiary,
                    ),
                  ),
                  if (place.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      place,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: palette.textSecondary),
                    ),
                  ],
                  if (course.isAnnule || course.isModifie || hasContent || hasHomework) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (course.isAnnule)
                          _tag('Annulé', palette.error)
                        else if (course.isModifie)
                          _tag('Modifié', palette.warning),
                        if (hasContent) _tag('Contenu', palette.info),
                        if (hasHomework) _tag('Devoir', palette.accent),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tag(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}

/// Bottom sheet pour les détails d'un cours - Style Glass
class _GlassCourseDetailsSheet extends ConsumerStatefulWidget {
  final CourseModel course;

  const _GlassCourseDetailsSheet({required this.course});

  @override
  ConsumerState<_GlassCourseDetailsSheet> createState() => _GlassCourseDetailsSheetState();
}

class _GlassCourseDetailsSheetState extends ConsumerState<_GlassCourseDetailsSheet> {
  bool _isLoading = true;
  Map<String, dynamic>? _details;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    try {
      final details = await ref.read(scheduleStateProvider.notifier).fetchCourseDetails(
        widget.course.startDateTime!,
        widget.course.codeMatiere ?? '',
      );
      if (mounted) {
        setState(() {
          _details = details;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          if (e.toString().contains('ServerException') || e.toString().contains('403')) {
            _error = null;
          } else {
            _error = 'Impossible de charger les détails';
          }
          _isLoading = false;
        });
      }
    }
  }

  Color get _courseColor {
    if (widget.course.isAnnule) return const Color(0xFFE57373);
    if (widget.course.isModifie) return const Color(0xFFFFB74D);
    return SubjectColors.getColor(widget.course.displayMatiere);
  }

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(currentPaletteProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      decoration: BoxDecoration(
        color: palette.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: palette.textMuted.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Header avec couleur de matière
          Container(
            margin: const EdgeInsets.all(ChanelTheme.spacing4),
            padding: const EdgeInsets.all(ChanelTheme.spacing4),
            decoration: BoxDecoration(
              color: _courseColor.withValues(alpha: isDark ? 0.15 : 0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: _courseColor.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.school_outlined,
                    color: _courseColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: ChanelTheme.spacing3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.course.displayMatiere,
                        style: ChanelTypography.titleMedium.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${widget.course.startTimeFormatted} – ${widget.course.endTimeFormatted}',
                        style: ChanelTypography.bodySmall.copyWith(
                          color: palette.textSecondary,
                        ),
                      ),
                      if (widget.course.displayProf.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.course.displayProf,
                          style: ChanelTypography.bodySmall.copyWith(
                            color: palette.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close, color: palette.textSecondary),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Content
          Expanded(
            child: _buildContent(palette, isDark),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(AppColorPalette palette, bool isDark) {
    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(
          color: palette.primary,
          strokeWidth: 2,
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(ChanelTheme.spacing4),
          child: Text(
            _error!,
            style: ChanelTypography.bodyMedium.copyWith(
              color: palette.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (_details == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(ChanelTheme.spacing4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.inbox_outlined,
                size: 48,
                color: palette.textMuted.withValues(alpha: 0.5),
              ),
              const SizedBox(height: ChanelTheme.spacing3),
              Text(
                'Aucun contenu disponible',
                style: ChanelTypography.bodyMedium.copyWith(
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: ChanelTheme.spacing4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_details!['contenuDeSeance'] != null) ...[
            _DetailSection(
              title: 'Contenu de séance',
              icon: Icons.article_outlined,
              color: const Color(0xFF7BA7BC),
              content: _details!['contenuDeSeance'] as String,
              isDark: isDark,
            ),
            const SizedBox(height: ChanelTheme.spacing4),
          ],
          if (_details!['travailAFaire'] != null) ...[
            _DetailSection(
              title: 'Travail à faire',
              icon: Icons.edit_note,
              color: const Color(0xFFD4A574),
              content: _details!['travailAFaire'] as String,
              isDark: isDark,
            ),
          ],
          const SizedBox(height: ChanelTheme.spacing4),
        ],
      ),
    );
  }
}

/// Section de détail dans le bottom sheet
class _DetailSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final String content;
  final bool isDark;

  const _DetailSection({
    required this.title,
    required this.icon,
    required this.color,
    required this.content,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: ChanelTheme.spacing2),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(ChanelTheme.spacing4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: isDark ? 0.1 : 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: color.withValues(alpha: 0.2),
            ),
          ),
          child: Text(
            content,
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

/// Types de pauses
enum _BreakType {
  morningBreak,   // Récréation du matin
  lunch,          // Pause méridienne
  afternoonBreak, // Récréation de l'après-midi
  generic,        // Pause générique
}

/// Modèle pour une pause
class _BreakItem {
  final _BreakType type;
  final DateTime startTime;
  final DateTime endTime;
  final int durationMinutes;

  const _BreakItem({
    required this.type,
    required this.startTime,
    required this.endTime,
    required this.durationMinutes,
  });

  String get label {
    switch (type) {
      case _BreakType.morningBreak:
        return 'Récréation';
      case _BreakType.lunch:
        return 'Pause déjeuner';
      case _BreakType.afternoonBreak:
        return 'Récréation';
      case _BreakType.generic:
        return 'Pause';
    }
  }

  IconData get icon {
    switch (type) {
      case _BreakType.morningBreak:
      case _BreakType.afternoonBreak:
        return Icons.directions_run;
      case _BreakType.lunch:
        return Icons.restaurant;
      case _BreakType.generic:
        return Icons.pause_circle_outline;
    }
  }

  Color get color {
    switch (type) {
      case _BreakType.morningBreak:
      case _BreakType.afternoonBreak:
        return const Color(0xFF9DB4C0); // Bleu gris
      case _BreakType.lunch:
        return const Color(0xFFD4A574); // Caramel
      case _BreakType.generic:
        return const Color(0xFFB0B0B0); // Gris
    }
  }

  String get timeFormatted {
    final startStr = '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}';
    final endStr = '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}';
    return '$startStr – $endStr';
  }

  String get durationFormatted {
    if (durationMinutes >= 60) {
      final hours = durationMinutes ~/ 60;
      final mins = durationMinutes % 60;
      if (mins == 0) return '${hours}h';
      return '${hours}h${mins.toString().padLeft(2, '0')}';
    }
    return '$durationMinutes min';
  }
}

/// Carte de pause avec style subtil
class _BreakCard extends StatelessWidget {
  final _BreakItem breakItem;
  final AppColorPalette palette;
  final bool isDark;

  const _BreakCard({
    required this.breakItem,
    required this.palette,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: ChanelTheme.spacing2),
      child: Row(
        children: [
          // Ligne gauche
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    breakItem.color.withValues(alpha: 0.3),
                  ],
                ),
              ),
            ),
          ),

          // Contenu central
          Container(
            margin: const EdgeInsets.symmetric(horizontal: ChanelTheme.spacing3),
            padding: const EdgeInsets.symmetric(
              horizontal: ChanelTheme.spacing3,
              vertical: ChanelTheme.spacing2,
            ),
            decoration: BoxDecoration(
              color: breakItem.color.withValues(alpha: isDark ? 0.15 : 0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: breakItem.color.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  breakItem.icon,
                  size: 16,
                  color: breakItem.color,
                ),
                const SizedBox(width: 8),
                Text(
                  breakItem.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: breakItem.color,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  breakItem.durationFormatted,
                  style: TextStyle(
                    fontSize: 11,
                    color: breakItem.color.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),

          // Ligne droite
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    breakItem.color.withValues(alpha: 0.3),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
