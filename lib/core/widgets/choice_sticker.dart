import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import 'daylight.dart';
import 'tap_area.dart';

/// Een keuze als sticker: wit of [fill] met een inkrand van 1,5 en de harde
/// schaduw van [lift]. Regel 2 van het stickervel: wat je kunt aantikken ligt
/// op de grond. Ingedrukt schuift hij in zijn schaduw. Zonder [onTap] (vast)
/// informeert hij alleen: geen schaduw. Ook je keuze zelf ([chosen]) is plat,
/// zoals overal in de app; hij blijft wel te tikken.
///
/// De RSVP-pillen, de kandidaten van de stemming en de carpoolkeuzes van
/// het wedstrijddetail.
class EventChoiceSticker extends StatefulWidget {
  const EventChoiceSticker({
    super.key,
    required this.child,
    required this.onTap,
    this.fill,
    this.radius = AssistjeDesign.buttonRadius,
    this.padding = EdgeInsets.zero,
    this.constraints,
    this.alignment,
    this.lift = StickerLift.button,
    this.chosen = false,
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Is dit de huidige keuze uit de rij? Dan plat.
  final bool chosen;

  /// Standaard het vlak van het thema (wit).
  final Color? fill;
  final double radius;
  final EdgeInsetsGeometry padding;
  final BoxConstraints? constraints;
  final AlignmentGeometry? alignment;
  final StickerLift lift;

  @override
  State<EventChoiceSticker> createState() => _EventChoiceStickerState();
}

class _EventChoiceStickerState extends State<EventChoiceSticker> {
  bool _pressed = false;

  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  void didUpdateWidget(EventChoiceSticker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onTap == null || widget.chosen) _pressed = false;
  }

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);
    final tappable = widget.onTap != null && !widget.chosen;
    final pressed = _pressed && tappable;
    final offset = design.pressedOffset(widget.lift);
    final fill = widget.fill ?? design.chip;
    return TapArea(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: tappable ? (_) => _press(true) : null,
      onTapUp: tappable ? (_) => _press(false) : null,
      onTapCancel: tappable ? () => _press(false) : null,
      child: AnimatedContainer(
        key: const ValueKey('event-choice-face'),
        duration: Duration(milliseconds: pressed ? 90 : 160),
        curve: Curves.easeOut,
        transform: pressed
            ? Matrix4.translationValues(offset.dx, offset.dy, 0)
            : Matrix4.identity(),
        constraints: widget.constraints,
        alignment: widget.alignment,
        padding: widget.padding,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
          boxShadow: tappable && !pressed
              ? design.shadow(widget.lift)
              : const [],
        ),
        child: Daylight(
          enabled: AssistjeDesign.isSticker(fill),
          child: widget.child,
        ),
      ),
    );
  }
}
