import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/widgets/sticker_icon_button.dart';
import '../../../../core/widgets/tap_area.dart';
import '../../../auth/presentation/widgets/door_board.dart';

// Aanmelden op de deur van het bord Inloggen (`door_board.dart`): dezelfde
// grond, het logo op de middenstip en één witte stickerkaart per stap, zoals
// meedoen. Zo wisselt de grond niet meer tussen inloggen, meedoen en
// aanmelden. Altijd licht, ook in het donkere thema.

/// Het lichte stickerontwerp, los van het thema: de deur is altijd licht.
const AssistjeDesign _light = AssistjeDesign(dark: false);

/// Een aanmeldscherm: [leading] linksboven (sluiten of terug), het logo op de
/// middenstip en [card] onderaan.
class SignupBoard extends StatelessWidget {
  const SignupBoard({required this.card, required this.leading, super.key});

  /// Een [DoorBoardCard] (of iets dat er een bouwt).
  final Widget card;
  final Widget leading;

  /// Het logo ligt op de middenstip, zoals bij de inlogcode en meedoen.
  static const double heroTop =
      DoorFieldPainter.centerY - DoorBoardHero.compactBadgeSize / 2;

  @override
  Widget build(BuildContext context) {
    return DoorBoardScaffold(
      leading: leading,
      hero: const DoorBoardHero(compact: true),
      heroTop: heroTop,
      card: card,
    );
  }
}

/// De knop linksboven: een kruis (sluiten) of met [back] een pijl terug.
class SignupBoardButton extends StatelessWidget {
  const SignupBoardButton({
    required this.tapKey,
    required this.label,
    required this.onTap,
    this.back = false,
    super.key,
  });

  final Key tapKey;
  final String label;
  final VoidCallback onTap;
  final bool back;

  @override
  Widget build(BuildContext context) {
    return StickerIconButton(
      tapKey: tapKey,
      label: label,
      haptic: false,
      onTap: onTap,
      icon: PhosphorIcon(
        back ? PhosphorIconsBold.caretLeft : PhosphorIconsBold.x,
        size: 20,
        color: AssistjeDesign.ink,
      ),
    );
  }
}

/// Delen onder elkaar met de ruimte van de kaart ertussen, voor een stap die
/// als één widget in de [DoorBoardCard] staat.
class SignupCardColumn extends StatelessWidget {
  const SignupCardColumn({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: DoorBoardCard.gap),
          children[i],
        ],
      ],
    );
  }
}

/// Een tikbare sticker die geen paneel is: dagknop, tijd, bron, kopieerregel.
/// Wit (of [color]), inkrand 1,5, de harde schaduw van [lift]; ingedrukt
/// schuift hij in zijn schaduw (regel 2). VoiceOver leest [label] (met
/// [value], [hint] en [selected]) als één knop.
class SignupSticker extends StatefulWidget {
  const SignupSticker({
    required this.label,
    required this.onTap,
    required this.child,
    this.value,
    this.hint,
    this.selected,
    this.color = Colors.white,
    this.lift = StickerLift.button,
    this.radius = 12,
    this.minHeight = 44,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    this.hitPadding = EdgeInsets.zero,
    super.key,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final String? value;
  final String? hint;
  final bool? selected;
  final Color color;
  final StickerLift lift;
  final double radius;
  final double minHeight;
  final EdgeInsetsGeometry padding;

  /// Tikvlak rond de sticker, zodat smalle knoppen toch 44 breed tikken.
  final EdgeInsetsGeometry hitPadding;

  @override
  State<SignupSticker> createState() => _SignupStickerState();
}

class _SignupStickerState extends State<SignupSticker> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final enabled = onTap != null;
    final pressed = _pressed && enabled;
    final offset = _light.pressedOffset(widget.lift);
    final face = AnimatedContainer(
      key: const Key('signup-sticker-face'),
      duration: const Duration(milliseconds: 90),
      constraints: BoxConstraints(minHeight: widget.minHeight),
      padding: widget.padding,
      transform: pressed
          ? Matrix4.translationValues(offset.dx, offset.dy, 0)
          : Matrix4.identity(),
      decoration: BoxDecoration(
        color: widget.color,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
        boxShadow: pressed ? null : _light.shadow(widget.lift),
      ),
      // Zo smal als de inhoud (een bron in een rij), of zo breed als de
      // ouder hem maakt (een dag, een tijd); de inhoud staat in het midden.
      child: Align(widthFactor: 1, child: widget.child),
    );
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      selected: widget.selected,
      label: widget.label,
      value: widget.value,
      hint: widget.hint,
      onTap: onTap,
      excludeSemantics: true,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: onTap,
        child: Padding(padding: widget.hitPadding, child: face),
      ),
    );
  }
}

/// Een vinkje met een zin erachter: een wit vakje met inkrand en schaduw,
/// aangevinkt veldgroen met een inkt-vink. De hele regel is het tikvlak
/// (minstens 44 hoog); ingedrukt schuift het vakje in zijn schaduw.
class SignupCheck extends StatefulWidget {
  const SignupCheck({
    required this.value,
    required this.label,
    required this.onChanged,
    super.key,
  });

  final bool value;
  final String label;

  /// `null` zet de regel uit.
  final ValueChanged<bool>? onChanged;

  static const double boxSize = 26;

  @override
  State<SignupCheck> createState() => _SignupCheckState();
}

class _SignupCheckState extends State<SignupCheck> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final onChanged = widget.onChanged;
    final enabled = onChanged != null;
    final pressed = _pressed && enabled;
    final offset = _light.pressedOffset(StickerLift.dot);
    void toggle() => onChanged?.call(!widget.value);
    final box = AnimatedContainer(
      key: const Key('signup-check-box'),
      duration: const Duration(milliseconds: 90),
      width: SignupCheck.boxSize,
      height: SignupCheck.boxSize,
      alignment: Alignment.center,
      transform: pressed
          ? Matrix4.translationValues(offset.dx, offset.dy, 0)
          : Matrix4.identity(),
      decoration: BoxDecoration(
        color: widget.value ? AssistjeDesign.grass : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
        boxShadow: pressed ? null : _light.shadow(StickerLift.dot),
      ),
      child: widget.value
          ? const Icon(
              PhosphorIconsBold.check,
              size: 16,
              color: AssistjeDesign.ink,
            )
          : null,
    );
    return Semantics(
      container: true,
      checked: widget.value,
      enabled: enabled,
      label: widget.label,
      onTap: enabled ? toggle : null,
      excludeSemantics: true,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: enabled ? toggle : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Opacity(
              opacity: enabled ? 1 : 0.55,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  box,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      // De eerste regel staat midden naast het vakje.
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        widget.label,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                          color: AssistjeDesign.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
