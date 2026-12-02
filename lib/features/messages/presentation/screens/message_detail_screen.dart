import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/theme_provider.dart';
import '../../../../shared/widgets/soft_ui.dart';
import '../../data/message_models.dart';
import '../providers/messages_provider.dart';

/// Lecture d'un message (l'ouvrir le marque comme lu sur École Directe)
class MessageDetailScreen extends ConsumerStatefulWidget {
  final Mailbox mailbox;
  final MessageSummary message;

  const MessageDetailScreen({
    super.key,
    required this.mailbox,
    required this.message,
  });

  @override
  ConsumerState<MessageDetailScreen> createState() =>
      _MessageDetailScreenState();
}

class _MessageDetailScreenState extends ConsumerState<MessageDetailScreen> {
  late Future<String> _content;

  @override
  void initState() {
    super.initState();
    _content = ref
        .read(messagesProvider.notifier)
        .openMessage(widget.mailbox, widget.message);
  }

  /// Pièces jointes en cours de téléchargement (id)
  final Set<int> _downloading = {};

  Future<void> _openAttachment(MessageAttachment file) async {
    if (_downloading.contains(file.id)) return;
    setState(() => _downloading.add(file.id));
    try {
      final local = await ref
          .read(messagesProvider.notifier)
          .downloadAttachment(file);
      final result = await OpenFilex.open(local.path);
      if (result.type != ResultType.done && mounted) {
        _showError(
          result.type == ResultType.noAppToOpen
              ? 'Aucune application pour ouvrir « ${file.name} »'
              : 'Impossible d\'ouvrir « ${file.name} »',
        );
      }
    } catch (e) {
      debugPrint('[MESSAGES] Pièce jointe ${file.id}: $e');
      if (mounted) _showError(MessagesNotifier.attachmentErrorText(e));
    } finally {
      if (mounted) setState(() => _downloading.remove(file.id));
    }
  }

  void _showError(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(currentPaletteProvider);
    final m = widget.message;
    final date = m.date == null
        ? ''
        : DateFormat('EEEE d MMMM y · HH:mm', 'fr_FR').format(m.date!);

    return SubPageScaffold(
      title: 'Message',
      palette: palette,
      withBackground: true,
      onBack: () => Navigator.of(context).pop(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          // En-tête : objet, expéditeur, date
          SoftCard(
            palette: palette,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.subject,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    TintedIcon(
                      icon: Icons.person_outline_rounded,
                      color: palette.primary,
                      size: 40,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.senderName,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                          Text(
                            [
                              if (m.senderRole.isNotEmpty) m.senderRole,
                              date,
                            ].join(' · '),
                            style: TextStyle(
                              fontSize: 13,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (m.attachments.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final a in m.attachments)
                        Material(
                          color: palette.info.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _openAttachment(a),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _downloading.contains(a.id)
                                      ? SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: palette.info,
                                          ),
                                        )
                                      : Icon(
                                          Icons.attach_file_rounded,
                                          size: 16,
                                          color: palette.info,
                                        ),
                                  const SizedBox(width: 4),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 220,
                                    ),
                                    child: Text(
                                      a.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: palette.info,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Touchez une pièce jointe pour l\'ouvrir.',
                    style: TextStyle(fontSize: 12, color: palette.textTertiary),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Contenu
          SoftCard(
            palette: palette,
            padding: const EdgeInsets.all(18),
            child: FutureBuilder<String>(
              future: _content,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Center(
                      child: CircularProgressIndicator(color: palette.primary),
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return Text(
                    'Impossible de charger ce message : ${snapshot.error}',
                    style: TextStyle(fontSize: 14, color: palette.error),
                  );
                }
                final html = snapshot.data ?? '';
                if (html.trim().isEmpty) {
                  return Text(
                    'Message sans contenu.',
                    style: TextStyle(
                      fontSize: 14,
                      color: palette.textSecondary,
                    ),
                  );
                }
                return HtmlWidget(
                  html,
                  textStyle: TextStyle(
                    fontSize: 15,
                    height: 1.45,
                    color: palette.textPrimary,
                  ),
                  onTapUrl: _openUrl,
                  // Couleurs de texte imposées par le message ignorées en mode
                  // sombre (texte noir sur fond sombre sinon)
                  customStylesBuilder: palette.isDark
                      ? (element) => {
                          'color': 'inherit',
                          'background-color': 'transparent',
                        }
                      : null,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
