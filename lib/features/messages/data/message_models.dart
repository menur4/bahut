import 'dart:convert';

/// Boîte de messagerie École Directe.
///
/// Un compte parent a deux boîtes : celle de la famille
/// (`/familles/{idCompte}`) et celle de chaque élève (`/eleves/{idEleve}`).
/// Un compte élève n'a que la sienne.
class Mailbox {
  /// Segment d'URL : `familles` ou `eleves`
  final String kind;
  final int ownerId;

  /// Libellé affiché (« Famille », prénom de l'élève)
  final String label;

  const Mailbox({required this.kind, required this.ownerId, required this.label});

  String get key => '$kind/$ownerId';

  String get listPath => '/v3/$kind/$ownerId/messages.awp';
  String detailPath(int messageId) => '/v3/$kind/$ownerId/messages/$messageId.awp';

  Map<String, dynamic> toJson() => {'kind': kind, 'ownerId': ownerId, 'label': label};

  factory Mailbox.fromJson(Map<String, dynamic> json) => Mailbox(
        kind: json['kind'] as String,
        ownerId: json['ownerId'] as int,
        label: json['label'] as String,
      );

  @override
  bool operator ==(Object other) => other is Mailbox && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// Pièce jointe d'un message
class MessageAttachment {
  final int id;
  final String name;

  /// Type École Directe du fichier (`leTypeDeFichier`), en général PIECE_JOINTE
  final String type;

  const MessageAttachment({required this.id, required this.name, this.type = 'PIECE_JOINTE'});

  factory MessageAttachment.fromJson(Map<String, dynamic> json) {
    final type = (json['type'] as String?)?.trim() ?? '';
    return MessageAttachment(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: (json['libelle'] ?? json['name'] ?? json['nom'] ?? 'Pièce jointe').toString(),
      type: type.isEmpty ? 'PIECE_JOINTE' : type,
    );
  }
}

/// Message reçu (résumé de la liste)
class MessageSummary {
  final int id;
  final String subject;
  final DateTime? date;
  final bool read;
  final String senderName;
  final String senderRole;
  final List<MessageAttachment> attachments;
  final bool canAnswer;

  const MessageSummary({
    required this.id,
    required this.subject,
    required this.date,
    required this.read,
    required this.senderName,
    required this.senderRole,
    required this.attachments,
    required this.canAnswer,
  });

  MessageSummary copyWith({bool? read}) => MessageSummary(
        id: id,
        subject: subject,
        date: date,
        read: read ?? this.read,
        senderName: senderName,
        senderRole: senderRole,
        attachments: attachments,
        canAnswer: canAnswer,
      );

  factory MessageSummary.fromJson(Map<String, dynamic> json) {
    // Tolérant : expéditeur absent, vide ou de type inattendu
    final rawFrom = json['from'];
    final from = rawFrom is Map ? Map<String, dynamic>.from(rawFrom) : <String, dynamic>{};
    final rawFiles = json['files'];
    final files = rawFiles is List ? rawFiles : const [];
    final subject = (json['subject'] as String?)?.trim() ?? '';
    return MessageSummary(
      id: (json['id'] as num).toInt(),
      subject: subject.isEmpty ? '(Sans objet)' : subject,
      date: DateTime.tryParse((json['date'] as String? ?? '').replaceFirst(' ', 'T')),
      read: json['read'] == true,
      senderName: senderNameOf(from),
      senderRole: senderRoleOf(from),
      attachments: files
          .whereType<Map>()
          .map((f) => MessageAttachment.fromJson(Map<String, dynamic>.from(f)))
          .toList(),
      canAnswer: json['canAnswer'] == true,
    );
  }
}

/// « Mme Leconte O. » à partir de civilite / prenom / particule / nom
String senderNameOf(Map<String, dynamic> from) {
  String clean(Object? v) => (v ?? '').toString().trim();
  final civ = clean(from['civilite']);
  final prenom = clean(from['prenom']);
  final particule = clean(from['particule']);
  final nom = clean(from['nom']);
  String cap(String s) => s
      .toLowerCase()
      .split(RegExp(r'(?=[ -])'))
      .map((p) {
        final lead = (p.startsWith(' ') || p.startsWith('-')) ? p[0] : '';
        final w = lead.isEmpty ? p : p.substring(1);
        return w.isEmpty ? p : '$lead${w[0].toUpperCase()}${w.substring(1)}';
      })
      .join();
  final parts = [
    if (civ.isNotEmpty) civ,
    if (prenom.isNotEmpty) cap(prenom),
    if (particule.isNotEmpty) particule,
    if (nom.isNotEmpty) cap(nom),
  ];
  return parts.isEmpty ? 'École Directe' : parts.join(' ');
}

/// Fonction de l'expéditeur (« Professeur », « Vie scolaire »…)
String senderRoleOf(Map<String, dynamic> from) {
  final fonction = from['fonctionPersonnel'];
  if (fonction is String && fonction.trim().isNotEmpty) return fonction.trim();
  if (fonction is Map && (fonction['libelle'] as String?)?.isNotEmpty == true) {
    return fonction['libelle'] as String;
  }
  switch ((from['role'] ?? '').toString()) {
    case 'P':
      return 'Professeur';
    case 'A':
      return 'Administration';
    case 'E':
      return 'Élève';
    case '1':
    case 'F':
      return 'Famille';
    default:
      return '';
  }
}

/// Contenu d'un message : HTML encodé en base64 par École Directe
String decodeMessageContent(String? encoded) {
  if (encoded == null || encoded.isEmpty) return '';
  // École Directe coupe le base64 par des espaces / retours à la ligne :
  // les retirer avant de décoder (sinon le texte codé s'affichait tel quel)
  final compact = encoded.replaceAll(RegExp(r'\s'), '');
  try {
    return utf8.decode(base64.decode(base64.normalize(compact)), allowMalformed: true);
  } catch (_) {
    // Contenu déjà en clair (ou illisible) : affiché tel quel
    return encoded;
  }
}

/// Année scolaire attendue par l'API (« 2026-2027 », bascule en août)
String schoolYearFor(DateTime now) =>
    now.month >= 8 ? '${now.year}-${now.year + 1}' : '${now.year - 1}-${now.year}';
