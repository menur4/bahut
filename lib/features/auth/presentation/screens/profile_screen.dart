import 'package:flutter/material.dart';
import 'package:flutter_platform_widgets/flutter_platform_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../../core/theme/app_themes.dart';
import '../../../../core/theme/chanel_typography.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../router/app_router.dart';
import '../../../../shared/widgets/soft_ui.dart';
import '../../../dashboard/domain/average_evolution.dart';
import '../../../homework/presentation/providers/homework_provider.dart';
import '../../../new_grades/presentation/providers/new_grades_provider.dart';
import '../../data/models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/child_photo_provider.dart';
import '../../../grades/presentation/providers/grades_provider.dart';
import '../../../gamification/domain/models/badge_model.dart';
import '../../../gamification/presentation/providers/badges_provider.dart';

/// Écran du profil
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  String _appVersion = '';

  @override
  void initState() {
    super.initState();
    _loadAppVersion();
  }

  Future<void> _loadAppVersion() async {
    final packageInfo = await PackageInfo.fromPlatform();
    if (mounted) {
      setState(() {
        _appVersion = 'v${packageInfo.version}';
      });
    }
  }

  Future<void> _switchAccount(SavedAccount account, AppColorPalette palette) async {
    await ref.read(authStateProvider.notifier).switchAccount(account);
    final authState = ref.read(authStateProvider);
    if (authState.mfaRequired) {
      // MFA requis pour ce compte - le router navigue automatiquement vers /qcm
      return;
    }
    await ref.read(gradesStateProvider.notifier).clearCache();
    if (mounted) context.go(AppRoutes.dashboard);
  }

  Future<void> _showAddAccountSheet(AppColorPalette palette) async {
    final usernameCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    String? errorMsg;
    bool loading = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.backgroundCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            24, 24, 24,
            24 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Ajouter un compte',
                style: ChanelTypography.headlineSmall.copyWith(color: palette.textPrimary),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: usernameCtrl,
                decoration: InputDecoration(
                  labelText: 'Identifiant',
                  labelStyle: TextStyle(color: palette.textSecondary),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: passwordCtrl,
                decoration: InputDecoration(
                  labelText: 'Mot de passe',
                  labelStyle: TextStyle(color: palette.textSecondary),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
                obscureText: true,
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 8),
                Text(errorMsg!, style: TextStyle(color: palette.error, fontSize: 13)),
              ],
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: loading
                    ? null
                    : () async {
                        if (usernameCtrl.text.isEmpty || passwordCtrl.text.isEmpty) {
                          setSheetState(() => errorMsg = 'Identifiant et mot de passe requis');
                          return;
                        }
                        setSheetState(() { loading = true; errorMsg = null; });
                        // Appel login via le notifier (sauvegarde auto du compte)
                        await ref.read(authStateProvider.notifier).login(
                          usernameCtrl.text.trim(),
                          passwordCtrl.text,
                        );
                        final authState = ref.read(authStateProvider);
                        if (authState.errorMessage != null) {
                          setSheetState(() {
                            loading = false;
                            errorMsg = authState.errorMessage;
                          });
                        } else {
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          await ref.read(gradesStateProvider.notifier).clearCache();
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: palette.accent,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: loading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Se connecter', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      ),
    );
    usernameCtrl.dispose();
    passwordCtrl.dispose();
  }

  Future<void> _removeSavedAccount(String username, AppColorPalette palette) async {
    final confirmed = await showPlatformDialog<bool>(
      context: context,
      builder: (context) => PlatformAlertDialog(
        title: const Text('Supprimer le compte'),
        content: const Text('Retirer ce compte de la liste des accès rapides ?'),
        actions: [
          PlatformDialogAction(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          PlatformDialogAction(
            onPressed: () => Navigator.of(context).pop(true),
            material: (_, __) => MaterialDialogActionData(
              child: Text('Supprimer', style: TextStyle(color: palette.error)),
            ),
            cupertino: (_, __) => CupertinoDialogActionData(
              isDestructiveAction: true,
              child: const Text('Supprimer'),
            ),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authStateProvider.notifier).removeSavedAccount(username);
    }
  }

  Future<void> _logout(AppColorPalette palette) async {
    final confirmed = await showPlatformDialog<bool>(
      context: context,
      builder: (context) => PlatformAlertDialog(
        title: const Text('Déconnexion'),
        content: const Text('Voulez-vous vraiment vous déconnecter ?'),
        actions: [
          PlatformDialogAction(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          PlatformDialogAction(
            onPressed: () => Navigator.of(context).pop(true),
            material: (_, __) => MaterialDialogActionData(
              child: Text(
                'Déconnexion',
                style: TextStyle(color: palette.error),
              ),
            ),
            cupertino: (_, __) => CupertinoDialogActionData(
              isDestructiveAction: true,
              child: const Text('Déconnexion'),
            ),
            child: const Text('Déconnexion'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref.read(authStateProvider.notifier).logout();
      await ref.read(gradesStateProvider.notifier).clearCache();
      if (mounted) {
        context.go(AppRoutes.login);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authStateProvider);
    final selectedChild = authState.selectedChild;
    final palette = ref.watch(currentPaletteProvider);
    final themeMode = ref.watch(themeModeProvider);
    final unread = ref.watch(unreadGradesCountProvider);
    final otherAccounts = authState.savedAccounts
        .where((a) => a.username != authState.currentUsername)
        .toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Text(
              'Profil',
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 16),

            if (selectedChild != null) ...[
              _ProfileCard(child: selectedChild, palette: palette),
              const SizedBox(height: 16),
            ],

            _BadgesPreviewSection(
              palette: palette,
              onTap: () => context.push(AppRoutes.badges),
            ),
            const SizedBox(height: 24),

            // Compte
            SectionTitle(title: 'Compte', palette: palette),
            const SizedBox(height: 12),
            SoftListGroup(
              palette: palette,
              children: [
                SoftListTile(
                  icon: Icons.notifications_none_rounded,
                  color: palette.secondary,
                  title: 'Nouvelles notes',
                  subtitle: unread > 0
                      ? '$unread non lue${unread > 1 ? 's' : ''}'
                      : 'Les notes dans l\'ordre d\'arrivée',
                  onTap: () => context.push('/new-grades'),
                  palette: palette,
                ),
                SoftListTile(
                  icon: Icons.tune_rounded,
                  color: palette.primary,
                  title: 'Réglages',
                  subtitle: 'Thème, rappels, synchronisation, sécurité',
                  onTap: () => context.push(AppRoutes.settings),
                  palette: palette,
                ),
                if (authState.hasMultipleChildren)
                  SoftListTile(
                    icon: Icons.switch_account_outlined,
                    color: palette.info,
                    title: 'Changer d\'enfant',
                    subtitle: 'Basculer vers un autre profil',
                    onTap: () => context.go(AppRoutes.children),
                    palette: palette,
                  ),
                for (final account in otherAccounts)
                  SoftListTile(
                    icon: Icons.person_outline_rounded,
                    color: palette.accent,
                    title: account.displayName,
                    subtitle: account.children.isNotEmpty
                        ? 'Basculer · ${account.children.map((c) => c.prenom).join(', ')}'
                        : 'Basculer vers ce compte',
                    onTap: () => _switchAccount(account, palette),
                    trailing: IconButton(
                      tooltip: 'Retirer ce compte',
                      icon: Icon(Icons.close_rounded, color: palette.textTertiary),
                      onPressed: () => _removeSavedAccount(account.username, palette),
                    ),
                    palette: palette,
                  ),
                SoftListTile(
                  icon: Icons.person_add_alt_outlined,
                  color: palette.info,
                  title: 'Ajouter un compte',
                  subtitle: 'Se connecter avec un autre identifiant',
                  onTap: () => _showAddAccountSheet(palette),
                  palette: palette,
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Préférences
            SectionTitle(title: 'Préférences', palette: palette),
            const SizedBox(height: 12),
            SoftCard(
              palette: palette,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Apparence',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  PillSegmentedControl(
                    labels: const ['Système', 'Clair', 'Sombre'],
                    selectedIndex: switch (themeMode) {
                      ThemeMode.system => 0,
                      ThemeMode.light => 1,
                      ThemeMode.dark => 2,
                    },
                    onChanged: (i) => ref.read(themeModeProvider.notifier).setThemeMode(
                          const [ThemeMode.system, ThemeMode.light, ThemeMode.dark][i],
                        ),
                    palette: palette,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Déconnexion
            SoftListGroup(
              palette: palette,
              children: [
                SoftListTile(
                  icon: Icons.logout_rounded,
                  color: palette.error,
                  title: 'Se déconnecter',
                  titleColor: palette.error,
                  onTap: () => _logout(palette),
                  trailing: const SizedBox.shrink(),
                  palette: palette,
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'Bahut $_appVersion',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: palette.textTertiary),
            ),
          ],
        ),
      ),
    );
  }
}

/// Carte élève : photo, nom, classe, chiffres clés
class _ProfileCard extends ConsumerWidget {
  final ChildModel child;
  final AppColorPalette palette;

  const _ProfileCard({required this.child, required this.palette});

  static String _cap(String s) => s
      .toLowerCase()
      .split(RegExp(r'(?=[ -])'))
      .map((p) {
        final lead = p.startsWith(' ') || p.startsWith('-') ? p[0] : '';
        final w = lead.isEmpty ? p : p.substring(1);
        return w.isEmpty ? p : '$lead${w[0].toUpperCase()}${w.substring(1)}';
      })
      .join();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photo = ref.watch(childPhotoProvider(child)).valueOrNull;
    final gradesState = ref.watch(gradesStateProvider);
    final badges = ref.watch(badgesProvider);
    final pendingHomework = ref.watch(homeworkStateProvider).pendingCount;

    // Moyenne : période sélectionnée, sinon la dernière période avec des notes
    var grades = gradesState.filteredGrades;
    if (grades.isEmpty) {
      for (final p in gradesState.periods.reversed) {
        final g = gradesState.grades.where((x) => x.codePeriode == p.codePeriode).toList();
        if (g.isNotEmpty) {
          grades = g;
          break;
        }
      }
    }
    final average = generalAverageOf(grades);
    final name = '${_cap(child.prenom)} ${_cap(child.nom)}'.trim();

    return SoftCard(
      palette: palette,
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 76,
                height: 76,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.primaryLight.withValues(alpha: 0.35),
                  border: Border.all(
                    color: palette.primaryLight.withValues(alpha: 0.8),
                    width: 2.5,
                  ),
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
                        child.prenom.isNotEmpty ? child.prenom[0].toUpperCase() : '?',
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: palette.primaryDark,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                      ),
                    ),
                    if (child.classe != null && child.classe!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: palette.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          child.classe!,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: palette.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: palette.borderLight),
          const SizedBox(height: 14),
          Row(
            children: [
              _Stat(
                value: average != null
                    ? average.toStringAsFixed(2).replaceAll('.', ',')
                    : '--',
                label: 'Moyenne',
                palette: palette,
              ),
              _Stat(value: '${grades.length}', label: 'Notes', palette: palette),
              _Stat(
                value: '${badges.unlockedCount}',
                label: 'Badges',
                palette: palette,
              ),
              _Stat(value: '$pendingHomework', label: 'Devoirs', palette: palette),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  final AppColorPalette palette;

  const _Stat({required this.value, required this.label, required this.palette});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(fontSize: 13, color: palette.textSecondary)),
        ],
      ),
    );
  }
}

/// Section de prévisualisation des badges
class _BadgesPreviewSection extends ConsumerWidget {
  final AppColorPalette palette;
  final VoidCallback onTap;

  const _BadgesPreviewSection({
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final badgesState = ref.watch(badgesProvider);
    final progress = badgesState.totalBadges > 0
        ? badgesState.unlockedCount / badgesState.totalBadges
        : 0.0;

    // Récupérer les derniers badges débloqués (max 4)
    final recentBadges = badgesState.unlockedBadges
        .toList()
      ..sort((a, b) => b.unlockedAt.compareTo(a.unlockedAt));
    final displayBadges = recentBadges.take(4).toList();

    return SoftCard(
      palette: palette,
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TintedIcon(
                icon: Icons.emoji_events_outlined,
                color: palette.accent,
                size: 44,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Badges',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    Text(
                      '${badgesState.unlockedCount} sur ${badgesState.totalBadges} débloqués',
                      style: TextStyle(fontSize: 13, color: palette.textSecondary),
                    ),
                  ],
                ),
              ),
              if (badgesState.unseenCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: palette.secondary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    badgesState.unseenCount == 1
                        ? '1 nouveau'
                        : '${badgesState.unseenCount} nouveaux',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: palette.secondary,
                    ),
                  ),
                )
              else
                Icon(Icons.chevron_right_rounded, color: palette.textTertiary),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: palette.textPrimary.withValues(alpha: 0.06),
              valueColor: AlwaysStoppedAnimation(palette.accent),
            ),
          ),
          if (displayBadges.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: displayBadges.map((unlockedBadge) {
                final badge = BadgeDefinitions.getById(unlockedBadge.badgeId);
                if (badge == null) return const SizedBox.shrink();
                return Container(
                  margin: const EdgeInsets.only(right: 8),
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: badge.rarity.color.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(badge.icon, style: const TextStyle(fontSize: 22)),
                  ),
                );
              }).toList(),
            ),
          ] else ...[
            const SizedBox(height: 10),
            Text(
              'Les premiers badges arrivent avec les premières notes.',
              style: TextStyle(fontSize: 13, color: palette.textTertiary),
            ),
          ],
        ],
      ),
    );
  }
}
