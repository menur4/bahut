import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:local_auth_darwin/local_auth_darwin.dart';

import '../../../../core/theme/theme_provider.dart';
import '../../../../router/app_router.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/providers/child_photo_provider.dart';

/// Écran de déverrouillage biométrique
class BiometricScreen extends ConsumerStatefulWidget {
  const BiometricScreen({super.key});

  @override
  ConsumerState<BiometricScreen> createState() => _BiometricScreenState();
}

class _BiometricScreenState extends ConsumerState<BiometricScreen> {
  final LocalAuthentication _localAuth = LocalAuthentication();
  bool _isAuthenticating = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    // Déclencher l'authentification biométrique au chargement
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _authenticate();
    });
  }

  Future<void> _authenticate() async {
    final authState = ref.read(authStateProvider);

    // Si pas connecté, aller vers login
    if (!authState.isAuthenticated) {
      context.go(AppRoutes.login);
      return;
    }

    // Si biométrie pas activée, aller directement au dashboard
    if (!authState.biometricEnabled) {
      _navigateToNext();
      return;
    }

    setState(() {
      _isAuthenticating = true;
      _errorMessage = null;
    });

    try {
      // Vérifier si la biométrie est disponible
      final canCheckBiometrics = await _localAuth.canCheckBiometrics;
      final isDeviceSupported = await _localAuth.isDeviceSupported();

      if (!canCheckBiometrics || !isDeviceSupported) {
        // Biométrie non disponible, désactiver et continuer
        await ref.read(authStateProvider.notifier).setBiometricEnabled(false);
        _navigateToNext();
        return;
      }

      // Authentifier
      // Fenêtre système (non personnalisable visuellement) : textes en français
      final firstName = ref.read(authStateProvider).selectedChild?.prenom;
      final authenticated = await _localAuth.authenticate(
        localizedReason: firstName != null && firstName.isNotEmpty
            ? 'Accédez aux notes et devoirs de ${_capitalize(firstName)}'
            : 'Accédez à vos notes et devoirs',
        authMessages: const [
          AndroidAuthMessages(
            signInTitle: 'Déverrouiller Bahut',
            biometricHint: 'Posez votre doigt sur le capteur',
            biometricNotRecognized: 'Empreinte non reconnue, réessayez',
            biometricSuccess: 'Déverrouillé',
            biometricRequiredTitle: 'Biométrie requise',
            deviceCredentialsRequiredTitle: 'Code de déverrouillage requis',
            deviceCredentialsSetupDescription:
                'Configurez un code de déverrouillage dans les réglages du téléphone',
            goToSettingsButton: 'Réglages',
            goToSettingsDescription:
                'Aucune empreinte enregistrée. Ajoutez-en une dans les réglages du téléphone.',
            cancelButton: 'Annuler',
          ),
          IOSAuthMessages(
            cancelButton: 'Annuler',
            goToSettingsButton: 'Réglages',
            goToSettingsDescription:
                'Activez Face ID ou Touch ID dans les réglages du téléphone.',
            lockOut: 'La biométrie est verrouillée. Déverrouillez votre téléphone pour la réactiver.',
            localizedFallbackTitle: 'Utiliser le code',
          ),
        ],
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );

      if (authenticated) {
        _navigateToNext();
      } else {
        setState(() {
          _errorMessage = 'Authentification annulée';
          _isAuthenticating = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Erreur d\'authentification';
        _isAuthenticating = false;
      });
    }
  }

  void _navigateToNext() {
    // Marquer la biométrie comme vérifiée pour éviter une double demande
    ref.read(authStateProvider.notifier).completeBiometricVerification();
    final authState = ref.read(authStateProvider);
    if (authState.hasMultipleChildren && authState.selectedChildId == null) {
      context.go(AppRoutes.children);
    } else {
      context.go(AppRoutes.dashboard);
    }
  }

  void _usePassword() {
    // Déconnecter et aller vers login
    ref.read(authStateProvider.notifier).logout();
    context.go(AppRoutes.login);
  }

  static String _capitalize(String s) => s.isEmpty
      ? s
      : s[0].toUpperCase() + s.substring(1).toLowerCase();

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(currentPaletteProvider);
    final child = ref.watch(authStateProvider).selectedChild;
    final photo =
        child == null ? null : ref.watch(childPhotoProvider(child)).valueOrNull;
    final name = child != null ? _capitalize(child.prenom) : null;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: palette.backgroundGradient,
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Icône de l'app
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 56,
                    height: 56,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: palette.textPrimary.withValues(alpha: 0.10),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Image.asset('assets/IconeBahut-512.png',
                        fit: BoxFit.cover, semanticLabel: 'Bahut'),
                  ),
                ),
                const Spacer(),

                // Élève
                Center(
                  child: Container(
                    width: 96,
                    height: 96,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.primaryLight.withValues(alpha: 0.35),
                      border: Border.all(color: palette.backgroundCard, width: 4),
                      boxShadow: [
                        BoxShadow(
                          color: palette.textPrimary.withValues(alpha: 0.08),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                      image: photo != null
                          ? DecorationImage(
                              image: MemoryImage(photo),
                              fit: BoxFit.cover,
                              alignment: Alignment.topCenter,
                            )
                          : null,
                    ),
                    child: photo == null
                        ? Text(
                            name?.isNotEmpty == true ? name![0] : '?',
                            style: TextStyle(
                              fontSize: 38,
                              fontWeight: FontWeight.w800,
                              color: palette.primaryDark,
                            ),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  name != null ? 'Bon retour 👋' : 'Bahut est verrouillé',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  name != null
                      ? 'Déverrouillez pour voir les notes de $name'
                      : 'Déverrouillez pour accéder à vos notes',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: palette.textSecondary),
                ),
                const SizedBox(height: 36),

                // Bouton empreinte
                Center(
                  child: Semantics(
                    button: true,
                    label: 'Déverrouiller avec la biométrie',
                    child: GestureDetector(
                      onTap: _isAuthenticating ? null : _authenticate,
                      child: Container(
                        width: 104,
                        height: 104,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.primary,
                          boxShadow: [
                            BoxShadow(
                              color: palette.primary.withValues(alpha: 0.35),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: _isAuthenticating
                            ? Center(
                                child: SizedBox(
                                  width: 32,
                                  height: 32,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    color: palette.textInverse,
                                  ),
                                ),
                              )
                            : Icon(Icons.fingerprint_rounded,
                                size: 56, color: palette.textInverse),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  _isAuthenticating
                      ? 'Authentification en cours…'
                      : 'Touchez pour déverrouiller',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Center(
                    child: Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: palette.error.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: palette.error,
                        ),
                      ),
                    ),
                  ),
                ],
                const Spacer(),

                // Repli : mot de passe
                TextButton(
                  onPressed: _usePassword,
                  style: TextButton.styleFrom(
                    foregroundColor: palette.primaryDark,
                    minimumSize: const Size(0, 48),
                  ),
                  child: const Text(
                    'Utiliser le mot de passe',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
