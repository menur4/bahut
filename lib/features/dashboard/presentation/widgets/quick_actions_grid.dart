import 'package:flutter/material.dart';

import '../../../../core/theme/app_themes.dart';
import '../../../../shared/widgets/soft_ui.dart';

/// Un raccourci du dashboard
class QuickAction {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
}

/// Grille 2 colonnes de raccourcis (icône teintée + libellé)
class QuickActionsGrid extends StatelessWidget {
  final List<QuickAction> actions;
  final AppColorPalette palette;

  const QuickActionsGrid({
    super.key,
    required this.actions,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < actions.length; i += 2) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 12));
      rows.add(Row(
        children: [
          Expanded(child: _QuickActionTile(action: actions[i], palette: palette)),
          const SizedBox(width: 12),
          Expanded(
            child: i + 1 < actions.length
                ? _QuickActionTile(action: actions[i + 1], palette: palette)
                : const SizedBox.shrink(),
          ),
        ],
      ));
    }
    return Column(children: rows);
  }
}

class _QuickActionTile extends StatelessWidget {
  final QuickAction action;
  final AppColorPalette palette;

  const _QuickActionTile({required this.action, required this.palette});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: action.label,
      excludeSemantics: true,
      child: SoftCard(
        palette: palette,
        onTap: action.onTap,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            TintedIcon(icon: action.icon, color: action.color, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                action.label,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
