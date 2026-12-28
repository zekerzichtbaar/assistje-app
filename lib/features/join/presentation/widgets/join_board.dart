import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/widgets/app_spinner.dart';
import '../../../../core/widgets/sticker_icon_button.dart';
import '../../../../core/widgets/tap_area.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../auth/presentation/widgets/door_board.dart';

// Meedoen (teamlink, bevestiglink, uitnodiging) op de deur van het bord
// Inloggen (`door_board.dart`): dezelfde grond, het logo op de middenstip en één
// witte stickerkaart. Zo wisselt de grond niet meer tussen inloggen en
// meedoen. Altijd licht, ook in het donkere thema.

/// Het lichte stickerontwerp, los van het thema: de deur is altijd licht.
const AssistjeDesign _light = AssistjeDesign(dark: false);

/// Een publiek meedoen-scherm: linksboven de sluitknop (naar de app;
/// uitgelogd brengt de router je dan naar het loginscherm) of, met [onBack],
/// een pijl terug naar de vorige stap, zoals bij aanmelden. Het logo ligt op
/// de middenstip en [card] onderaan.
class JoinBoard extends StatelessWidget {
  const JoinBoard({required this.card, this.onClose, this.onBack, super.key});

  /// Meestal een [DoorBoardCard], [JoinBoardMessage] of [JoinBoardLoading].
  final Widget card;
  final VoidCallback? onClose;

  /// Een stap terug; gaat voor [onClose]. Alleen na de eerste stap.
  final VoidCallback? onBack;

  /// Het logo ligt op de middenstip, zoals bij de inlogcode.
  static const double heroTop =
      DoorFieldPainter.centerY - DoorBoardHero.compactBadgeSize / 2;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onClose = this.onClose;
    final onBack = this.onBack;
    return DoorBoardScaffold(
      leading: onBack != null
          ? StickerIconButton(
              tapKey: const Key('join-back'),
              label: l10n.joinBack,
              haptic: false,
              onTap: onBack,
              icon: const PhosphorIcon(
                PhosphorIconsBold.caretLeft,
                size: 20,
                color: AssistjeDesign.ink,
              ),
            )
          : onClose == null
          ? null
          : StickerIconButton(
              tapKey: const Key('join-close'),
              label: l10n.joinClose,
              haptic: false,
              onTap: onClose,
              icon: const PhosphorIcon(
                PhosphorIconsBold.x,
                size: 20,
                color: AssistjeDesign.ink,
              ),
            ),
      hero: const DoorBoardHero(compact: true),
      heroTop: heroTop,
      card: card,
    );
  }
}

/// Laden: een kaart met een spinner in inkt. Pas na een seconde (net als
/// `LateProgress`): bij een snelle server flitste er anders een lege kaart
/// voorbij. [late] uit: je tikte net, dus meteen laten zien dat hij bezig is.
class JoinBoardLoading extends StatelessWidget {
  const JoinBoardLoading({this.late = true, super.key});

  final bool late;

  @override
  Widget build(BuildContext context) {
    if (!late) return _card;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1200),
      curve: const Interval(1000 / 1200, 1),
      builder: (context, opacity, child) =>
          Opacity(opacity: opacity, child: child),
      child: _card,
    );
  }

  static const Widget _card = DoorBoardCard(
    children: [
      Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: AppSpinner(size: 32, color: AssistjeDesign.ink)),
      ),
    ],
  );
}

/// Een kop, Daan die zegt wat er is, en een knop en/of link; voor "link werkt
/// niet meer" en laadfouten.
class JoinBoardMessage extends StatelessWidget {
  const JoinBoardMessage({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
    super.key,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final actionLabel = this.actionLabel;
    final secondaryLabel = this.secondaryLabel;
    return DoorBoardCard(
      children: [
        DoorBoardHeading(title: title),
        DoorBoardNote(text: message),
        if (actionLabel != null)
          DoorBoardButton(label: actionLabel, onPressed: onAction),
        if (secondaryLabel != null)
          DoorBoardLink(label: secondaryLabel, onPressed: onSecondary),
      ],
    );
  }
}

/// You are already in this team as [name], and one account is one player per
/// team: a second child needs something else.
class JoinAlreadyMember extends StatelessWidget {
  const JoinAlreadyMember({
    required this.onEnter,
    this.name,
    this.message,
    super.key,
  });

  final String? name;

  /// What the server says about it; otherwise the text of the app.
  final String? message;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = this.name;
    return JoinBoardMessage(
      key: const ValueKey('join-already-member'),
      title: name == null || name.isEmpty
          ? l10n.joinAlreadyMemberTitle
          : l10n.joinAlreadyMemberTitleNamed(name),
      message: message ?? l10n.joinAlreadyMemberBody,
      actionLabel: l10n.joinAlreadyMemberEnter,
      onAction: onEnter,
    );
  }
}

/// Links onder elkaar, zonder de ruimte van de kaart ertussen (elke link
/// heeft al een tikvlak van 44).
class JoinBoardLinks extends StatelessWidget {
  const JoinBoardLinks({required this.links, super.key});

  final List<Widget> links;

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: links);
  }
}

/// Een vlak in de kaart (inkrand 1,5, ronding 14, minstens 52 hoog).
///
/// Met [onTap] een witte sticker met knopschaduw die ingedrukt in zijn
/// schaduw schuift (regel 2: wat je aanraakt heeft een schaduw). Zonder: alleen
/// de vette tekst, want met een rand leek je e-mailadres een invulveld.
class JoinBoardPanel extends StatefulWidget {
  const JoinBoardPanel({
    required this.child,
    this.onTap,
    this.trailing = false,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Een pijltje rechts: hier tikken brengt je verder.
  final bool trailing;

  static const double minHeight = 52;

  @override
  State<JoinBoardPanel> createState() => _JoinBoardPanelState();
}

class _JoinBoardPanelState extends State<JoinBoardPanel> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final tappable = onTap != null;
    final pressed = _pressed;
    final offset = _light.pressedOffset(StickerLift.button);

    final content = DefaultTextStyle.merge(
      style: const TextStyle(
        fontSize: 16,
        height: 1.3,
        fontWeight: FontWeight.w600,
        color: AssistjeDesign.ink,
      ),
      child: widget.trailing
          ? Row(
              children: [
                Expanded(child: widget.child),
                const SizedBox(width: 10),
                const ExcludeSemantics(
                  child: Icon(
                    PhosphorIconsBold.caretRight,
                    size: 16,
                    color: AssistjeDesign.ink,
                  ),
                ),
              ],
            )
          : widget.child,
    );

    if (!tappable) return content;

    final face = AnimatedContainer(
      key: const Key('join-panel-face'),
      duration: const Duration(milliseconds: 90),
      constraints: const BoxConstraints(minHeight: JoinBoardPanel.minHeight),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      alignment: Alignment.center,
      transform: pressed
          ? Matrix4.translationValues(offset.dx, offset.dy, 0)
          : Matrix4.identity(),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
        boxShadow: pressed ? null : _light.shadow(StickerLift.button),
      ),
      child: content,
    );

    return MergeSemantics(
      child: Semantics(
        button: true,
        child: TapArea(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _set(true),
          onTapUp: (_) => _set(false),
          onTapCancel: () => _set(false),
          onTap: onTap,
          child: face,
        ),
      ),
    );
  }
}
