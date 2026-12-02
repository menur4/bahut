import 'dart:typed_data';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import 'message_models.dart';

/// Une page de messages reçus
class MessagesPage {
  final List<MessageSummary> messages;
  final int unreadCount;
  final int totalCount;

  const MessagesPage({
    required this.messages,
    required this.unreadCount,
    required this.totalCount,
  });
}

/// Accès à la messagerie École Directe (lecture seule).
///
/// Sans dépendance à Riverpod : utilisable depuis la tâche d'arrière-plan.
/// La liste ne modifie rien ; ouvrir le détail d'un message le marque comme
/// lu côté École Directe (comme sur le site).
class MessagesRepository {
  final ApiClient api;

  const MessagesRepository(this.api);

  Future<MessagesPage> fetchReceived(
    Mailbox mailbox, {
    int page = 0,
    int perPage = 30,
    DateTime? now,
  }) async {
    final response = await api.post(
      mailbox.listPath,
      data: {'anneeMessages': schoolYearFor(now ?? DateTime.now())},
      queryParameters: {
        'force': 'false',
        'typeRecuperation': 'received',
        'idClasseur': '0',
        'orderBy': 'date',
        'order': 'desc',
        'query': '',
        'onlyRead': '',
        'page': '$page',
        'itemsPerPage': '$perPage',
        'getAll': '0',
        'verbe': 'get',
        'v': ApiConstants.apiVersionNumber,
      },
    );
    _ensureOk(response);

    final data = response['data'] as Map<String, dynamic>? ?? const {};
    final messages = data['messages'] as Map<String, dynamic>? ?? const {};
    final received = (messages['received'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(MessageSummary.fromJson)
        .toList();
    final pagination = data['pagination'] as Map<String, dynamic>? ?? const {};

    return MessagesPage(
      messages: received,
      unreadCount: (pagination['messagesRecusNotReadCount'] as num?)?.toInt() ??
          received.where((m) => !m.read).length,
      totalCount: (pagination['messagesRecusCount'] as num?)?.toInt() ?? received.length,
    );
  }

  /// Contenu HTML d'un message (le marque comme lu sur École Directe)
  Future<String> fetchContent(Mailbox mailbox, int messageId, {DateTime? now}) async {
    final response = await api.post(
      mailbox.detailPath(messageId),
      data: {'anneeMessages': schoolYearFor(now ?? DateTime.now())},
      queryParameters: {
        'verbe': 'get',
        'mode': 'destinataire',
        'v': ApiConstants.apiVersionNumber,
      },
    );
    _ensureOk(response);
    final data = response['data'] as Map<String, dynamic>? ?? const {};
    return decodeMessageContent(data['content'] as String?);
  }

  /// Contenu brut d'une pièce jointe
  Future<Uint8List> downloadAttachment(MessageAttachment file, {DateTime? now}) {
    final year = schoolYearFor(now ?? DateTime.now());
    return api.download(
      '/v3/telechargement.awp',
      data: {'forceDownload': 0, 'archive': false, 'anneeArchive': year},
      queryParameters: {
        'verbe': 'get',
        'fichierId': '${file.id}',
        'leTypeDeFichier': file.type,
        'anneeMessages': year,
        'v': ApiConstants.apiVersionNumber,
      },
    );
  }

  void _ensureOk(Map<String, dynamic> response) {
    final code = response['code'];
    if (code != 200) {
      throw MessagesException(
        (response['message'] as String?)?.isNotEmpty == true
            ? response['message'] as String
            : 'Messagerie indisponible (code $code)',
      );
    }
  }
}

class MessagesException implements Exception {
  final String message;
  const MessagesException(this.message);

  @override
  String toString() => message;
}
