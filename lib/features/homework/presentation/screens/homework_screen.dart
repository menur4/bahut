import 'package:flutter/material.dart';
import 'package:flutter_platform_widgets/flutter_platform_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_themes.dart';
import '../../../../core/theme/chanel_theme.dart';
import '../../../../core/theme/chanel_typography.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/utils/text_format.dart';
import '../../../../shared/widgets/skeleton_widgets.dart';
import '../../../../shared/widgets/soft_ui.dart';
import '../../../../shared/widgets/subject_icon.dart';
import '../../data/models/homework_model.dart';
import '../providers/homework_provider.dart';

void _showDetail(BuildContext context, HomeworkModel homework, AppColorPalette palette, WidgetRef ref) {
  final contentFuture = ref.read(homeworkStateProvider.notifier).fetchHomeworkContent(homework);
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _HomeworkDetailSheet(
      homework: homework,
      palette: palette,
      contentFuture: contentFuture,
    ),
  );
}

/// Écran des devoirs / cahier de texte
class HomeworkScreen extends ConsumerStatefulWidget {
  /// Intégré à l'Agenda : sans grand titre (porté par l'Agenda)
  final bool embedded;

  const HomeworkScreen({super.key, this.embedded = false});

  @override
  ConsumerState<HomeworkScreen> createState() => _HomeworkScreenState();
}

class _HomeworkScreenState extends ConsumerState<HomeworkScreen> {
  bool _showCompleted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(homeworkStateProvider.notifier).fetchHomework();
    });
  }

  Future<void> _refresh() async {
    await ref
        .read(homeworkStateProvider.notifier)
        .fetchHomework(forceRefresh: true);
  }

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(currentPaletteProvider);
    final state = ref.watch(homeworkStateProvider);

    // Fond transparent : le dégradé est peint par MainScaffold
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        top: !widget.embedded,
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.embedded) const SizedBox(height: 4) else Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Text(
                'Devoirs',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: PillSegmentedControl(
                labels: const ['À faire', 'Tout'],
                selectedIndex: _showCompleted ? 1 : 0,
                onChanged: (i) => setState(() => _showCompleted = i == 1),
                palette: palette,
              ),
            ),
            Expanded(child: _buildBody(state, palette)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(HomeworkState state, AppColorPalette palette) {
    if (state.isLoading && state.data == null) {
      return const SkeletonHomeworkScreen();
    }

    if (state.errorMessage != null && state.data == null) {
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

    final data = state.data;
    if (data == null || data.homeworks.isEmpty) {
      return _buildEmptyState(palette);
    }

    // Filtrer selon l'état _showCompleted
    final sortedDates = data.sortedByDate;
    final filteredDates = <String, List<HomeworkModel>>{};

    for (final entry in sortedDates.entries) {
      final filtered = entry.value.where((h) {
        if (_showCompleted) return true;
        return !h.effectue;
      }).toList();
      if (filtered.isNotEmpty) {
        filteredDates[entry.key] = filtered;
      }
    }

    if (filteredDates.isEmpty) {
      return _buildEmptyState(
        palette,
        icon: Icons.check_circle,
        title: 'Tout est fait !',
        subtitle: 'Activez le filtre pour voir les devoirs effectués.',
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      color: palette.primary,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        itemCount: filteredDates.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _HomeworkSummary(data: data, palette: palette);
          }
          final dateStr = filteredDates.keys.elementAt(index - 1);
          final homeworks = filteredDates[dateStr]!;
          return _DateSection(
            dateStr: dateStr,
            homeworks: homeworks,
            palette: palette,
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(
    AppColorPalette palette, {
    IconData icon = Icons.assignment_outlined,
    String title = 'Aucun devoir',
    String subtitle = 'Vous n\'avez pas de devoirs pour le moment.',
  }) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 64,
            color: palette.textMuted,
          ),
          const SizedBox(height: ChanelTheme.spacing4),
          Text(
            title,
            style: ChanelTypography.titleLarge.copyWith(
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: ChanelTheme.spacing2),
          Text(
            subtitle,
            style: ChanelTypography.bodyMedium.copyWith(
              color: palette.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _DateSection extends ConsumerWidget {
  final String dateStr;
  final List<HomeworkModel> homeworks;
  final AppColorPalette palette;

  const _DateSection({
    required this.dateStr,
    required this.homeworks,
    required this.palette,
  });

  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      final now = DateTime.now();
      final tomorrow = now.add(const Duration(days: 1));

      if (date.day == now.day &&
          date.month == now.month &&
          date.year == now.year) {
        return 'Aujourd\'hui';
      }
      if (date.day == tomorrow.day &&
          date.month == tomorrow.month &&
          date.year == tomorrow.year) {
        return 'Demain';
      }

      final format = DateFormat('EEEE d MMMM', 'fr_FR');
      return format.format(date);
    } catch (_) {
      return dateStr;
    }
  }

  bool _isOverdue(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      final now = DateTime.now();
      return date.isBefore(DateTime(now.year, now.month, now.day));
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOverdue = _isOverdue(dateStr);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, top: 12, bottom: 10),
          child: Row(
            children: [
              Text(
                _formatDate(dateStr).toUpperCase(),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: isOverdue ? palette.error : palette.textTertiary,
                ),
              ),
              if (isOverdue) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: palette.error.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'En retard',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: palette.error,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        ...homeworks.map((homework) => _HomeworkCard(
          homework: homework,
          palette: palette,
          onTap: () => _showDetail(context, homework, palette, ref),
        )),
        const SizedBox(height: 4),
      ],
    );
  }
}

class _HomeworkCard extends StatelessWidget {
  final HomeworkModel homework;
  final AppColorPalette palette;
  final VoidCallback onTap;

  const _HomeworkCard({
    required this.homework,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final subject = homework.matiere ?? 'Matière';
    final visual = subjectVisual(homework.codeMatiere ?? '', subject, palette);
    final done = homework.effectue;
    final preview = homework.contenu.trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        palette: palette,
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Opacity(
              opacity: done ? 0.5 : 1,
              child: TintedIcon(icon: visual.icon, color: visual.color, size: 46),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    prettySubject(subject),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: done ? palette.textTertiary : palette.textPrimary,
                      decoration: done ? TextDecoration.lineThrough : null,
                      decorationColor: palette.textTertiary,
                    ),
                  ),
                  if (preview.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      preview,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        color: palette.textSecondary,
                        height: 1.3,
                      ),
                    ),
                  ],
                  if (homework.isInterrogation || homework.rendpieces) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (homework.isInterrogation)
                          _Chip(
                            label: 'Contrôle',
                            color: palette.warning,
                          ),
                        if (homework.rendpieces)
                          _Chip(
                            label: 'À rendre',
                            color: palette.info,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            // Coche : pleine si effectué
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? palette.primary : Colors.transparent,
                border: done
                    ? null
                    : Border.all(color: palette.borderMedium, width: 1.5),
              ),
              child: done
                  ? Icon(Icons.check_rounded, size: 20, color: palette.textInverse)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Petite étiquette colorée (« Contrôle », « À rendre »)
class _Chip extends StatelessWidget {
  final String label;
  final Color color;

  const _Chip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

/// Synthèse : devoirs à faire, contrôles à venir, progression
class _HomeworkSummary extends StatelessWidget {
  final HomeworkData data;
  final AppColorPalette palette;

  const _HomeworkSummary({required this.data, required this.palette});

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    final upcoming = data.homeworks.where((h) {
      final due = h.dueDate;
      return due != null && !due.isBefore(start);
    }).toList();
    final done = upcoming.where((h) => h.effectue).length;
    final todo = upcoming.length - done;
    final tests = upcoming.where((h) => h.isInterrogation && !h.effectue).length;
    final progress = upcoming.isEmpty ? 1.0 : done / upcoming.length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SoftCard(
        palette: palette,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                TintedIcon(
                  icon: Icons.menu_book_rounded,
                  color: palette.primary,
                  size: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        todo == 0
                            ? 'Tout est fait 🎉'
                            : '$todo devoir${todo > 1 ? 's' : ''} à faire',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                      Text(
                        tests == 0
                            ? 'Aucun contrôle à venir'
                            : '$tests contrôle${tests > 1 ? 's' : ''} à venir',
                        style: TextStyle(
                          fontSize: 14,
                          color: tests == 0
                              ? palette.textSecondary
                              : palette.warning,
                          fontWeight:
                              tests == 0 ? FontWeight.w400 : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '$done/${upcoming.length}',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: palette.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: palette.textPrimary.withValues(alpha: 0.06),
                valueColor: AlwaysStoppedAnimation(palette.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Bottom sheet de détail d'un devoir
// ─────────────────────────────────────────────────────────────────────────────

class _HomeworkDetailSheet extends StatelessWidget {
  final HomeworkModel homework;
  final AppColorPalette palette;
  final Future<String> contentFuture;

  const _HomeworkDetailSheet({
    required this.homework,
    required this.palette,
    required this.contentFuture,
  });

  Color _getMatiereColor(String? matiere) {
    if (matiere == null) return const Color(0xFF9E9E9E);
    final m = matiere.toLowerCase();
    if (m.contains('math')) return const Color(0xFF4CAF50);
    if (m.contains('français') || m.contains('francais')) return const Color(0xFF2196F3);
    if (m.contains('anglais')) return const Color(0xFFE91E63);
    if (m.contains('histoire') || m.contains('géo')) return const Color(0xFFFF9800);
    if (m.contains('physique') || m.contains('chimie')) return const Color(0xFF9C27B0);
    if (m.contains('svt') || m.contains('bio')) return const Color(0xFF4CAF50);
    if (m.contains('sport') || m.contains('eps')) return const Color(0xFFFF5722);
    return const Color(0xFF9E9E9E);
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return '—';
    try {
      final date = dateStr.contains('-')
          ? DateTime.parse(dateStr)
          : () {
              final parts = dateStr.split('/');
              return DateTime(int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
            }();
      return DateFormat('EEEE d MMMM yyyy', 'fr_FR').format(date);
    } catch (_) {
      return dateStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _getMatiereColor(homework.matiere);

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (_, controller) => Container(
        decoration: BoxDecoration(
          color: palette.backgroundPrimary,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Handle
            Container(
              margin: const EdgeInsets.symmetric(vertical: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: palette.borderLight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: ListView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                children: [
                  // En-tête matière
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 48,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              homework.matiere ?? 'Matière',
                              style: ChanelTypography.titleMedium.copyWith(
                                color: palette.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (homework.isInterrogation)
                              Container(
                                margin: const EdgeInsets.only(top: 4),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: palette.warning.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(ChanelTheme.radiusSm),
                                ),
                                child: Text(
                                  'Évaluation',
                                  style: ChanelTypography.labelSmall.copyWith(color: palette.warning),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (homework.effectue)
                        Icon(Icons.check_circle, color: palette.success, size: 28),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Dates
                  _InfoRow(
                    icon: Icons.calendar_today_outlined,
                    label: 'Donné le',
                    value: _formatDate(homework.donneLe),
                    palette: palette,
                  ),
                  const SizedBox(height: 10),
                  _InfoRow(
                    icon: Icons.event_outlined,
                    label: 'Pour le',
                    value: _formatDate(homework.pourLe),
                    palette: palette,
                    highlight: true,
                  ),

                  // Contenu (chargé via API)
                  const SizedBox(height: 20),
                  FutureBuilder<String>(
                    future: contentFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return Center(child: CircularProgressIndicator(color: palette.primary));
                      }
                      final contenu = snapshot.data ?? '';
                      if (contenu.isEmpty) {
                        return Text(
                          'Aucun détail disponible',
                          style: ChanelTypography.bodyMedium.copyWith(
                            color: palette.textMuted,
                            fontStyle: FontStyle.italic,
                          ),
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TRAVAIL À FAIRE',
                            style: ChanelTypography.labelMedium.copyWith(
                              color: palette.textTertiary,
                              letterSpacing: ChanelTypography.letterSpacingWider,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            contenu,
                            style: ChanelTypography.bodyMedium.copyWith(
                              color: palette.textPrimary,
                              height: 1.5,
                            ),
                          ),
                        ],
                      );
                    },
                  ),

                  // Badges d'information
                  if (homework.rendpieces || homework.documentsAFaire) ...[
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (homework.rendpieces)
                          _Badge(
                            icon: Icons.upload_file_outlined,
                            label: 'Travail à rendre',
                            color: palette.warning,
                            palette: palette,
                          ),
                        if (homework.documentsAFaire)
                          _Badge(
                            icon: Icons.attach_file,
                            label: 'Documents à faire',
                            color: palette.primary,
                            palette: palette,
                          ),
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
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final AppColorPalette palette;
  final bool highlight;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.palette,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: highlight ? palette.primary : palette.textMuted),
        const SizedBox(width: 10),
        Text(
          '$label : ',
          style: ChanelTypography.bodyMedium.copyWith(color: palette.textSecondary),
        ),
        Expanded(
          child: Text(
            value,
            style: ChanelTypography.bodyMedium.copyWith(
              color: highlight ? palette.primary : palette.textPrimary,
              fontWeight: highlight ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final AppColorPalette palette;

  const _Badge({
    required this.icon,
    required this.label,
    required this.color,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(ChanelTheme.radiusSm),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: ChanelTypography.labelSmall.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}
