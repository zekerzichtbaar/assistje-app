import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/widgets/app_spinner.dart';
import '../../../../core/widgets/sticker_icon_button.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../auth/presentation/widgets/door_board.dart';

// Meedoen (teamlink, bevestiglink, uitnodiging) op de deur van het bord
// Inloggen (`door_board.dart`): dezelfde grond, het logo op de middenstip en één
// witte stickerkaart. Zo wisselt de grond niet meer tussen inloggen en
// meedoen. Altijd licht, ook in het donkere thema.

/// Het lichte stickerontwerp, los van het thema: de deur is altijd licht.
const AssistjeDesign _light = AssistjeDesign(dark: false);

/// Een publiek meedoen-scherm: de sluitknop linksboven (naar de app;
/// uitgelogd brengt de router je dan naar het loginscherm), het logo op de
/// middenstip en [card] onderaan.
class JoinBoard extends StatelessWidget {
  const JoinBoard({required this.card, this.onClose, super.key});

  /// Meestal een [DoorBoardCard], [JoinBoardMessage] of [JoinBoardLoading].
  final Widget card;
  final VoidCallback? onClose;

  /// Het logo ligt op de middenstip, zoals bij de inlogcode.
  static const double heroTop =
      DoorFieldPainter.centerY - DoorBoardHero.compactBadgeSize / 2;

  @override
  Widget build(BuildContext context) {
    final onClose = this.onClose;
    return DoorBoardScaffold(
      leading: onClose == null
          ? null
          : StickerIconButton(
              tapKey: const Key('join-close'),
              label: AppLocalizations.of(context).joinClose,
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

/// Laden: de kaart met een spinner in inkt, zodat de kaart al ligt waar de
/// stap straks komt.
class JoinBoardLoading extends StatelessWidget {
  const JoinBoardLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return const DoorBoardCard(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Center(child: AppSpinner(size: 32, color: AssistjeDesign.ink)),
        ),
      ],
    );
  }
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
/// schaduw schuift (regel 2: wat je aanraakt heeft een schaduw). Zonder: crème
/// zoals een veld, alleen informerend, dus zonder schaduw.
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
    final pressed = _pressed && tappable;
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
        color: tappable ? Colors.white : DoorBoardColors.input,
        borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
        boxShadow: tappable && !pressed
            ? _light.shadow(StickerLift.button)
            : null,
      ),
      child: content,
    );

    if (!tappable) return face;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: GestureDetector(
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
