import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/network/api_client.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/message_models.dart';
import '../../data/messages_local_store.dart';
import '../../data/messages_repository.dart';

/// État de la messagerie
class MessagesState {
  final List<Mailbox> mailboxes;
  final int selectedIndex;
  final Map<String, List<MessageSummary>> messages;
  final Map<String, int> unread;
  final Map<String, int> total;
  final Map<String, int> loadedPages;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;

  const MessagesState({
    this.mailboxes = const [],
    this.selectedIndex = 0,
    this.messages = const {},
    this.unread = const {},
    this.total = const {},
    this.loadedPages = const {},
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
  });

  Mailbox? get selected =>
      mailboxes.isEmpty ? null : mailboxes[selectedIndex.clamp(0, mailboxes.length - 1)];

  List<MessageSummary> get selectedMessages =>
      selected == null ? const [] : messages[selected!.key] ?? const [];

  bool get hasMore {
    final box = selected;
    if (box == null) return false;
    return (messages[box.key]?.length ?? 0) < (total[box.key] ?? 0);
  }

  /// Non-lus toutes boîtes confondues (pastille de l'enveloppe)
  int get totalUnread => unread.values.fold(0, (a, b) => a + b);

  MessagesState copyWith({
    List<Mailbox>? mailboxes,
    int? selectedIndex,
    Map<String, List<MessageSummary>>? messages,
    Map<String, int>? unread,
    Map<String, int>? total,
    Map<String, int>? loadedPages,
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
  }) {
    return MessagesState(
      mailboxes: mailboxes ?? this.mailboxes,
      selectedIndex: selectedIndex ?? this.selectedIndex,
      messages: messages ?? this.messages,
      unread: unread ?? this.unread,
      total: total ?? this.total,
      loadedPages: loadedPages ?? this.loadedPages,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: errorMessage,
    );
  }
}

final messagesProvider =
    StateNotifierProvider<MessagesNotifier, MessagesState>((ref) {
  return MessagesNotifier(ref);
});

class MessagesNotifier extends StateNotifier<MessagesState> {
  final Ref _ref;
  static const _perPage = 30;

  /// Contenus déjà chargés (clé : boîte/id)
  final Map<String, String> _contentCache = {};

  MessagesNotifier(this._ref) : super(const MessagesState()) {
    // Changement d'élève ou de compte : nouvelles boîtes
    _ref.listen<int?>(
      authStateProvider.select((s) => s.selectedChild?.id),
      (previous, next) {
        if (previous != next) refresh();
      },
    );
  }

  MessagesRepository get _repo => MessagesRepository(_ref.read(apiClientProvider));

  /// Exécute un appel ; si la session a expiré (520/525, p. ex. après une
  /// reconnexion de la synchro en arrière-plan), se reconnecte une fois et réessaie.
  Future<T> _withReauth<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on AuthException catch (e) {
      if (!e.isTokenExpired) rethrow;
      debugPrint('[MESSAGES] Session expirée, reconnexion…');
      final ok = await _ref.read(authStateProvider.notifier).refreshToken();
      if (!ok) rethrow;
      return await call();
    }
  }

  static String _errorText(Object e) {
    if (e is MessagesException) return e.message;
    if (e is NetworkException) return e.message;
    if (e is AuthException) {
      return e.isTokenExpired ? 'Session expirée, veuillez vous reconnecter' : e.message;
    }
    if (e is ServerException) return 'Serveur École Directe injoignable';
    return 'Messagerie indisponible';
  }

  /// Boîtes du compte : famille + élève pour un parent, la sienne pour un élève
  Future<List<Mailbox>> _resolveMailboxes() async {
    final auth = _ref.read(authStateProvider);
    final child = auth.selectedChild;
    final type = auth.user?.typeCompte ??
        auth.savedAccounts
            .where((a) => a.username == auth.currentUsername)
            .map((a) => a.typeCompte)
            .firstOrNull ??
        '';
    final userId = int.tryParse(
      await const FlutterSecureStorage().read(key: AppConstants.secureStorageUserId) ?? '',
    );
    final isStudentAccount = type == 'E';
    final childLabel = child == null
        ? 'Élève'
        : child.prenom.isEmpty
            ? 'Élève'
            : child.prenom[0].toUpperCase() + child.prenom.substring(1).toLowerCase();

    if (isStudentAccount) {
      final id = child?.id ?? userId;
      return id == null ? const [] : [Mailbox(kind: 'eleves', ownerId: id, label: childLabel)];
    }
    return [
      if (userId != null) Mailbox(kind: 'familles', ownerId: userId, label: 'Famille'),
      if (child != null) Mailbox(kind: 'eleves', ownerId: child.id, label: childLabel),
    ];
  }

  /// Recharge la première page de chaque boîte
  Future<void> refresh() async {
    if (_ref.read(authStateProvider).isDemoMode) {
      state = const MessagesState();
      return;
    }
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final boxes = await _resolveMailboxes();
      final prefs = await SharedPreferences.getInstance();
      await MessagesLocalStore.writeMailboxes(prefs, boxes);

      final messages = <String, List<MessageSummary>>{};
      final unread = <String, int>{};
      final total = <String, int>{};
      final pages = <String, int>{};
      // Une boîte en erreur (famille ou élève) ne bloque pas les autres
      Object? firstError;
      for (final box in boxes) {
        try {
          final page = await _withReauth(() => _repo.fetchReceived(box, perPage: _perPage));
          messages[box.key] = page.messages;
          unread[box.key] = page.unreadCount;
          total[box.key] = page.totalCount;
          pages[box.key] = 1;
          // Affichés dans l'app : ne plus les notifier en arrière-plan
          await MessagesLocalStore.addSeen(prefs, box, page.messages.map((m) => m.id));
        } catch (e) {
          debugPrint('[MESSAGES] Boîte ${box.key} en erreur: $e');
          firstError ??= e;
        }
      }
      if (firstError != null && messages.isEmpty) throw firstError;
      if (!mounted) return;
      state = state.copyWith(
        mailboxes: boxes,
        selectedIndex: state.selectedIndex.clamp(0, boxes.isEmpty ? 0 : boxes.length - 1),
        messages: messages,
        unread: unread,
        total: total,
        loadedPages: pages,
        isLoading: false,
      );
    } catch (e) {
      debugPrint('[MESSAGES] Erreur: $e');
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: _errorText(e),
      );
    }
  }

  void selectMailbox(int index) => state = state.copyWith(selectedIndex: index);

  /// Page suivante de la boîte sélectionnée
  Future<void> loadMore() async {
    final box = state.selected;
    if (box == null || state.isLoadingMore || !state.hasMore) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final pageIndex = state.loadedPages[box.key] ?? 1;
      final page = await _withReauth(
          () => _repo.fetchReceived(box, page: pageIndex, perPage: _perPage));
      if (!mounted) return;
      final existing = state.messages[box.key] ?? const [];
      final ids = existing.map((m) => m.id).toSet();
      state = state.copyWith(
        messages: {
          ...state.messages,
          box.key: [...existing, ...page.messages.where((m) => !ids.contains(m.id))],
        },
        loadedPages: {...state.loadedPages, box.key: pageIndex + 1},
        isLoadingMore: false,
      );
    } catch (e) {
      if (mounted) state = state.copyWith(isLoadingMore: false);
    }
  }

  /// Contenu HTML d'un message ; le marque comme lu (ici et sur École Directe)
  Future<String> openMessage(Mailbox box, MessageSummary message) async {
    final cacheKey = '${box.key}/${message.id}';
    final content = _contentCache[cacheKey] ??
        await _withReauth<String>(() => _repo.fetchContent(box, message.id));
    _contentCache[cacheKey] = content;
    if (!message.read && mounted) {
      final list = state.messages[box.key] ?? const [];
      state = state.copyWith(
        messages: {
          ...state.messages,
          box.key: [for (final m in list) m.id == message.id ? m.copyWith(read: true) : m],
        },
        unread: {
          ...state.unread,
          box.key: ((state.unread[box.key] ?? 1) - 1).clamp(0, 1 << 30),
        },
      );
    }
    return content;
  }

  /// Télécharge une pièce jointe dans le cache de l'app et renvoie le fichier
  /// (réutilisé s'il a déjà été téléchargé)
  Future<File> downloadAttachment(MessageAttachment file) async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/pieces_jointes/${file.id}');
    final safeName = file.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    final target = File('${dir.path}/${safeName.isEmpty ? 'piece_jointe' : safeName}');
    if (await target.exists() && await target.length() > 0) return target;

    final bytes = await _withReauth(() => _repo.downloadAttachment(file));
    await dir.create(recursive: true);
    return target.writeAsBytes(bytes, flush: true);
  }

  static String attachmentErrorText(Object e) => _errorText(e);
}
