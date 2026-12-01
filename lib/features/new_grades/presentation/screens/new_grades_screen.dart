import 'package:flutter/material.dart';
import 'package:flutter_platform_widgets/flutter_platform_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/utils/text_format.dart';
import '../../../../core/theme/app_themes.dart';
import '../../../../core/theme/chanel_theme.dart';
import '../../../../core/theme/chanel_typography.dart';
import '../../../../core/theme/theme_provider.dart';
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

    return PlatformScaffold(
      backgroundColor: palette.backgroundSecondary,
      appBar: PlatformAppBar(
        title: Text(
          'NOUVELLES NOTES',
          style: ChanelTypography.titleMedium.copyWith(
            letterSpacing: ChanelTypography.letterSpacingWider,
          ),
        ),
        material: (_, __) => MaterialAppBarData(
          centerTitle: true,
          elevation: 0,
          backgroundColor: palette.backgroundPrimary,
        ),
        cupertino: (_, __) => CupertinoNavigationBarData(
          border: null,
          backgroundColor: palette.backgroundPrimary,
        ),
      ),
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
      padding: const EdgeInsets.all(ChanelTheme.spacing4),
      children: [
        _buildSummary(unreadCount, palette),
        for (final entry in sections.entries) ...[
          const SizedBox(height: ChanelTheme.spacing4),
          Padding(
            padding: const EdgeInsets.only(
              left: ChanelTheme.spacing1,
              bottom: ChanelTheme.spacing2,
            ),
            child: Text(
              entry.key.toUpperCase(),
              style: ChanelTypography.labelSmall.copyWith(
                color: palette.textTertiary,
                letterSpacing: 1.5,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: palette.backgroundCard,
              borderRadius: BorderRadius.circular(ChanelTheme.radiusLg),
              border: Border.all(color: palette.borderLight),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < entry.value.length; i++) ...[
                  if (i > 0)
                    Divider(height: 1, indent: 16, color: palette.borderLight),
                  _GradeFeedTile(
                    item: entry.value[i],
                    isUnread: entry.value[i].isUnreadSince(cutoff),
                    palette: palette,
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: ChanelTheme.spacing8),
      ],
    );
  }

  Widget _buildSummary(int unreadCount, AppColorPalette palette) {
    final hasUnread = unreadCount > 0;
    return Container(
      padding: const EdgeInsets.all(ChanelTheme.spacing4),
      decoration: BoxDecoration(
        color: hasUnread
            ? palette.info.withValues(alpha: 0.08)
            : palette.backgroundCard,
        borderRadius: BorderRadius.circular(ChanelTheme.radiusLg),
        border: Border.all(
          color: hasUnread
              ? palette.info.withValues(alpha: 0.3)
              : palette.borderLight,
        ),
      ),
      child: Row(
        children: [
          Icon(
            hasUnread
                ? Icons.mark_email_unread_outlined
                : Icons.done_all_rounded,
            color: hasUnread ? palette.info : palette.textTertiary,
          ),
          const SizedBox(width: ChanelTheme.spacing3),
          Expanded(
            child: Text(
              hasUnread
                  ? unreadCount == 1
                      ? '1 nouvelle note depuis votre dernière visite'
                      : '$unreadCount nouvelles notes depuis votre dernière visite'
                  : 'Vous êtes à jour : aucune nouvelle note depuis votre dernière visite',
              style: ChanelTypography.bodyMedium.copyWith(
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
        sur20 != null ? palette.gradeColor(sur20) : palette.textPrimary;

    final details = <String>[
      if (grade.devoir.isNotEmpty) grade.devoir,
      if (grade.coefDouble != 1.0) 'Coef ${grade.coef}',
      if (grade.nonSignificatif) 'Non significative',
    ];

    return InkWell(
      onTap: () => GradeCard.showDetailSheet(context, grade, palette: palette),
      child: Container(
        color: isUnread ? palette.info.withValues(alpha: 0.05) : null,
        padding: const EdgeInsets.all(ChanelTheme.spacing4),
        child: Row(
          children: [
            // Indicateur « nouveau »
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: ChanelTheme.spacing3),
              decoration: BoxDecoration(
                color: isUnread ? palette.info : Colors.transparent,
                shape: BoxShape.circle,
              ),
            ),

            // Matière + devoir
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    prettySubject(item.subjectName),
                    style: ChanelTypography.bodyMedium.copyWith(
                      fontWeight: isUnread ? FontWeight.w700 : FontWeight.w500,
                      color: palette.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (details.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      details.join(' · '),
                      style: ChanelTypography.bodySmall.copyWith(
                        color: palette.textTertiary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  if (_timeLabel().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      _timeLabel(),
                      style: ChanelTypography.labelSmall.copyWith(
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(width: ChanelTheme.spacing3),

            // Note
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: ChanelTheme.spacing3,
                vertical: ChanelTheme.spacing2,
              ),
              decoration: BoxDecoration(
                color: sur20 != null
                    ? gradeColor.withValues(alpha: 0.1)
                    : palette.backgroundTertiary,
                borderRadius: BorderRadius.circular(ChanelTheme.radiusMd),
              ),
              child: Text(
                gradeLabel(grade.valeur, grade.noteSur),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: gradeColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// « Arrivée à 14:32 » si l'heure exacte est connue, sinon la date du devoir
  String _timeLabel() {
    final parts = <String>[];
    if (item.hasExactArrival) {
      parts.add('Arrivée à ${DateFormat('HH:mm').format(item.arrivedAt!)}');
    }
    final devoirDate = item.grade.dateTime;
    if (devoirDate != null) {
      parts.add('Devoir du ${DateFormat('d MMM', 'fr_FR').format(devoirDate)}');
    }
    return parts.join(' · ');
  }
}
