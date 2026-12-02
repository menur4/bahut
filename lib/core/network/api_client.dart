import 'dart:convert';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/api_constants.dart';
import '../constants/app_constants.dart';
import '../errors/exceptions.dart';
import 'platform_http_adapter.dart';

/// Provider pour le client API
final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient();
});

/// Client HTTP configuré pour l'API École Directe
/// Gère le flow GTK + MFA/QCM
class ApiClient {
  late final Dio _dio;
  final CookieJar _cookieJar = CookieJar();
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  String? _gtkValue;
  String? _xToken;
  /// Jeton de double authentification (en-tête `2FA-Token`), s'il est fourni
  String? _twoFaToken;

  ApiClient() {
    _dio = Dio(
      BaseOptions(
        // Sur web, passer par le proxy CORS Cloudflare Worker
        baseUrl: kIsWeb ? ApiConstants.webProxyUrl : ApiConstants.baseUrl,
        connectTimeout: const Duration(milliseconds: ApiConstants.connectTimeout),
        receiveTimeout: const Duration(milliseconds: ApiConstants.receiveTimeout),
        headers: {
          'User-Agent': ApiConstants.userAgent,
          'Accept': 'application/json, text/plain, */*',
          'Accept-Language': 'fr-FR,fr;q=0.9,en;q=0.8',
          // Sur web, Origin/Referer sont gérés par le Worker
          if (!kIsWeb) 'Origin': 'https://www.ecoledirecte.com',
          if (!kIsWeb) 'Referer': 'https://www.ecoledirecte.com/',
        },
      ),
    );

    // Pile HTTP native sur Android (voir platform_http_adapter.dart)
    final adapter = createPlatformHttpAdapter();
    if (adapter != null) {
      _dio.httpClientAdapter = adapter;
    }

    // CookieManager : le navigateur bloque le header Cookie cross-origin,
    // donc inutile sur web (le Worker gère la conversion X-Gtk → Cookie)
    if (!kIsWeb) {
      _dio.interceptors.add(CookieManager(_cookieJar));
    }

    // Interceptor pour ajouter les headers
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Ajouter X-Token si disponible
          if (_xToken != null && _xToken!.isNotEmpty) {
            options.headers['X-Token'] = _xToken;
          }
          if (_twoFaToken != null && _twoFaToken!.isNotEmpty) {
            options.headers['2FA-Token'] = _twoFaToken;
          }

          // Ajouter X-Gtk si disponible (pour le login)
          if (_gtkValue != null && options.path.contains('login')) {
            options.headers['X-Gtk'] = _gtkValue;
          }

          // Retirer les en-têtes nuls (ex. `X-Gtk: null`, `cookie: null`) :
          // l'adaptateur natif les enverrait sous forme de texte "null"
          options.headers.removeWhere((_, v) => v == null);

          handler.next(options);
        },
        onResponse: (response, handler) {
          // Récupérer le X-Token des headers de réponse
          final token = response.headers.value('x-token');
          if (token != null && token.isNotEmpty) {
            _xToken = token;
            _saveToken(token);
          }
          final twoFa = response.headers.value('2fa-token');
          if (twoFa != null && twoFa.isNotEmpty) {
            _twoFaToken = twoFa;
          }
          // Diagnostic : noms des en-têtes reçus (sans les valeurs)
          final path = response.requestOptions.path;
          if (path.contains('login') || path.contains('doubleauth')) {
            debugPrint('[API] En-têtes reçus: ${response.headers.map.keys.join(', ')}');
          }
          handler.next(response);
        },
      ),
    );
  }

  /// Sauvegarde le token
  Future<void> _saveToken(String token) async {
    await _secureStorage.write(
      key: AppConstants.secureStorageToken,
      value: token,
    );
  }

  /// Obtient le cookie GTK nécessaire pour l'authentification.
  /// Un 403/429 est parfois transitoire côté École Directe : une seule
  /// nouvelle tentative après une courte pause, puis erreur explicite.
  Future<void> fetchGtk() async {
    try {
      await _fetchGtkOnce();
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      _logGtkError(e);
      if (status == 403 || status == 429) {
        debugPrint('[API] GTK refusé ($status), nouvelle tentative...');
        await Future<void>.delayed(const Duration(milliseconds: 1500));
        try {
          await _fetchGtkOnce();
          return;
        } on DioException catch (retryError) {
          _logGtkError(retryError);
          throw _gtkException(retryError);
        }
      }
      throw _gtkException(e);
    }
  }

  /// Diagnostic : statut, en-têtes et début du corps de la réponse refusée
  void _logGtkError(DioException e) {
    final r = e.response;
    debugPrint('[API] GTK erreur: type=${e.type} status=${r?.statusCode}');
    if (r == null) {
      debugPrint('[API] GTK erreur sans réponse: ${e.error}');
      return;
    }
    debugPrint('[API] GTK en-têtes: ${r.headers.map}');
    final body = r.data?.toString() ?? '';
    debugPrint('[API] GTK corps: '
        '${body.length > 800 ? body.substring(0, 800) : body}');
  }

  /// Convertit une erreur Dio du flux GTK en exception applicative lisible
  Exception _gtkException(DioException e) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return const NetworkException();
    }
    final status = e.response?.statusCode;
    if (status == 403 || status == 429) {
      final detail = _responseSnippet(e.response?.data);
      debugPrint('[API] Réponse $status du GTK: $detail');
      return ServerException(
        message: 'École Directe a refusé la connexion (code $status). '
            'Réessayez dans quelques minutes, ou changez de réseau '
            '(Wi-Fi / données mobiles).'
            '${detail.isEmpty ? '' : '\nRéponse du serveur : $detail'}',
        statusCode: status,
      );
    }
    return ServerException(
      message: 'École Directe est momentanément indisponible'
          '${status != null ? ' (code $status)' : ''}.',
      statusCode: status,
    );
  }

  /// Extrait court et lisible du corps d'une réponse d'erreur (diagnostic).
  /// La réponse au GTK ne contient aucun identifiant : sans risque à afficher.
  String _responseSnippet(Object? data) {
    if (data == null) return '';
    final raw = data is String ? data : data.toString();
    final text = raw
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return text.length > 160 ? '${text.substring(0, 160)}…' : text;
  }

  Future<void> _fetchGtkOnce() async {
    debugPrint('[API] Fetching GTK cookie...');

    _gtkValue = null;

    if (kIsWeb) {
      // Sur web : le proxy extrait GTK du Set-Cookie et l'expose en X-Gtk-Value
      final response = await _dio.get(
        ApiConstants.loginEndpoint,
        queryParameters: {
          'gtk': '1',
          'v': ApiConstants.apiVersionNumber,
        },
        options: Options(headers: {'X-Gtk': null}),
      );

      _gtkValue = response.headers.value('x-gtk-value');
      if (_gtkValue != null && _gtkValue!.isNotEmpty) {
        debugPrint('[API] GTK (web proxy): ${_gtkValue!.substring(0, 10)}...');
        return;
      }
      throw const ServerException(message: 'Impossible d\'obtenir le cookie GTK via le proxy');
    }

    // Flux natif : lecture depuis le CookieJar
    final baseUri = Uri.parse(ApiConstants.baseUrl);
    await _cookieJar.delete(baseUri, true);

    final response = await _dio.get(
      ApiConstants.loginEndpoint,
      queryParameters: {
        'gtk': '1',
        'v': ApiConstants.apiVersionNumber,
      },
      options: Options(headers: {'X-Gtk': null}),
    );

    final loginUri = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.loginEndpoint}');
    for (final uri in [loginUri, baseUri]) {
      final cookies = await _cookieJar.loadForRequest(uri);
      for (final cookie in cookies) {
        if (cookie.name == 'GTK') {
          _gtkValue = cookie.value;
          debugPrint('[API] GTK obtained from ${uri.path}: ${_gtkValue?.substring(0, 30)}...');
          return;
        }
      }
    }

    final setCookie = response.headers['set-cookie'];
    if (setCookie != null) {
      for (final cookie in setCookie) {
        if (cookie.startsWith('GTK=')) {
          _gtkValue = cookie.split(';').first.substring(4);
          debugPrint('[API] GTK from header: ${_gtkValue?.substring(0, 30)}...');
          return;
        }
      }
    }

    throw const ServerException(message: 'Impossible d\'obtenir le cookie GTK');
  }

  /// Effectue le login et retourne la réponse
  /// Peut retourner code 200 (succès) ou 250 (MFA requis)
  Future<Map<String, dynamic>> login({
    required String username,
    required String password,
    String? cn,
    String? cv,
  }) async {
    // Ne pas envoyer d'anciens jetons pendant le login (l'app web les retire)
    _xToken = null;
    _twoFaToken = null;

    // Toujours obtenir un nouveau GTK avant le login
    await fetchGtk();

    // Construire le payload
    final Map<String, dynamic> data = {
      'identifiant': username,
      'motdepasse': password,
      'isReLogin': false,
      'uuid': '',
    };

    // Ajouter cn/cv si disponibles (appareil de confiance → pas de QCM).
    // L'app web École Directe les envoie à la racine ET dans le tableau `fa` :
    // sans `fa`, l'appareil n'est pas reconnu et le QCM est redemandé.
    if (cn != null && cv != null) {
      data['cn'] = cn;
      data['cv'] = cv;
      data['fa'] = [
        {'cn': cn, 'cv': cv},
      ];
    }

    debugPrint('[API] Login attempt for: $username');

    final response = await post(
      ApiConstants.loginEndpoint,
      data: data,
      queryParameters: {'v': ApiConstants.apiVersionNumber},
    );

    // École Directe renvoie le jeton de session dans le corps de la réponse
    // (y compris pour le code 250 = QCM requis). Il doit être utilisé comme
    // X-Token pour les appels doubleauth.awp, sinon : 520 « Token invalide ».
    final bodyToken = response['token'];
    if (bodyToken is String && bodyToken.isNotEmpty) {
      _xToken = bodyToken;
      await _saveToken(bodyToken);
    }

    return response;
  }

  /// Obtient le QCM de vérification
  Future<Map<String, dynamic>> getQcm() async {
    debugPrint('[API] Getting QCM...');

    final response = await post(
      '/v3/connexion/doubleauth.awp',
      data: {},
      queryParameters: {
        'verbe': 'get',
        'v': ApiConstants.apiVersionNumber,
      },
    );

    return response;
  }

  /// Répond au QCM et retourne cn/cv si succès
  Future<Map<String, dynamic>> answerQcm(String answer) async {
    debugPrint('[API] Answering QCM...');

    final response = await post(
      '/v3/connexion/doubleauth.awp',
      data: {'choix': answer},
      queryParameters: {
        'verbe': 'post',
        'v': ApiConstants.apiVersionNumber,
      },
    );

    return response;
  }

  /// Effectue une requête POST avec le format École Directe
  Future<Map<String, dynamic>> post(
    String endpoint, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      debugPrint('[API] POST $endpoint');
      final jsonData = jsonEncode(data ?? {});

      final response = await _dio.post(
        endpoint,
        data: 'data=$jsonData',
        queryParameters: queryParameters,
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
        ),
      );

      debugPrint('[API] Response status: ${response.statusCode}');
      debugPrint('[API] X-Code: ${response.headers.value('x-code')}');
      debugPrint('[API] Response data type: ${response.data?.runtimeType}');
      debugPrint('[API] Response data: ${response.data}');

      // Handle both Map and String responses
      Map<String, dynamic> responseData;
      if (response.data is Map<String, dynamic>) {
        responseData = response.data as Map<String, dynamic>;
      } else if (response.data is String && (response.data as String).isNotEmpty) {
        try {
          responseData = jsonDecode(response.data as String) as Map<String, dynamic>;
        } catch (e) {
          debugPrint('[API] Failed to parse String response: $e');
          throw const ServerException(message: 'Réponse invalide du serveur');
        }
      } else {
        // Si le body est vide mais x-code est 200, c'est ok
        final xCode = response.headers.value('x-code');
        if (xCode == '200' && (response.data == null || response.data.toString().isEmpty)) {
          return {'code': 200, 'token': '', 'message': ''};
        }
        throw const ServerException(message: 'Réponse invalide du serveur');
      }

      // Vérifier le code de réponse pour les erreurs d'authentification
      final code = responseData['code'] as int?;
      if (code != null) {
        // Codes d'erreur École Directe pour session/token expirés
        if (code == 520 || code == 525) {
          debugPrint('[API] Token expiré (code: $code)');
          throw AuthException(
            message: responseData['message'] as String? ?? 'Session expirée',
            isTokenExpired: true,
          );
        }
      }

      return responseData;
    } on DioException catch (e) {
      debugPrint('[API] DioException: ${e.type} - ${e.message}');
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionError) {
        throw const NetworkException();
      }
      throw ServerException(
        message: e.message ?? 'Erreur serveur',
        statusCode: e.response?.statusCode,
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      debugPrint('[API] Exception: $e');
      rethrow;
    }
  }

  /// Télécharge un fichier (POST format École Directe, réponse binaire).
  ///
  /// École Directe renvoie du JSON quand il refuse (session expirée, fichier
  /// introuvable) : dans ce cas on lève l'exception correspondante.
  Future<Uint8List> download(
    String endpoint, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      debugPrint('[API] DOWNLOAD $endpoint');
      final response = await _dio.post<List<int>>(
        endpoint,
        data: 'data=${jsonEncode(data ?? {})}',
        queryParameters: queryParameters,
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(minutes: 2),
        ),
      );
      final bytes = Uint8List.fromList(response.data ?? const []);
      final contentType = response.headers.value('content-type') ?? '';
      final looksJson = contentType.contains('json') ||
          (bytes.isNotEmpty && bytes.length < 4096 && bytes.first == 0x7B /* { */);
      if (looksJson) {
        Map<String, dynamic>? json;
        try {
          json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
        } catch (_) {}
        if (json != null) {
          final code = json['code'] as int?;
          final message = (json['message'] as String?) ?? '';
          if (code == 520 || code == 525) {
            throw AuthException(
              message: message.isEmpty ? 'Session expirée' : message,
              isTokenExpired: true,
            );
          }
          throw ServerException(
            message: message.isEmpty ? 'Fichier indisponible (code $code)' : message,
            statusCode: code,
          );
        }
      }
      if (bytes.isEmpty) {
        throw const ServerException(message: 'Fichier vide');
      }
      return bytes;
    } on DioException catch (e) {
      debugPrint('[API] DioException: ${e.type} - ${e.message}');
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionError) {
        throw const NetworkException();
      }
      throw ServerException(
        message: e.message ?? 'Erreur serveur',
        statusCode: e.response?.statusCode,
      );
    }
  }

  /// Effectue une requête GET authentifiée
  Future<Map<String, dynamic>> get(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final params = {
        'v': ApiConstants.apiVersionNumber,
        ...?queryParameters,
      };

      final response = await _dio.get(
        endpoint,
        queryParameters: params,
      );

      if (response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }

      throw const ServerException(message: 'Réponse invalide du serveur');
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.connectionError) {
        throw const NetworkException();
      }
      throw ServerException(
        message: e.message ?? 'Erreur serveur',
        statusCode: e.response?.statusCode,
      );
    }
  }

  /// Définit le token X-Token manuellement
  void setToken(String token) {
    _xToken = token;
  }

  /// Charge le token sauvegardé depuis le stockage sécurisé
  Future<void> loadSavedToken() async {
    final token = await _secureStorage.read(key: AppConstants.secureStorageToken);
    if (token != null && token.isNotEmpty) {
      _xToken = token;
      debugPrint('[API] Token restauré depuis le stockage');
    }
  }

  /// Réinitialise la session
  Future<void> clearSession() async {
    _gtkValue = null;
    _xToken = null;
    _twoFaToken = null;
    _cookieJar.deleteAll();
    await _secureStorage.delete(key: AppConstants.secureStorageToken);
  }
}
