import 'dart:convert';

import 'package:calcul_moyenne/features/messages/data/message_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('résumé de message : expéditeur, rôle, date, non lu', () {
    final m = MessageSummary.fromJson({
      'id': 42,
      'subject': '  Sortie au musée  ',
      'date': '2026-11-30 15:56:26',
      'read': false,
      'canAnswer': true,
      'files': [
        {'id': 7, 'libelle': 'autorisation.pdf'},
      ],
      'from': {
        'civilite': 'Mme',
        'prenom': 'ODILE',
        'particule': '',
        'nom': 'LECONTE',
        'role': 'P',
        'fonctionPersonnel': '',
      },
    });
    expect(m.id, 42);
    expect(m.subject, 'Sortie au musée');
    expect(m.date, DateTime(2026, 11, 30, 15, 56, 26));
    expect(m.read, isFalse);
    expect(m.senderName, 'Mme Odile Leconte');
    expect(m.senderRole, 'Professeur');
    expect(m.attachments.single.name, 'autorisation.pdf');
  });

  test('sans objet ni expéditeur', () {
    final m = MessageSummary.fromJson({'id': 1, 'subject': '', 'from': {}});
    expect(m.subject, '(Sans objet)');
    expect(m.senderName, 'École Directe');
    expect(m.date, isNull);
  });

  test('fonction du personnel prioritaire sur le rôle', () {
    expect(senderRoleOf({'role': 'A', 'fonctionPersonnel': 'CPE'}), 'CPE');
    expect(senderRoleOf({'role': 'A'}), 'Administration');
  });

  test('contenu HTML décodé (base64, accents)', () {
    final encoded = base64.encode(utf8.encode('<p>Réunion à 18 h</p>'));
    expect(decodeMessageContent(encoded), '<p>Réunion à 18 h</p>');
    expect(decodeMessageContent(null), '');
  });

  test('contenu base64 coupé par des espaces et retours à la ligne', () {
    final encoded = base64.encode(utf8.encode('<p>Bonjour à tous, réunion ce soir</p>'));
    final split = '${encoded.substring(0, 10)} ${encoded.substring(10, 20)}\r\n${encoded.substring(20)}';
    expect(decodeMessageContent(split), '<p>Bonjour à tous, réunion ce soir</p>');
  });

  test('année scolaire (bascule en août)', () {
    expect(schoolYearFor(DateTime(2026, 12, 1)), '2026-2027');
    expect(schoolYearFor(DateTime(2027, 3, 1)), '2026-2027');
    expect(schoolYearFor(DateTime(2027, 8, 20)), '2027-2028');
  });

  test('boîtes : chemins d\'API', () {
    const box = Mailbox(kind: 'familles', ownerId: 3720, label: 'Famille');
    expect(box.listPath, '/v3/familles/3720/messages.awp');
    expect(box.detailPath(9), '/v3/familles/3720/messages/9.awp');
  });
}
