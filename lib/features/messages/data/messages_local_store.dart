import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'message_models.dart';

/// Données locales de la messagerie (sans Riverpod : utilisé aussi par la
/// tâche d'arrière-plan)
class MessagesLocalStore {
  MessagesLocalStore._();

  static const _mailboxesKey = 'messages_mailboxes';
  static String _seenKey(Mailbox m) => 'messages_seen_${m.kind}_${m.ownerId}';

  /// Préférence : notifier les nouveaux messages (activée par défaut)
  static const notifyEnabledKey = 'messages_notify_enabled';

  static const _maxSeen = 500;

  /// Boîtes du compte courant (écrites par l'app, lues en arrière-plan)
  static Future<void> writeMailboxes(SharedPreferences prefs, List<Mailbox> boxes) =>
      prefs.setString(_mailboxesKey, jsonEncode(boxes.map((b) => b.toJson()).toList()));

  static List<Mailbox> readMailboxes(SharedPreferences prefs) {
    final json = prefs.getString(_mailboxesKey);
    if (json == null) return const [];
    try {
      return (jsonDecode(json) as List)
          .map((e) => Mailbox.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Messages déjà vus (affichés dans l'app ou notifiés), ou `null` si la
  /// boîte n'a jamais été synchronisée (rien ne doit alors être notifié)
  static Set<int>? readSeen(SharedPreferences prefs, Mailbox box) {
    final json = prefs.getString(_seenKey(box));
    if (json == null) return null;
    try {
      return Set<int>.from((jsonDecode(json) as List).map((e) => e as int));
    } catch (_) {
      return null;
    }
  }

  /// Ajoute [ids] aux messages vus (les plus récents sont conservés)
  static Future<void> addSeen(SharedPreferences prefs, Mailbox box, Iterable<int> ids) async {
    final seen = {...?readSeen(prefs, box), ...ids}.toList()..sort();
    final kept = seen.length > _maxSeen ? seen.sublist(seen.length - _maxSeen) : seen;
    await prefs.setString(_seenKey(box), jsonEncode(kept));
  }
}
