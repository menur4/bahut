import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_themes.dart';
import '../../../../shared/widgets/soft_ui.dart';

/// En-tête du dashboard : avatar (initiale), salutation, classe,
/// cloche des nouvelles notes et accès aux réglages.
class DashboardHeader extends StatelessWidget {
  final String firstName;
  final String? subtitle;

  /// Photo de l'élève (null = initiale)
  final Uint8List? photo;
  final int unreadGrades;
  final AppColorPalette palette;
  final VoidCallback onNotifications;
  final VoidCallback onSettings;

  const DashboardHeader({
    super.key,
    required this.firstName,
    required this.subtitle,
    this.photo,
    required this.unreadGrades,
    required this.palette,
    required this.onNotifications,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context) {
    final name = _capitalize(firstName);
    final initial = name.isNotEmpty ? name[0] : '?';

    return Row(
      children: [
        // Avatar : photo de l'élève, ou initiale sur fond sauge clair
        Semantics(
          image: true,
          label: 'Photo de $name',
          child: Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.primaryLight.withValues(alpha: 0.35),
              border: Border.all(color: palette.backgroundCard, width: 2.5),
              image: photo != null
                  ? DecorationImage(
                      image: MemoryImage(photo!),
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                    )
                  : null,
            ),
            child: photo == null
                ? Text(
                    initial,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: palette.primaryDark,
                    ),
                  )
                : null,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bonjour, $name 👋',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle != null && subtitle!.isNotEmpty)
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 14,
                    color: palette.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
        RoundIconButton(
          icon: Icons.notifications_none_rounded,
          palette: palette,
          tooltip: unreadGrades > 0
              ? '$unreadGrades nouvelle${unreadGrades > 1 ? 's' : ''} note${unreadGrades > 1 ? 's' : ''}'
              : 'Nouvelles notes',
          showDot: unreadGrades > 0,
          onPressed: onNotifications,
        ),
        const SizedBox(width: 8),
        RoundIconButton(
          icon: Icons.settings_outlined,
          palette: palette,
          tooltip: 'Réglages',
          onPressed: onSettings,
        ),
      ],
    );
  }

  /// « LÉA » → « Léa », « jean-marc » → « Jean-Marc »
  static String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s
        .toLowerCase()
        .split('-')
        .map((p) => p.isEmpty ? p : p[0].toUpperCase() + p.substring(1))
        .join('-');
  }
}
