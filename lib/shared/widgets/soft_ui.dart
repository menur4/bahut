import 'package:flutter/material.dart';

import '../../core/theme/app_themes.dart';

/// Composants de base du style « sauge » : cartes douces très arrondies,
/// icônes dans des carrés teintés, titres de section en casse normale.

/// Rayon des cartes
const double kSoftRadius = 24;

/// Carte douce : fond carte, coins très arrondis, ombre légère, sans bordure
/// marquée. Cliquable si [onTap] est fourni.
class SoftCard extends StatelessWidget {
  final Widget child;
  final AppColorPalette palette;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;

  const SoftCard({
    super.key,
    required this.child,
    required this.palette,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(kSoftRadius);
    return Container(
      decoration: BoxDecoration(
        color: color ?? palette.backgroundCard,
        borderRadius: radius,
        border: Border.all(color: palette.borderLight.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: palette.textPrimary.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Icône dans un carré arrondi teinté de sa couleur
class TintedIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const TintedIcon({
    super.key,
    required this.icon,
    required this.color,
    this.size = 48,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, color: color, size: size * 0.5),
    );
  }
}

/// Titre de section (« Dernières notes ») avec lien optionnel (« Tout voir »)
class SectionTitle extends StatelessWidget {
  final String title;
  final AppColorPalette palette;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;

  const SectionTitle({
    super.key,
    required this.title,
    required this.palette,
    this.actionLabel,
    this.onAction,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
          ),
          if (trailing != null) trailing!,
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: palette.primary,
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(
                actionLabel!,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Bouton rond (retour, cloche, réglages) avec pastille optionnelle
class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final AppColorPalette palette;
  final VoidCallback? onPressed;
  final String tooltip;
  final bool showDot;

  const RoundIconButton({
    super.key,
    required this.icon,
    required this.palette,
    required this.onPressed,
    required this.tooltip,
    this.showDot = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.backgroundCard,
        shape: const CircleBorder(),
        elevation: 0,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, size: 22, color: palette.textPrimary),
                if (showDot)
                  Positioned(
                    top: 11,
                    right: 12,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: palette.secondary,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: palette.backgroundCard,
                          width: 1.5,
                        ),
                      ),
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

/// Sélecteur segmenté en pilule (« Notes · Moyennes · Stats »)
class PillSegmentedControl extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final AppColorPalette palette;

  const PillSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: palette.textPrimary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selectedIndex,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selectedIndex
                          ? palette.primary
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(21),
                    ),
                    child: Text(
                      labels[i],
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: i == selectedIndex
                            ? palette.textInverse
                            : palette.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Décoration des cartes douces (pour les Container existants)
BoxDecoration softCardDecoration(AppColorPalette palette) => BoxDecoration(
      color: palette.backgroundCard,
      borderRadius: BorderRadius.circular(kSoftRadius),
      border: Border.all(color: palette.borderLight.withValues(alpha: 0.6)),
      boxShadow: [
        BoxShadow(
          color: palette.textPrimary.withValues(alpha: 0.05),
          blurRadius: 20,
          offset: const Offset(0, 6),
        ),
      ],
    );

/// Page secondaire : bouton retour rond, titre centré, action optionnelle.
/// Fond transparent (dégradé peint par MainScaffold ou [withBackground]).
class SubPageScaffold extends StatelessWidget {
  final String title;
  final AppColorPalette palette;
  final Widget body;
  final VoidCallback onBack;
  final Widget? action;

  /// Peindre le dégradé soi-même (page hors du MainScaffold)
  final bool withBackground;

  const SubPageScaffold({
    super.key,
    required this.title,
    required this.palette,
    required this.body,
    required this.onBack,
    this.action,
    this.withBackground = false,
  });

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  RoundIconButton(
                    icon: Icons.chevron_left_rounded,
                    palette: palette,
                    tooltip: 'Retour',
                    onPressed: onBack,
                  ),
                  Expanded(
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  // Équilibre visuel avec le bouton retour
                  SizedBox(
                    width: 48,
                    child: action ?? const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
    if (!withBackground) return scaffold;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: palette.backgroundGradient,
        ),
      ),
      child: scaffold,
    );
  }
}

/// Groupe de lignes dans une seule carte, séparées par des filets
/// (« Compte », « Préférences »)
class SoftListGroup extends StatelessWidget {
  final List<Widget> children;
  final AppColorPalette palette;

  const SoftListGroup({super.key, required this.children, required this.palette});

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        items.add(Divider(
          height: 1,
          indent: 76,
          endIndent: 16,
          color: palette.borderLight,
        ));
      }
      items.add(children[i]);
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: softCardDecoration(palette),
      child: Material(
        type: MaterialType.transparency,
        child: Column(children: items),
      ),
    );
  }
}

/// Ligne : icône teintée, titre, sous-titre, chevron ou élément à droite
class SoftListTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final AppColorPalette palette;
  final Color? titleColor;

  const SoftListTile({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    required this.palette,
    this.titleColor,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              TintedIcon(icon: icon, color: color, size: 44),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: titleColor ?? palette.textPrimary,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: palette.textSecondary),
                      ),
                  ],
                ),
              ),
              if (trailing != null)
                trailing!
              else if (onTap != null)
                Icon(Icons.chevron_right_rounded, color: palette.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}
