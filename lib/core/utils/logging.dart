import 'package:flutter/foundation.dart';

/// Active les logs dans un build release (diagnostic sur un téléphone) :
/// `flutter build apk --release --dart-define=BAHUT_LOGS=true`
const bool _forceLogs = bool.fromEnvironment('BAHUT_LOGS');

/// Coupe les logs (`debugPrint`) dans les builds release.
///
/// Les logs contiennent des données sensibles (jetons de session, réponses
/// École Directe avec notes et données du compte) et sont lisibles via logcat.
///
/// À appeler au démarrage de CHAQUE isolate : l'app (main) et la tâche
/// WorkManager (callbackDispatcher), car `debugPrint` est propre à l'isolate.
void configureLogging() {
  if (kReleaseMode && !_forceLogs) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }
}
