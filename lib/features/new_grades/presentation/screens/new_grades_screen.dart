import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/text_format.dart';
import '../../../../core/theme/app_themes.dart';
import '../../../../core/theme/chanel_typography.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../shared/widgets/soft_ui.dart';
import '../../../../shared/widgets/subject_icon.dart';
import '../../../grades/data/models/grade_model.dart';
import '../../../grades/presentation/providers/grades_provider.dart';
import '../../../grades/presentation/widgets/grade_card.dart';
import '../providers/new_grades_provider.dart';

/// Fil des notes, de la plus récemment arrivée dans l'app à la plus ancienne
class NewGradesScreen extends ConsumerStatefulWidget {
  const NewGradesScreen({super.key});

  @override
  ConsumerState<NewGradesScreen> createState() => _NewGradesScreenState();
}

class _NewGradesScreenState extends ConsumerState<NewGradesScreen> {
  /// Dernière consultation AVANT cette visite : les notes arrivées depuis
  /// restent marquées « nouveau » tant que l'écran est ouvert
  DateTime? _cutoff;
  bool _cutoffReady = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final previous =
          await ref.read(gradeArrivalProvider.notifier).markViewed();
      if (!mounted) return;
      setState(() {
        _cutoff = previous;
        _cutoffReady = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(currentPaletteProvider);
    final feed = ref.watch(gradeFeedProvider);
    final isLoading = ref.watch(gradesStateProvider.select((s) => s.isLoading));

    // Avant markViewed, utiliser l'état courant pour éviter un clignotement
    final cutoff =
        _cutoffReady ? _cutoff : ref.read(gradeArrivalProvider).lastViewed;
    final unreadCount = feed.where((i) => i.isUnreadSince(cutoff)).length;

    return SubPageScaffold(
      title: 'Nouvelles notes',
      palette: palette,
      onBack: () => context.canPop() ? context.pop() : context.go('/dashboard'),
      body: RefreshIndicator(
        color: palette.primary,
        onRefresh: () => ref
            .read(gradesStateProvider.notifier)
            .fetchGrades(forceRefresh: true),
        child: feed.isEmpty
            ? _buildEmpty(palette, isLoading)
            : _buildFeed(feed, cutoff, unreadCount, palette),
      ),
    );
  }

  Widget _buildEmpty(AppColorPalette palette, bool isLoading) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 120),
        Center(
          child: isLoading
              ? CircularProgressIndicator(color: palette.primary)
              : Text(
                  'Aucune note pour le moment',
                  style: ChanelTypography.bodyMedium
                      .copyWith(color: palette.textMuted),
                ),
        ),
      ],
    );
  }

  Widget _buildFeed(
    List<GradeFeedItem> feed,
    DateTime? cutoff,
    int unreadCount,
    AppColorPalette palette,
  ) {
    // Regrouper par jour (le fil est déjà trié)
    final sections = <String, List<GradeFeedItem>>{};
    for (final item in feed) {
      sections.putIfAbsent(_dayLabel(item.sortDate), () => []).add(item);
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        if (unreadCount > 0) _buildSummary(unreadCount, palette),
        for (final entry in sections.entries) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 16, bottom: 10),
            child: Text(
              entry.key.toUpperCase(),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: palette.textTertiary,
              ),
            ),
          ),
          for (final item in entry.value)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _GradeFeedTile(
                item: item,
                isUnread: item.isUnreadSince(cutoff),
                palette: palette,
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildSummary(int unreadCount, AppColorPalette palette) {
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: palette.secondary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, size: 20, color: palette.secondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              unreadCount == 1
                  ? '1 nouvelle note depuis votre dernière visite'
                  : '$unreadCount nouvelles notes depuis votre dernière visite',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _dayLabel(DateTime? date) {
    if (date == null) return 'Date inconnue';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Aujourd\'hui';
    if (diff == 1) return 'Hier';
    final pattern = day.year == today.year ? 'EEEE d MMMM' : 'EEEE d MMMM y';
    return DateFormat(pattern, 'fr_FR').format(day);
  }
}

class _GradeFeedTile extends StatelessWidget {
  final GradeFeedItem item;
  final bool isUnread;
  final AppColorPalette palette;

  const _GradeFeedTile({
    required this.item,
    required this.isUnread,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final grade = item.grade;
    final sur20 = grade.valeurSur20;
    final gradeColor =
        sur20 != null ? palette.gradeColor(sur20) : palette.textSecondary;
    final visual = subjectVisual(grade.codeMatiere, item.subjectName, palette);

    final details = <String>[
      if (grade.devoir.isNotEmpty) grade.devoir,
      if (grade.coefDouble != 1.0) 'Coef ${grade.coef}',
      if (grade.nonSignificatif) 'Non significative',
    ];
    final time = _timeLabel();

    return SoftCard(
      palette: palette,
      padding: const EdgeInsets.all(14),
      onTap: () => GradeCard.showDetailSheet(context, grade, palette: palette),
      child: Row(
        children: [
          TintedIcon(icon: visual.icon, color: visual.color, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        prettySubject(item.subjectName),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                    if (time.isNotEmpty)
                      Text(
                        time,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.textTertiary,
                        ),
                      ),
                    if (isUnread) ...[
                      const SizedBox(width: 6),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: palette.secondary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ],
                ),
                if (details.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    details.join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      color: palette.textSecondary,
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: gradeColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              gradeLabel(grade.valeur, grade.noteSur),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: gradeColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// « 14:32 » si l'heure d'arrivée est connue, sinon la date du devoir
  String _timeLabel() {
    if (item.hasExactArrival) {
      return DateFormat('HH:mm').format(item.arrivedAt!);
    }
    final devoirDate = item.grade.dateTime;
    if (devoirDate != null) {
      return DateFormat('d MMM', 'fr_FR').format(devoirDate);
    }
    return '';
  }
}
