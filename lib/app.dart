import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_platform_widgets/flutter_platform_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/services/notification_service.dart';
import 'core/services/quick_actions_service.dart';
import 'core/services/system_integration_service.dart';
import 'core/theme/app_themes.dart';
import 'core/theme/theme_provider.dart';
import 'features/auth/presentation/providers/auth_provider.dart';
import 'features/grades/presentation/providers/grades_provider.dart';
import 'features/homework/presentation/providers/homework_provider.dart';
import 'features/homework/presentation/providers/homework_reminders_provider.dart';
import 'features/schedule/presentation/providers/schedule_provider.dart';
import 'router/app_router.dart';

/// Application principale avec thèmes dynamiques et navigation adaptative
class CalculMoyenneApp extends ConsumerStatefulWidget {
  const CalculMoyenneApp({super.key});

  @override
  ConsumerState<CalculMoyenneApp> createState() => _CalculMoyenneAppState();
}

class _CalculMoyenneAppState extends ConsumerState<CalculMoyenneApp>
    with WidgetsBindingObserver {
  bool _systemIntegrationSetup = false;
  GoRouter? _router;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Mise à jour initiale de la luminosité après le premier frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updatePlatformBrightness();
      _setupSystemIntegration();
    });
  }

  /// Configure les intégrations système (widgets, quick actions)
  void _setupSystemIntegration() {
    if (_systemIntegrationSetup) return;
    _systemIntegrationSetup = true;

    try {
      // Configurer le callback des Quick Actions
      final quickActionsService = ref.read(quickActionsServiceProvider);
      quickActionsService.setCallback((action) {
        try {
          final route = QuickActionsService.getRouteForAction(action);
          // Naviguer vers la route correspondante
          final router = ref.read(appRouterProvider);
          router.go(route);
        } catch (e) {
          debugPrint('[APP] Erreur navigation quick action: $e');
        }
      });

      // Navigation depuis un tap sur une notification : on attend que
      // l'utilisateur soit arrivé dans l'app (après login / biométrie)
      NotificationService.tappedPayload.addListener(_handleNotificationTap);
      _router = ref.read(appRouterProvider);
      _router!.routerDelegate.addListener(_handleNotificationTap);
      _handleNotificationTap();

      // Démarrer les rappels de devoirs/contrôles (reprogrammés à chaque
      // chargement des devoirs)
      ref.read(homeworkRemindersProvider);

      // Écouter les changements de données pour mettre à jour les widgets
      ref.listenManual(gradesStateProvider, (previous, next) {
        if (previous?.grades.length != next.grades.length ||
            previous?.generalAverage != next.generalAverage) {
          _updateSystemIntegrations();
        }
      });

      ref.listenManual(homeworkStateProvider, (previous, next) {
        if (previous?.data?.homeworks.length != next.data?.homeworks.length) {
          _updateSystemIntegrations();
        }
      });

      ref.listenManual(scheduleStateProvider, (previous, next) {
        if (previous?.data?.todayCourses.length != next.data?.todayCourses.length) {
          _updateSystemIntegrations();
        }
      });

      debugPrint('[APP] Intégrations système configurées');
    } catch (e) {
      debugPrint('[APP] Erreur configuration intégrations système: $e');
    }
  }

  /// Routes où l'utilisateur n'est pas encore « dans » l'app
  static const _preAppRoutes = {'/loading', '/login', '/qcm', '/biometric', '/children'};

  /// Ouvre l'écran correspondant à la notification tapée, dès que possible
  void _handleNotificationTap() {
    final payload = NotificationService.tappedPayload.value;
    if (payload == null) return;

    final router = ref.read(appRouterProvider);
    final location = router.routerDelegate.currentConfiguration.uri.path;
    if (location.isEmpty || _preAppRoutes.contains(location)) return;

    final String? route = switch (payload) {
      'grades' || 'good_grade' || 'average_drop' => '/new-grades',
      'messages' => '/messages',
      _ when payload.startsWith('homework') || payload.startsWith('test') => '/homework',
      _ => null,
    };

    NotificationService.tappedPayload.value = null;
    if (route != null && location != route) {
      // Différé : on peut être appelé pendant une notification du router
      Future.microtask(() => router.push(route));
    }
  }

  /// Met à jour les intégrations système (widgets, Spotlight)
  Future<void> _updateSystemIntegrations() async {
    try {
      final systemService = ref.read(systemIntegrationServiceProvider);
      await systemService.updateAll();
    } catch (e) {
      debugPrint('[APP] Erreur mise à jour intégrations système: $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    NotificationService.tappedPayload.removeListener(_handleNotificationTap);
    _router?.routerDelegate.removeListener(_handleNotificationTap);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    _updatePlatformBrightness();
  }

  void _updatePlatformBrightness() {
    final brightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    ref.read(platformBrightnessProvider.notifier).state = brightness;
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);
    final appThemeType = ref.watch(appThemeTypeProvider);

    // Palettes light et dark basées sur le thème sélectionné
    final lightPalette = AppThemes.getPalette(appThemeType);
    final darkPalette = AppThemes.getDarkPalette(appThemeType);

    // Générer les thèmes Material
    final materialLightTheme = AppThemes.generateThemeData(lightPalette);
    final materialDarkTheme = AppThemes.generateThemeData(darkPalette);

    // Thème Cupertino light basé sur la palette
    final cupertinoLightTheme = CupertinoThemeData(
      brightness: Brightness.light,
      primaryColor: lightPalette.primary,
      scaffoldBackgroundColor: lightPalette.backgroundSecondary,
      barBackgroundColor: lightPalette.backgroundPrimary,
      textTheme: CupertinoTextThemeData(
        primaryColor: lightPalette.primary,
        textStyle: TextStyle(fontFamily: 'Urbanist', color: lightPalette.textPrimary),
      ),
    );

    // Thème Cupertino dark basé sur la palette dark
    final cupertinoDarkTheme = CupertinoThemeData(
      brightness: Brightness.dark,
      primaryColor: darkPalette.primary,
      scaffoldBackgroundColor: darkPalette.backgroundSecondary,
      barBackgroundColor: darkPalette.backgroundPrimary,
      textTheme: CupertinoTextThemeData(
        primaryColor: darkPalette.primary,
        textStyle: TextStyle(fontFamily: 'Urbanist', color: darkPalette.textPrimary),
      ),
    );

    // Observer l'état de chargement post-authentification pour l'overlay global
    final authState = ref.watch(authStateProvider);
    // Pas de voile tant que le déverrouillage biométrique n'est pas validé :
    // sinon il masquait l'écran biométrique et, si la fenêtre d'empreinte était
    // annulée, l'app restait bloquée sur « Chargement de vos données… »
    final waitingForBiometric =
        authState.biometricEnabled && !authState.biometricVerified;
    final isPostAuthLoading =
        authState.isPostAuthLoading && !waitingForBiometric;
    final overlayPalette = ref.watch(currentPaletteProvider);

    return PlatformProvider(
      settings: PlatformSettingsData(
        iosUsesMaterialWidgets: false,
        iosUseZeroPaddingForAppbarPlatformIcon: true,
      ),
      builder: (context) => PlatformTheme(
        themeMode: themeMode,
        materialLightTheme: materialLightTheme,
        materialDarkTheme: materialDarkTheme,
        cupertinoLightTheme: cupertinoLightTheme,
        cupertinoDarkTheme: cupertinoDarkTheme,
        builder: (context) => Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              // L'app avec le router
              PlatformApp.router(
                title: 'Bahut',
                debugShowCheckedModeBanner: false,
                localizationsDelegates: const [
                  DefaultMaterialLocalizations.delegate,
                  DefaultWidgetsLocalizations.delegate,
                ],
                routerConfig: router,
              ),
              // Overlay global de chargement post-authentification
              // S'affiche AU-DESSUS du router pour masquer la transition noire
              // Utilise des couleurs codées en dur car on est hors du contexte de l'app
              if (isPostAuthLoading)
                Positioned.fill(
                  child: _LoadingOverlay(palette: overlayPalette),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Voile de chargement après connexion (hors du Theme de l'app : la police
/// est donc précisée explicitement)
class _LoadingOverlay extends StatelessWidget {
  final AppColorPalette palette;

  const _LoadingOverlay({required this.palette});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: palette.backgroundGradient,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: palette.textPrimary.withValues(alpha: 0.10),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Image.asset('assets/IconeBahut-512.png', fit: BoxFit.cover),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                strokeCap: StrokeCap.round,
                color: palette.primary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Chargement de vos données…',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Urbanist',
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: palette.textSecondary,
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
