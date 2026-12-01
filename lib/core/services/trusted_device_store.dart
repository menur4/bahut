import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../constants/app_constants.dart';

/// Jetons d'appareil de confiance École Directe (cn/cv), un couple par compte.
///
/// Après un QCM réussi, École Directe fournit `cn`/`cv` : renvoyés au login,
/// ils évitent de redemander le QCM. Ils sont propres à chaque compte : en
/// envoyer un d'un autre compte provoque un nouveau QCM.
///
/// Sans dépendance à Riverpod : utilisable depuis l'isolate WorkManager.
class TrustedDeviceStore {
  TrustedDeviceStore._();

  /// Préfixe commun des clés (utilisé pour les préserver à la déconnexion)
  static const String keyPrefix = 'ed_device_';

  static String _normalize(String username) => username.trim().toLowerCase();
  static String _cnKey(String username) => '${keyPrefix}cn_${_normalize(username)}';
  static String _cvKey(String username) => '${keyPrefix}cv_${_normalize(username)}';

  /// Lit le couple cn/cv du compte [username], ou null s'il n'y en a pas.
  ///
  /// Migration : si le compte n'a pas encore de couple dédié, reprend l'ancien
  /// couple global (versions ≤ 1.5.2) et le rattache à ce compte.
  static Future<({String cn, String cv})?> read(
    FlutterSecureStorage storage,
    String username,
  ) async {
    final cn = await storage.read(key: _cnKey(username));
    final cv = await storage.read(key: _cvKey(username));
    if (cn != null && cv != null) return (cn: cn, cv: cv);

    final legacyCn = await storage.read(key: AppConstants.secureStorageDeviceCn);
    final legacyCv = await storage.read(key: AppConstants.secureStorageDeviceCv);
    if (legacyCn == null || legacyCv == null) return null;

    await write(storage, username, cn: legacyCn, cv: legacyCv);
    await storage.delete(key: AppConstants.secureStorageDeviceCn);
    await storage.delete(key: AppConstants.secureStorageDeviceCv);
    return (cn: legacyCn, cv: legacyCv);
  }

  /// Enregistre le couple cn/cv du compte [username]
  static Future<void> write(
    FlutterSecureStorage storage,
    String username, {
    required String cn,
    required String cv,
  }) async {
    await storage.write(key: _cnKey(username), value: cn);
    await storage.write(key: _cvKey(username), value: cv);
  }

  /// Supprime le couple du compte [username] (ex. compte retiré de l'app)
  static Future<void> delete(FlutterSecureStorage storage, String username) async {
    await storage.delete(key: _cnKey(username));
    await storage.delete(key: _cvKey(username));
  }
}
