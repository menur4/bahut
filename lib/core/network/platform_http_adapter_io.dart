import 'dart:io' show Platform;

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:native_dio_adapter/native_dio_adapter.dart';

/// Android : Cronet (pile réseau de Chrome). Si aucun fournisseur Cronet
/// n'est disponible (appareil sans services Google), retour à la pile Dart.
/// Autres plateformes : adaptateur par défaut de Dio.
HttpClientAdapter? createPlatformHttpAdapter() {
  if (!Platform.isAndroid) return null;
  return NativeAdapter(
    createFallbackAdapter: (error, stackTrace) {
      debugPrint('[API] Cronet indisponible ($error), pile Dart utilisée');
      return IOHttpClientAdapter();
    },
  );
}
