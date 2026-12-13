import 'package:dio/dio.dart';

/// Web : l'adaptateur par défaut de Dio (XHR via le proxy) convient.
HttpClientAdapter? createPlatformHttpAdapter() => null;
