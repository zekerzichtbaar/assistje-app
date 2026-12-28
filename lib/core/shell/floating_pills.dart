import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_icon/app_icon_service.dart';
import '../session/models/team.dart';
import '../session/session_providers.dart';
import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/sticker_add_button.dart';
import '../widgets/sticker_icon_button.dart';
import '../widgets/tap_area.dart';
import 'shell_bar.dart';
import 'shell_insets.dart';
import 'team_sheet.dart';

/// Linksboven: het clublogo (→ agenda), of de terugknop als het scherm een
/// ouder heeft. Beide vloeien in elkaar over, als één knop die van vorm
/// verandert.
///
/// Wie in meer dan één team zit, ziet op de tabschermen in plaats van het
/// losse logo het logo met de teamnaam en een ⌄: zo zie je meteen bij welk
/// team je zit (een ouder met twee kinderen meldt niet het verkeerde kind
/// af), en een tik opent de teams om te wisselen.
class HomeBackPill extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tokens = AssistjeTokens.of(context);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final teamCount = ref.watch(
      meProvider.select((me) => me.value?.teams.length ?? 0),
    );
    final team = this.team;
    final showTeam = !showBack && team != null && teamCount > 1;

    final Widget child;
    if (showBack) {
      child = StickerIconButton(
        key: const ValueKey('back'),
        tapKey: const Key('shell-back'),
        label: l10n.shellBack,
        haptic: false,
        onTap: onBack,
        icon: PhosphorIcon(
          PhosphorIconsBold.caretLeft,
          size: 20,
          color: tokens.ink,
        ),
      );
    } else if (showTeam) {
      child = _TeamPill(
        key: const ValueKey('team'),
        team: team,
        clubIcon: clubIcon,
        // Na een wissel naar het begin, net als de wissel in Meer.
        onTap: () => unawaited(showTeamSheet(context, onSwitched: onHome)),
      );
    } else {
      child = StickerIconButton(
        key: const ValueKey('home'),
        tapKey: const Key('shell-home'),
        label: l10n.shellHome,
        haptic: false,
        onTap: onHome,
        icon: _TeamLogo(team: team, clubIcon: clubIcon),
      );
    }

    return SizedBox(
      height: ShellInsets.pillSize,
      child: AnimatedSwitcher(
        duration: duration,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.centerLeft,
          children: [...previous, ?current],
        ),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.9, end: 1).animate(animation),
            child: child,
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Het logo met de teamnaam en een ⌄, als stickerknop (zelfde rand, schaduw
/// en indrukken als [StickerIconButton]). Een lange naam wordt afgekapt; de
/// schermlezer leest hem helemaal voor.
class _TeamPill extends StatefulWidget {
  const _TeamPill({
    super.key,
    required this.team,
    required this.clubIcon,
    required this.onTap,
  });

  final Team team;
  final bool clubIcon;
  final VoidCallback onTap;

  @override
  State<_TeamPill> createState() => _TeamPillState();
}

class _TeamPillState extends State<_TeamPill> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final design = AssistjeDesign.of(context);
    final tokens = AssistjeTokens.of(context);
    final offset = design.pressedOffset(StickerLift.button);
    // Hoogstens de helft van de balk: de bel en de titel houden hun plek.
    final width = math.min(MediaQuery.sizeOf(context).width, 720.0);
    final maxWidth = (width - 2 * ShellInsets.side(context)) / 2;

    final face = AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      height: StickerIconButton.size,
      constraints: BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsets.only(left: 6, right: 10),
      transform: _pressed
          ? Matrix4.translationValues(offset.dx, offset.dy, 0)
          : Matrix4.identity(),
      decoration: BoxDecoration(
        color: design.chip,
        borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
        boxShadow: _pressed ? const [] : design.shadow(StickerLift.button),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _TeamLogo(team: widget.team, clubIcon: widget.clubIcon),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              widget.team.name,
              key: const Key('shell-team-name'),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              // Eén regel in een knop van 44 hoog, net als de titel ernaast.
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.25),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: tokens.ink,
              ),
            ),
          ),
          const SizedBox(width: 4),
          PhosphorIcon(
            PhosphorIconsBold.caretDown,
            size: 14,
            color: tokens.ink,
          ),
        ],
      ),
    );

    return Semantics(
      container: true,
      button: true,
      label: l10n.shellTeamPill(widget.team.name),
      onTap: widget.onTap,
      excludeSemantics: true,
      child: TapArea(
        key: const Key('shell-team'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap,
        child: face,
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
    // Toevoegen: het groene ronde plusje, zoals naast een kop.
    if (action != null && action.add) {
      return KeyedSubtree(
        key: const Key('shell-actions'),
        child: StickerAddButton(
          key: action.key,
          label: action.label,
          onTap: enabled ? onTap : null,
        ),
      );
    }
    final color = action != null && action.destructive
        ? AssistjeDesign.of(context).danger
        : tokens.ink;
    return StickerIconButton(
      tapKey: const Key('shell-actions'),
      label: action?.label ?? l10n.shellActions,
      haptic: false,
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
