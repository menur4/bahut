import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/constants/api_constants.dart';
import '../../data/models/user_model.dart';

/// Photo d'un élève (octets de l'image), ou null s'il n'en a pas.
///
/// 1. Renvoie immédiatement la photo mise en cache sur le téléphone (affichage
///    instantané à l'ouverture de l'app, même hors ligne) ;
/// 2. puis la retélécharge en arrière-plan si son adresse a changé ou si
///    aucune copie n'existe.
final childPhotoProvider =
    FutureProvider.family<Uint8List?, ChildModel>((ref, child) async {
  final rawUrl = child.photo;
  if (rawUrl == null || rawUrl.isEmpty) return null;
  final url = rawUrl.startsWith('//') ? 'https:$rawUrl' : rawUrl;

  final file = await _cacheFile(child.id, url);
  if (file != null && await file.exists()) {
    final bytes = await file.readAsBytes();
    if (bytes.isNotEmpty) return bytes;
  }

  final downloaded = await _download(url);
  if (downloaded != null && file != null) {
    try {
      await _clearOldCopies(file.parent, child.id);
      await file.writeAsBytes(downloaded, flush: true);
    } catch (e) {
      debugPrint('[PHOTO] Écriture du cache impossible: $e');
    }
  }
  return downloaded;
});

Future<Uint8List?> _download(String url) async {
  try {
    final response = await Dio().get<List<int>>(
      url,
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(seconds: 15),
        headers: {
          'User-Agent': ApiConstants.userAgent,
          'Referer': 'https://www.ecoledirecte.com/',
          'Origin': 'https://www.ecoledirecte.com',
          'Accept': 'image/*',
        },
      ),
    );
    final data = response.data;
    if (response.statusCode == 200 && data != null && data.isNotEmpty) {
      return Uint8List.fromList(data);
    }
    debugPrint('[PHOTO] Réponse inattendue: ${response.statusCode}');
  } catch (e) {
    debugPrint('[PHOTO] Téléchargement impossible: $e');
  }
  return null;
}

/// Fichier de cache : un par élève, nommé d'après une empreinte de l'adresse
/// (une nouvelle photo = un nouveau fichier)
Future<File?> _cacheFile(int childId, String url) async {
  if (kIsWeb) return null;
  try {
    final dir = await getApplicationSupportDirectory();
    final folder = Directory('${dir.path}/child_photos');
    if (!await folder.exists()) await folder.create(recursive: true);
    return File('${folder.path}/child_${childId}_${_fnv1a(url)}.img');
  } catch (_) {
    return null;
  }
}

Future<void> _clearOldCopies(Directory folder, int childId) async {
  await for (final entity in folder.list()) {
    if (entity is File &&
        entity.uri.pathSegments.last.startsWith('child_${childId}_')) {
      await entity.delete();
    }
  }
}

/// Empreinte FNV-1a 32 bits (stable d'un lancement à l'autre, contrairement
/// à String.hashCode)
String _fnv1a(String input) {
  var hash = 0x811c9dc5;
  for (final unit in input.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash.toRadixString(16);
}
