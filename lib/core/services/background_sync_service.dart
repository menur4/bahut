import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../constants/api_constants.dart';
import '../constants/app_constants.dart';
import '../demo/demo_data.dart';
import '../errors/exceptions.dart';
import '../network/api_client.dart';
import '../utils/logging.dart';
import 'grade_arrival_store.dart';
import 'seen_grades_store.dart';
import 'trusted_device_store.dart';
import '../../features/messages/data/messages_local_store.dart';
import '../../features/messages/data/messages_repository.dart';

/// Fréquence de synchronisation en arrière-plan
enum SyncFrequency {
  minutes15(Duration(minutes: 15), 'Toutes les 15 min'),
  minutes30(Duration(minutes: 30), 'Toutes les 30 min'),
  hourly(Duration(hours: 1), 'Toutes les heures'),
  every3Hours(Duration(hours: 3), 'Toutes les 3 heures'),
  every6Hours(Duration(hours: 6), 'Toutes les 6 heures'),
  every12Hours(Duration(hours: 12), 'Toutes les 12 heures'),
  daily(Duration(hours: 24), 'Une fois par jour');

  final Duration duration;
  final String label;

  const SyncFrequency(this.duration, this.label);

  static SyncFrequency fromString(String? value) {
    return SyncFrequency.values.firstWhere(
      (f) => f.name == value,
      orElse: () => SyncFrequency.hourly,
    );
  }
}

/// Nom de la tâche de synchronisation
const String backgroundSyncTaskName = 'backgroundSyncTask';
const String backgroundSyncTaskTag = 'backgroundSync';

/// Callback pour le workmanager (doit être une fonction top-level)
/// Cette fonction s'exécute en isolation, sans accès aux providers Riverpod.
/// Elle effectue directement l'appel API et envoie les notifications.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    // Isolate séparé : couper aussi les logs ici en release
    configureLogging();
    debugPrint('[BACKGROUND_SYNC] Task started: $task');

    final prefs = await SharedPreferences.getInstance();
    // L'isolate d'arrière-plan peut avoir un cache périmé : relire le disque
    await prefs.reload();

    try {
      final isEnabled =
          prefs.getBool(AppConstants.prefBackgroundSyncEnabled) ?? false;

      if (!isEnabled) {
        debugPrint('[BACKGROUND_SYNC] Sync disabled, skipping');
        return true;
      }

      final gradesSyncEnabled =
          prefs.getBool(AppConstants.prefGradesSyncEnabled) ?? true;

      final statuses = <String>[];
      if (gradesSyncEnabled) {
        statuses.add(await _checkNewGradesInBackground(prefs));
      }
      // Après les notes : le jeton a pu être renouvelé par la reconnexion
      final messagesStatus = await _checkNewMessagesInBackground(prefs);
      if (messagesStatus != null) statuses.add(messagesStatus);
      if (statuses.isNotEmpty) {
        await _recordBackgroundStatus(prefs, statuses.join(' · '));
      }

      return true;
    } on NetworkException catch (e) {
      debugPrint('[BACKGROUND_SYNC] Network error: $e');
      await _recordBackgroundStatus(prefs, 'Erreur réseau');
      // false → WorkManager réessaiera avec backoff
      return false;
    } catch (e) {
      debugPrint('[BACKGROUND_SYNC] Error: $e');
      await _recordBackgroundStatus(prefs, 'Erreur : $e');
      return false;
    }
  });
}

/// Enregistre le résultat de la dernière exécution (diagnostic dans les réglages)
Future<void> _recordBackgroundStatus(
  SharedPreferences prefs,
  String status,
) async {
  debugPrint('[BACKGROUND_SYNC] Status: $status');
  await prefs.setString(
    AppConstants.prefBackgroundSyncLastRun,
    DateTime.now().toIso8601String(),
  );
  await prefs.setString(AppConstants.prefBackgroundSyncLastStatus, status);
}

/// Récupère les notes ; lève [AuthException] (isTokenExpired) si la session a expiré
Future<Map<String, dynamic>> _fetchGradesInBackground(
  ApiClient api,
  int childId,
) {
  return api.post(
    ApiConstants.gradesEndpoint(childId),
    queryParameters: {
      'verbe': 'get',
      'v': ApiConstants.apiVersionNumber,
    },
  );
}

/// Refait un login complet (GTK + identifiants + cn/cv) depuis l'arrière-plan.
/// Retourne null en cas de succès, sinon un message décrivant l'échec.
///
/// Une seule tentative : en cas d'échec, les reconnexions en arrière-plan sont
/// suspendues jusqu'à la prochaine connexion réussie dans l'app. École Directe
/// bloque le compte après plusieurs tentatives infructueuses.
Future<String?> _reloginInBackground(
  ApiClient api,
  FlutterSecureStorage secureStorage,
  SharedPreferences prefs,
  String username,
  String password,
) async {
  const blockedMessage =
      'Reconnexion automatique suspendue — reconnectez-vous dans l\'app';
  if (prefs.getBool(AppConstants.prefBackgroundReloginBlocked) ?? false) {
    return blockedMessage;
  }

  final device = await TrustedDeviceStore.read(secureStorage, username);
  final cn = device?.cn;
  final cv = device?.cv;

  debugPrint('[BACKGROUND_SYNC] Re-login (cn/cv: ${cn != null && cv != null})');

  // Ne pas envoyer l'ancien token expiré pendant le login
  api.setToken('');

  final response = await api.login(
    username: username,
    password: password,
    cn: cn,
    cv: cv,
  );

  final code = response['code'] as int?;
  if (code != 200) {
    // 250 = QCM requis (appareil non reconnu), autre = refus.
    // Dans tous les cas : ne plus réessayer automatiquement.
    await prefs.setBool(AppConstants.prefBackgroundReloginBlocked, true);
    return code == 250
        ? 'Double authentification requise — ouvrez l\'app'
        : 'Reconnexion refusée (code $code) — reconnectez-vous dans l\'app';
  }

  final token = response['token'] as String? ?? '';
  if (token.isNotEmpty) {
    api.setToken(token);
    await secureStorage.write(
      key: AppConstants.secureStorageToken,
      value: token,
    );
  }

  debugPrint('[BACKGROUND_SYNC] Re-login OK');
  return null;
}

/// Repli si aucun élève n'est enregistré comme sélectionné : l'identifiant
/// de l'enfant unique du cache (comptes à un seul enfant, versions ≤ 1.5.2)
int? _singleCachedChildId(SharedPreferences prefs) {
  final json = prefs.getString(AppConstants.prefChildrenCache);
  if (json == null) return null;
  try {
    final list = jsonDecode(json) as List;
    if (list.length != 1) return null;
    final id = (list.first as Map<String, dynamic>)['id'];
    return id is int ? id : int.tryParse('$id');
  } catch (_) {
    return null;
  }
}

/// Vérifie les nouvelles notes directement depuis la tâche en arrière-plan.
/// Retourne un message de statut lisible (diagnostic).
Future<String> _checkNewGradesInBackground(SharedPreferences prefs) async {
  const secureStorage = FlutterSecureStorage();

  final childIdStr =
      await secureStorage.read(key: AppConstants.secureStorageSelectedChild);
  final childId =
      int.tryParse(childIdStr ?? '') ?? _singleCachedChildId(prefs);
  if (childId == null) {
    return 'Aucun élève sélectionné';
  }

  final credentialsJson =
      await secureStorage.read(key: AppConstants.secureStorageCredentials);
  if (credentialsJson == null) {
    return 'Aucun identifiant enregistré';
  }
  final credentials = jsonDecode(credentialsJson) as Map<String, dynamic>;
  final username = credentials['username'] as String? ?? '';
  final password = credentials['password'] as String? ?? '';

  if (DemoCredentials.isDemo(username, password)) {
    return 'Mode démo : pas de synchronisation';
  }

  // Client API autonome (pas de Riverpod dans cet isolate)
  final api = ApiClient();
  await api.loadSavedToken();

  debugPrint('[BACKGROUND_SYNC] Fetching grades for child $childId');

  Map<String, dynamic> responseData;
  try {
    responseData = await _fetchGradesInBackground(api, childId);
  } on AuthException catch (e) {
    if (!e.isTokenExpired) rethrow;
    debugPrint('[BACKGROUND_SYNC] Token expired, re-login...');
    final failure = await _reloginInBackground(
        api, secureStorage, prefs, username, password);
    if (failure != null) return failure;
    responseData = await _fetchGradesInBackground(api, childId);
  }

  final code = responseData['code'] as int?;
  if (code != 200) {
    return 'Réponse API inattendue (code $code)';
  }

  // Parser les notes
  final data = responseData['data'] as Map<String, dynamic>?;
  if (data == null) return 'Réponse API sans données';

  final notesList = data['notes'] as List? ?? [];
  final currentIds = <int>{};
  for (final note in notesList) {
    final id = (note as Map<String, dynamic>)['id'] as int?;
    if (id != null) currentIds.add(id);
  }

  // Comparer avec les notes déjà vues POUR CET ÉLÈVE
  final seenIds = await SeenGradesStore.read(prefs, childId, currentIds);

  // Première synchronisation de cet élève : ne pas notifier toutes les notes
  if (seenIds == null) {
    await SeenGradesStore.write(prefs, childId, currentIds);
    return 'OK — ${currentIds.length} notes indexées';
  }

  final newIds = currentIds.difference(seenIds);
  debugPrint(
      '[BACKGROUND_SYNC] Seen: ${seenIds.length}, New: ${newIds.length}');

  if (newIds.isEmpty) {
    await SeenGradesStore.write(prefs, childId, currentIds);
    return 'OK — aucune nouvelle note';
  }

  // Mémoriser l'instant d'arrivée (écran « Nouvelles notes »)
  await GradeArrivalStore.recordArrivals(prefs, newIds);

  // Collecter les détails des nouvelles notes
  final gradesBySubject = <String, List<String>>{};
  for (final note in notesList) {
    final noteMap = note as Map<String, dynamic>;
    final id = noteMap['id'] as int?;
    if (id != null && newIds.contains(id)) {
      final subject = noteMap['libelleMatiere'] as String? ?? '';
      final valeur = noteMap['valeur'] as String? ?? '';
      final noteSur = noteMap['noteSur'] as String? ?? '20';
      gradesBySubject.putIfAbsent(subject, () => []).add('$valeur/$noteSur');
    }
  }

  // Vérifier si les notifications sont activées
  final notifyEnabled =
      prefs.getBool(AppConstants.prefGradesNotifyEnabled) ?? true;
  final notificationsEnabled =
      prefs.getBool(AppConstants.prefNotificationsEnabled) ?? false;

  if (!notifyEnabled || !notificationsEnabled) {
    // Intentionnellement ignoré → on marque quand même comme vues
    await SeenGradesStore.write(prefs, childId, currentIds);
    return 'OK — ${newIds.length} nouvelle(s) note(s), notifications désactivées';
  }

  await _showBackgroundNotification(newIds.length, gradesBySubject);

  // Marquer comme vues UNIQUEMENT après succès de la notification
  await SeenGradesStore.write(prefs, childId, currentIds);

  return 'OK — ${newIds.length} nouvelle(s) note(s) notifiée(s)';
}

/// Vérifie les nouveaux messages (boîtes enregistrées par l'app).
/// Ne marque rien comme lu : seule la liste est consultée.
/// Retourne un statut, ou null si la fonction est désactivée.
Future<String?> _checkNewMessagesInBackground(SharedPreferences prefs) async {
  final enabled = prefs.getBool(MessagesLocalStore.notifyEnabledKey) ?? true;
  final notificationsOn =
      prefs.getBool(AppConstants.prefNotificationsEnabled) ?? false;
  if (!enabled || !notificationsOn) return null;

  final boxes = MessagesLocalStore.readMailboxes(prefs);
  if (boxes.isEmpty) return null;

  final api = ApiClient();
  await api.loadSavedToken();
  final repo = MessagesRepository(api);
  final fresh = <({String sender, String subject})>[];

  try {
    for (final box in boxes) {
      final page = await repo.fetchReceived(box, perPage: 20);
      final seen = MessagesLocalStore.readSeen(prefs, box);
      if (seen != null) {
        for (final m in page.messages) {
          if (!m.read && !seen.contains(m.id)) {
            fresh.add((sender: m.senderName, subject: m.subject));
          }
        }
      }
      // Première synchro de la boîte : on indexe sans notifier
      await MessagesLocalStore.addSeen(prefs, box, page.messages.map((m) => m.id));
    }
  } on AuthException {
    // Session expirée : la reconnexion est gérée (une seule fois) par la
    // vérification des notes, pas ici
    return 'Messages : session expirée';
  } catch (e) {
    return 'Messages : erreur';
  }

  if (fresh.isEmpty) return 'Messages : rien de nouveau';
  await _showMessagesNotification(fresh);
  return 'Messages : ${fresh.length} nouveau${fresh.length > 1 ? 'x' : ''}';
}

/// Notification « Nouveau message de … » (payload `messages`)
Future<void> _showMessagesNotification(
  List<({String sender, String subject})> messages,
) async {
  final notifications = FlutterLocalNotificationsPlugin();
  await notifications.initialize(const InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    iOS: DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    ),
  ));
  if (Platform.isAndroid) {
    await notifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(const AndroidNotificationChannel(
          'messages',
          'Messages',
          description: 'Nouveaux messages de l\'établissement',
          importance: Importance.high,
        ));
  }

  final lines = messages.map((m) => '${m.sender} : ${m.subject}').toList();
  final single = messages.length == 1;
  await notifications.show(
    // Identifiant fixe : une seule notification « messages », mise à jour
    424242,
    single ? 'Nouveau message de ${messages.first.sender}' : '${messages.length} nouveaux messages',
    single ? messages.first.subject : lines.take(3).join('\n'),
    NotificationDetails(
      android: AndroidNotificationDetails(
        'messages',
        'Messages',
        channelDescription: 'Nouveaux messages de l\'établissement',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
        styleInformation: single
            ? BigTextStyleInformation(messages.first.subject)
            : InboxStyleInformation(lines, summaryText: '${messages.length} nouveaux messages'),
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    ),
    payload: 'messages',
  );
}

/// Affiche une notification depuis la tâche en arrière-plan
Future<void> _showBackgroundNotification(
  int count,
  Map<String, List<String>> gradesBySubject,
) async {
  final notifications = FlutterLocalNotificationsPlugin();

  const androidSettings =
      AndroidInitializationSettings('@mipmap/ic_launcher');
  const iosSettings = DarwinInitializationSettings(
    requestAlertPermission: false,
    requestBadgePermission: false,
    requestSoundPermission: false,
  );
  const initSettings = InitializationSettings(
    android: androidSettings,
    iOS: iosSettings,
  );
  await notifications.initialize(initSettings);

  // Créer le canal Android (requis pour Android 8.0+ / API 26+)
  // createNotificationChannel est idempotent : si le canal existe déjà, Android l'ignore
  if (Platform.isAndroid) {
    final android = notifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        'new_grades',
        'Nouvelles notes',
        description: 'Notifications pour les nouvelles notes',
        importance: Importance.high,
      ),
    );
  }

  // Construire le détail des notes
  final details = <String>[];
  for (final entry in gradesBySubject.entries) {
    for (final grade in entry.value) {
      details.add('${entry.key}: $grade');
    }
  }

  final androidDetails = AndroidNotificationDetails(
    'new_grades',
    'Nouvelles notes',
    channelDescription: 'Notifications pour les nouvelles notes',
    importance: Importance.high,
    priority: Priority.high,
    icon: '@mipmap/ic_launcher',
    styleInformation: details.length > 1
        ? InboxStyleInformation(
            details,
            summaryText: '$count nouvelles notes',
          )
        : null,
  );

  const iosDetails = DarwinNotificationDetails(
    presentAlert: true,
    presentBadge: true,
    presentSound: true,
  );

  final notifDetails = NotificationDetails(
    android: androidDetails,
    iOS: iosDetails,
  );

  final title = count == 1 ? 'Nouvelle note' : '$count nouvelles notes';
  String body;
  if (count == 1 && gradesBySubject.isNotEmpty) {
    final subject = gradesBySubject.keys.first;
    final grade = gradesBySubject.values.first.first;
    body = '$subject: $grade';
  } else {
    body = details.take(3).join(', ');
    if (details.length > 3) {
      body += '...';
    }
  }

  await notifications.show(
    DateTime.now().millisecondsSinceEpoch ~/ 1000,
    title,
    body,
    notifDetails,
    payload: 'grades',
  );
}

/// Service pour gérer la synchronisation en arrière-plan
class BackgroundSyncService {
  static final BackgroundSyncService _instance =
      BackgroundSyncService._internal();
  factory BackgroundSyncService() => _instance;
  BackgroundSyncService._internal();

  bool _isInitialized = false;

  /// Initialise le workmanager
  Future<void> initialize() async {
    if (_isInitialized) return;

    await Workmanager().initialize(
      callbackDispatcher,
      isInDebugMode: kDebugMode,
    );
    _isInitialized = true;
    debugPrint('[BACKGROUND_SYNC] Workmanager initialized');
  }

  /// Planifie la synchronisation périodique
  Future<void> schedulePeriodicSync(SyncFrequency frequency) async {
    await initialize();

    // Planifier (ou mettre à jour) la tâche périodique.
    // `update` conserve le minuteur en cours au lieu de le réinitialiser,
    // ce qui permet d'appeler cette méthode à chaque lancement sans effet de bord.
    await Workmanager().registerPeriodicTask(
      backgroundSyncTaskName,
      backgroundSyncTaskName,
      frequency: frequency.duration,
      tag: backgroundSyncTaskTag,
      constraints: Constraints(
        networkType: NetworkType.connected,
      ),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      backoffPolicy: BackoffPolicy.exponential,
      backoffPolicyDelay: const Duration(minutes: 5),
    );

    debugPrint(
        '[BACKGROUND_SYNC] Scheduled periodic sync: ${frequency.label}');
  }

  /// Annule la synchronisation en arrière-plan
  Future<void> cancelSync() async {
    await initialize();
    await Workmanager().cancelByTag(backgroundSyncTaskTag);
    debugPrint('[BACKGROUND_SYNC] Cancelled all sync tasks');
  }

  /// Lance une synchronisation immédiate en arrière-plan
  Future<void> syncNow() async {
    await initialize();
    await Workmanager().registerOneOffTask(
      '${backgroundSyncTaskName}_immediate',
      backgroundSyncTaskName,
      tag: backgroundSyncTaskTag,
      constraints: Constraints(
        networkType: NetworkType.connected,
      ),
    );
    debugPrint('[BACKGROUND_SYNC] Scheduled immediate sync');
  }

  /// Vérifie si une sync est en attente et la traite
  Future<bool> checkPendingSync() async {
    final prefs = await SharedPreferences.getInstance();
    final pending =
        prefs.getBool(AppConstants.prefPendingBackgroundSync) ?? false;
    if (pending) {
      await prefs.setBool(AppConstants.prefPendingBackgroundSync, false);
    }
    return pending;
  }
}
