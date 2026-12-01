import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_themes.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../shared/widgets/soft_ui.dart';
import '../../data/message_models.dart';
import '../providers/messages_provider.dart';
import 'message_detail_screen.dart';

/// Messagerie : messages reçus, par boîte (famille / élève)
class MessagesScreen extends ConsumerStatefulWidget {
  const MessagesScreen({super.key});

  @override
  ConsumerState<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends ConsumerState<MessagesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(messagesProvider.notifier).refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(currentPaletteProvider);
    final state = ref.watch(messagesProvider);
    final notifier = ref.read(messagesProvider.notifier);

    // Onglet principal : fond transparent, dégradé peint par MainScaffold
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Text(
              'Messages',
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
              ),
            ),
          ),
          if (state.mailboxes.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: PillSegmentedControl(
                labels: [
                  for (final box in state.mailboxes)
                    (state.unread[box.key] ?? 0) > 0
                        ? '${box.label} · ${state.unread[box.key]}'
                        : box.label,
                ],
                selectedIndex: state.selectedIndex,
                onChanged: notifier.selectMailbox,
                palette: palette,
              ),
            ),
          Expanded(child: _buildBody(state, notifier, palette)),
        ],
      ),
      ),
    );
  }

  Widget _buildBody(MessagesState state, MessagesNotifier notifier, AppColorPalette palette) {
    final messages = state.selectedMessages;

    if (state.isLoading && messages.isEmpty) {
      return Center(child: CircularProgressIndicator(color: palette.primary));
    }
    if (state.errorMessage != null && messages.isEmpty) {
      return _EmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Messagerie indisponible',
        subtitle: state.errorMessage!,
        palette: palette,
        onRetry: notifier.refresh,
      );
    }
    if (messages.isEmpty) {
      return RefreshIndicator(
        onRefresh: notifier.refresh,
        color: palette.primary,
        child: ListView(
          children: [
            const SizedBox(height: 80),
            _EmptyState(
              icon: Icons.mark_email_read_outlined,
              title: 'Aucun message',
              subtitle: 'Les messages de l\'établissement apparaîtront ici.',
              palette: palette,
            ),
          ],
        ),
      );
    }

    // Regroupement par jour (liste triée du plus récent au plus ancien)
    final sections = <String, List<MessageSummary>>{};
    for (final m in messages) {
      sections.putIfAbsent(_dayLabel(m.date), () => []).add(m);
    }

    return RefreshIndicator(
      onRefresh: notifier.refresh,
      color: palette.primary,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels > n.metrics.maxScrollExtent - 400) notifier.loadMore();
          return false;
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            for (final entry in sections.entries) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 12, bottom: 10),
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
              for (final m in entry.value)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _MessageTile(
                    message: m,
                    palette: palette,
                    // Navigateur racine : lecture en plein écran, au-dessus
                    // de la barre (et non empilée dans l'onglet)
                    onTap: () => Navigator.of(context, rootNavigator: true).push(
                      MaterialPageRoute(
                        builder: (_) => MessageDetailScreen(
                          mailbox: state.selected!,
                          message: m,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
            if (state.isLoadingMore)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: CircularProgressIndicator(color: palette.primary),
                ),
              ),
          ],
        ),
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
    return DateFormat(day.year == today.year ? 'EEEE d MMMM' : 'd MMMM y', 'fr_FR').format(day);
  }
}

class _MessageTile extends StatelessWidget {
  final MessageSummary message;
  final AppColorPalette palette;
  final VoidCallback onTap;

  const _MessageTile({required this.message, required this.palette, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final unread = !message.read;
    final initials = message.senderName
        .split(' ')
        .where((w) => w.isNotEmpty && w[0].toUpperCase() != w[0].toLowerCase())
        .where((w) => !['M.', 'Mme', 'Mlle', 'Mr'].contains(w))
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    final time = message.date == null ? '' : DateFormat('HH:mm').format(message.date!);

    return SoftCard(
      palette: palette,
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: (unread ? palette.secondary : palette.primary).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Text(
              initials.isEmpty ? '✉' : initials,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: unread ? palette.secondary : palette.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        message.senderName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: unread ? FontWeight.w800 : FontWeight.w600,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                    if (message.attachments.isNotEmpty) ...[
                      Icon(Icons.attach_file_rounded, size: 16, color: palette.textTertiary),
                      const SizedBox(width: 4),
                    ],
                    Text(time, style: TextStyle(fontSize: 12, color: palette.textTertiary)),
                    if (unread) ...[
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
                const SizedBox(height: 2),
                Text(
                  message.subject,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                    color: unread ? palette.textPrimary : palette.textSecondary,
                    height: 1.3,
                  ),
                ),
                if (message.senderRole.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    message.senderRole,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: palette.textTertiary),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final AppColorPalette palette;
  final Future<void> Function()? onRetry;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.palette,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TintedIcon(icon: icon, color: palette.primary, size: 64),
            const SizedBox(height: 16),
            Text(
              title,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: palette.textPrimary),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: palette.textSecondary),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              TextButton(onPressed: onRetry, child: const Text('Réessayer')),
            ],
          ],
        ),
      ),
    );
  }
}
