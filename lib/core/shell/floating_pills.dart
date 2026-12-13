import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_icon/app_icon_service.dart';
import '../session/models/team.dart';
import '../theme/assistje_tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/status_colors.dart';
import '../widgets/sticker_icon_button.dart';
import 'shell_bar.dart';
import 'shell_insets.dart';

/// De zwevende knoppen zijn in licht een [StickerIconButton] (`.ib`); in
/// het donker blijven ze de ronde glazen pill.
Widget _glass(BuildContext context, Widget child) =>
    _PillSurface(width: ShellInsets.pillSize, child: child);

/// Ronde/pilvormige glazen knopachtergrond voor de zwevende pills (donker).
class _PillSurface extends StatelessWidget {
  const _PillSurface({required this.child, this.width});

  final Widget child;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final tokens = AssistjeTokens.of(context);
    final radius = BorderRadius.circular(AssistjeTokens.radiusFull);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          width: width,
          height: ShellInsets.pillSize,
          decoration: BoxDecoration(
            borderRadius: radius,
            color: tokens.surface.withValues(alpha: 0.9),
            border: Border.all(color: tokens.line),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Linksboven: het clublogo (→ agenda), of de terugknop als het scherm een
/// ouder heeft. Beide vloeien in elkaar over, als één knop die van vorm
/// verandert.
class HomeBackPill extends StatelessWidget {
  const HomeBackPill({
    super.key,
    required this.team,
    required this.clubIcon,
    required this.showBack,
    required this.onHome,
    required this.onBack,
  });

  final Team? team;

  /// Het clubwapen is het app-icoon (Profiel → *App-icoon*).
  final bool clubIcon;
  final bool showBack;
  final VoidCallback onHome;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AssistjeTokens.of(context);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);

    return SizedBox.square(
      dimension: ShellInsets.pillSize,
      child: AnimatedSwitcher(
        duration: duration,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.9, end: 1).animate(animation),
            child: child,
          ),
        ),
        child: showBack
            ? StickerIconButton(
                key: const ValueKey('back'),
                tapKey: const Key('shell-back'),
                label: l10n.shellBack,
                haptic: false,
                darkSurface: _glass,
                onTap: onBack,
                icon: PhosphorIcon(
                  PhosphorIconsBold.caretLeft,
                  size: 20,
                  color: tokens.ink,
                ),
              )
            : StickerIconButton(
                key: const ValueKey('home'),
                tapKey: const Key('shell-home'),
                label: l10n.shellHome,
                haptic: false,
                darkSurface: _glass,
                onTap: onHome,
                icon: _TeamLogo(team: team, clubIcon: clubIcon),
              ),
      ),
    );
  }
}

/// Hetzelfde beeld als het app-icoon ([desiredAppIconProvider]): met
/// [clubIcon] aan het clubwapen (zoals `tool/app_icons.dart` het inbakt, op
/// wit), anders het Assistje-icoon. Het teamlogo zelf is vaak leeg; het
/// wapen hangt aan de club.
class _TeamLogo extends StatelessWidget {
  const _TeamLogo({required this.team, required this.clubIcon});

  final Team? team;
  final bool clubIcon;

  static const double _size = 28;

  @override
  Widget build(BuildContext context) {
    final assistje = Image.asset(
      'assets/app_icon/assistje.png',
      width: _size,
      height: _size,
      fit: BoxFit.cover,
    );
    final clubId = team?.clubId;
    if (!clubIcon || clubId == null) return ClipOval(child: assistje);
    return ClipOval(
      child: Container(
        width: _size,
        height: _size,
        color: Colors.white,
        padding: const EdgeInsets.all(3),
        child: Image.network(
          AppIconService.clubLogoUrl(clubId),
          fit: BoxFit.contain,
          // Geen (leesbaar) wapen: dan is het app-icoon ook het standaardicoon.
          errorBuilder: (context, error, stackTrace) =>
              OverflowBox(maxWidth: _size, maxHeight: _size, child: assistje),
        ),
      ),
    );
  }
}

/// Rechtsboven: de bel, met ongelezen-badge (bord Agenda): de getekende bel
/// (24 px) in een [StickerIconButton], met het aantal als koraal stickertje
/// ("9+" boven de 9).
class BellPill extends StatelessWidget {
  const BellPill({super.key, required this.unread, required this.onBell});

  final int unread;
  final VoidCallback onBell;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return StickerIconButton(
      tapKey: const Key('shell-bell'),
      badgeKey: const Key('shell-bell-badge'),
      label: l10n.shellNotificationsUnread(unread),
      haptic: false,
      darkSurface: _glass,
      badge: unread,
      onTap: onBell,
      icon: const Glyph(GlyphName.bell, key: Key('shell-bell-glyph')),
    );
  }
}

/// Rechtsboven, naast de bel: de acties van het scherm onder een ⋯.
class ActionsPill extends StatelessWidget {
  const ActionsPill({super.key, required this.onTap, this.single});

  final VoidCallback onTap;

  /// Heeft het scherm maar één actie, dan staat die als eigen knop in de
  /// balk (met zijn eigen icoon, zoals een iOS-balkknop) in plaats van achter
  /// een ⋯ met een sheet van één regel. Uitgeschakeld = half doorzichtig.
  final ShellAction? single;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tokens = AssistjeTokens.of(context);
    final action = single;
    final enabled = action == null || action.onTap != null;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = action != null && action.destructive
        ? (dark ? StatusColors.red400 : StatusColors.red600)
        : tokens.ink;
    return StickerIconButton(
      tapKey: const Key('shell-actions'),
      label: action?.label ?? l10n.shellActions,
      haptic: false,
      darkSurface: _glass,
      onTap: enabled ? onTap : null,
      icon: action == null
          ? PhosphorIcon(
              PhosphorIconsBold.dotsThree,
              size: 22,
              color: tokens.ink,
            )
          // De eigen key van de actie, zodat tests en schermen hem net zo
          // vinden als de regel in de sheet.
          : KeyedSubtree(
              key: action.key,
              child: PhosphorIcon(action.icon, size: 22, color: color),
            ),
    );
  }
}
