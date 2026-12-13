import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../auth/presentation/widgets/door_board.dart';

// Bouwstenen van de intro's op de deur van het bord Inloggen
// (`door_board.dart`): grond, hoofdknop, kop en notitie komen daarvandaan;
// hier alleen wat de intro extra heeft. Altijd licht, net als de deur.

/// Het lichte stickerontwerp, los van het thema: de intro is altijd licht.
const AssistjeDesign _light = AssistjeDesign(dark: false);

/// De marge van een intro-stap: 18 opzij, zoals de kaart van de deur.
const EdgeInsets introStepPadding = EdgeInsets.fromLTRB(
  DoorBoardScaffold.cardInset,
  16,
  DoorBoardScaffold.cardInset,
  24,
);

/// "Later" rechtsboven op de deur: een witte stickerknop met inkrand en
/// knopschaduw (tikbaar, regel 2), minstens 44 hoog. Ingedrukt schuift hij
/// in zijn schaduw, zoals de terug- en sluitknop van de deur.
class IntroLaterButton extends StatefulWidget {
  const IntroLaterButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;

  /// Het tikvlak, ook de minimale maat van de knop.
  static const double minSize = 44;

  @override
  State<IntroLaterButton> createState() => _IntroLaterButtonState();
}

class _IntroLaterButtonState extends State<IntroLaterButton> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final offset = _light.pressedOffset(StickerLift.button);
    return Semantics(
      container: true,
      button: true,
      label: widget.label,
      onTap: widget.onPressed,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onPressed,
        child: AnimatedContainer(
          key: const Key('intro-later-face'),
          duration: const Duration(milliseconds: 90),
          constraints: const BoxConstraints(
            minHeight: IntroLaterButton.minSize,
            minWidth: IntroLaterButton.minSize,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          alignment: Alignment.center,
          transform: _pressed
              ? Matrix4.translationValues(offset.dx, offset.dy, 0)
              : Matrix4.identity(),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
            border: Border.all(
              color: AssistjeDesign.ink,
              width: AssistjeDesign.stickerBorder,
            ),
            boxShadow: _pressed ? const [] : _light.shadow(StickerLift.button),
          ),
          child: Text(
            widget.label,
            style: const TextStyle(
              fontSize: 15,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: AssistjeDesign.ink,
            ),
          ),
        ),
      ),
    );
  }
}
