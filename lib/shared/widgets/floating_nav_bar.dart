import 'package:flutter/material.dart';

import '../../core/theme/app_themes.dart';

/// Un onglet de la barre de navigation flottante
class FloatingNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final String tooltip;

  /// Pastille corail (ex. messages non lus)
  final bool showDot;

  const FloatingNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.tooltip,
    this.showDot = false,
  });
}

/// Barre de navigation flottante en forme de pilule.
///
/// L'onglet actif s'affiche comme une pastille (icône + libellé), les autres
/// en icône seule. Cibles tactiles ≥ 48 px, libellés lus par TalkBack /
/// VoiceOver.
class FloatingNavBar extends StatelessWidget {
  final List<FloatingNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final AppColorPalette palette;

  const FloatingNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Container(
          height: 72,
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: palette.backgroundCard,
            borderRadius: BorderRadius.circular(36),
            border: Border.all(
              color: palette.borderLight.withValues(alpha: 0.7),
            ),
            boxShadow: [
              BoxShadow(
                color: palette.textPrimary.withValues(alpha: 0.10),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          // stretch : la pastille active occupe toute la hauteur de la barre
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < items.length; i++)
                _NavButton(
                  item: items[i],
                  selected: i == currentIndex,
                  onTap: () => onTap(i),
                  palette: palette,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final FloatingNavItem item;
  final bool selected;
  final VoidCallback onTap;
  final AppColorPalette palette;

  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? palette.textInverse : palette.textSecondary;

    return Expanded(
      flex: selected ? 7 : 3,
      child: Semantics(
        button: true,
        selected: selected,
        label: item.label,
        hint: item.tooltip,
        excludeSemantics: true,
        child: Tooltip(
          message: item.tooltip,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: selected ? palette.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(29),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(
                        selected ? item.activeIcon : item.icon,
                        size: 26,
                        color: fg,
                      ),
                      if (item.showDot)
                        Positioned(
                          top: -1,
                          right: -2,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: palette.secondary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected ? palette.primary : palette.backgroundCard,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (selected) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: fg,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
