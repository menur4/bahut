import 'package:dio/dio.dart';

import 'platform_http_adapter_stub.dart'
    if (dart.library.io) 'platform_http_adapter_io.dart' as impl;

/// Adaptateur HTTP propre à la plateforme, ou `null` pour garder celui de Dio.
///
/// Sur Android, le filtre placé devant l'API École Directe renvoie un 403
/// (page HAProxy générique) à toute requête émise par la pile HTTP de Dart,
/// quels que soient les en-têtes. La pile native (Cronet) est acceptée.
HttpClientAdapter? createPlatformHttpAdapter() => impl.createPlatformHttpAdapter();
