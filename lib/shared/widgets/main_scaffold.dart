import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_themes.dart';
import '../../core/theme/chanel_theme.dart';
import '../../core/theme/chanel_typography.dart';
import '../../core/theme/theme_provider.dart';
import '../../features/gamification/presentation/widgets/badge_celebration.dart';
import '../../router/app_router.dart';
import 'floating_nav_bar.dart';
import '../../features/messages/presentation/providers/messages_provider.dart';

/// Scaffold principal avec navigation bottom
/// Conforme aux HIG Apple (icônes adaptatives, haptic feedback, accessibilité)
class MainScaffold extends ConsumerStatefulWidget {
  final Widget child;

  const MainScaffold({super.key, required this.child});

  @override
  ConsumerState<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends ConsumerState<MainScaffold> {
  DateTime? _lastBackPressTime;

  int _calculateSelectedIndex(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    if (location.startsWith('/dashboard')) return 0;
    if (location.startsWith('/grades')) return 1;
    if (location.startsWith('/schedule') || location.startsWith('/homework')) return 2;
    if (location.startsWith('/messages')) return 3;
    if (location.startsWith('/profile')) return 4;
    return 0;
  }

  void _onItemTapped(BuildContext context, int index) {
    // Haptic feedback sur iOS (HIG)
    if (Platform.isIOS) {
      HapticFeedback.selectionClick();
    }

    switch (index) {
      case 0:
        context.go(AppRoutes.dashboard);
        break;
      case 1:
        context.go(AppRoutes.grades);
        break;
      case 2:
        context.go(AppRoutes.schedule);
        break;
      case 3:
        context.go(AppRoutes.messages);
        break;
      case 4:
        context.go(AppRoutes.profile);
        break;
    }
  }

  Future<bool> _onWillPop(AppColorPalette palette) async {
    final now = DateTime.now();

    // Si on est sur le dashboard, demander confirmation pour quitter
    final location = GoRouterState.of(context).matchedLocation;
    if (location.startsWith('/dashboard')) {
      // Double tap rapide pour quitter (moins de 2 secondes)
      if (_lastBackPressTime != null &&
          now.difference(_lastBackPressTime!) < const Duration(seconds: 2)) {
        return true; // Quitter l'app
      }

      _lastBackPressTime = now;

      // Afficher la popup de confirmation
      final shouldExit = await showModalBottomSheet<bool>(
        context: context,
        backgroundColor: palette.backgroundCard,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(ChanelTheme.radiusLg)),
        ),
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(ChanelTheme.spacing4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Handle
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.borderLight,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: ChanelTheme.spacing4),

                Icon(
                  Icons.exit_to_app,
                  size: 48,
                  color: palette.primary,
                ),
                const SizedBox(height: ChanelTheme.spacing3),

                Text(
                  'Quitter l\'application ?',
                  style: ChanelTypography.titleMedium.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: ChanelTheme.spacing2),

                Text(
                  'Appuyez à nouveau pour confirmer',
                  style: ChanelTypography.bodySmall.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: ChanelTheme.spacing6),

                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text(
                          'Annuler',
                          style: TextStyle(color: palette.textSecondary),
                        ),
                      ),
                    ),
                    const SizedBox(width: ChanelTheme.spacing3),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: palette.primary,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Quitter'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

      return shouldExit ?? false;
    }

    // Si on n'est pas sur le dashboard, revenir au dashboard
    context.go(AppRoutes.dashboard);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(currentPaletteProvider);
    final selectedIndex = _calculateSelectedIndex(context);
    final unreadMessages = ref.watch(messagesProvider.select((s) => s.totalUnread));
    final isIOS = Platform.isIOS;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _onWillPop(palette);
        if (shouldPop && mounted) {
          SystemNavigator.pop();
        }
      },
      child: BadgeCelebrationManager(
        // Fond en dégradé commun à tous les écrans (visible là où l'écran
        // a un fond transparent) + barre de navigation flottante
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: palette.backgroundGradient,
            ),
          ),
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: widget.child,
            bottomNavigationBar: FloatingNavBar(
              palette: palette,
              currentIndex: selectedIndex,
              onTap: (index) => _onItemTapped(context, index),
              items: [
                FloatingNavItem(
                  icon: isIOS ? CupertinoIcons.house : Icons.home_outlined,
                  activeIcon: isIOS ? CupertinoIcons.house_fill : Icons.home_rounded,
                  label: 'Accueil',
                  tooltip: 'Tableau de bord',
                ),
                FloatingNavItem(
                  icon: isIOS ? CupertinoIcons.doc_text : Icons.assignment_outlined,
                  activeIcon: isIOS ? CupertinoIcons.doc_text_fill : Icons.assignment_rounded,
                  label: 'Notes',
                  tooltip: 'Voir les notes',
                ),
                FloatingNavItem(
                  icon: isIOS ? CupertinoIcons.calendar : Icons.calendar_today_outlined,
                  activeIcon: isIOS ? CupertinoIcons.calendar : Icons.calendar_today_rounded,
                  label: 'Agenda',
                  tooltip: 'Cours et devoirs',
                ),
                FloatingNavItem(
                  icon: isIOS ? CupertinoIcons.mail : Icons.mail_outline_rounded,
                  activeIcon: isIOS ? CupertinoIcons.mail_solid : Icons.mail_rounded,
                  label: 'Messages',
                  tooltip: unreadMessages > 0
                      ? '$unreadMessages message${unreadMessages > 1 ? 's' : ''} non lu${unreadMessages > 1 ? 's' : ''}'
                      : 'Messagerie',
                  showDot: unreadMessages > 0,
                ),
                FloatingNavItem(
                  icon: isIOS ? CupertinoIcons.person : Icons.person_outline,
                  activeIcon: isIOS ? CupertinoIcons.person_fill : Icons.person_rounded,
                  label: 'Profil',
                  tooltip: 'Mon profil',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
