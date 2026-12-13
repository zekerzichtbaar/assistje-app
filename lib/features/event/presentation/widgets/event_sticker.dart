import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/sticker_progress_bar.dart';
import '../../../agenda/data/models/agenda_models.dart';

/// De stickertaal van de eventpagina, zodat elke sectie
/// dezelfde labels, balken en tinten gebruikt als de agenda en het veld.

/// De inkt van een sticker: zwart, in het donker een zachte lichte lijn.
Color eventStickerInk(BuildContext context) => AssistjeDesign.of(context).dark
    ? Colors.white.withValues(alpha: 0.7)
    : AssistjeDesign.ink;

/// De balkkleur per antwoord, dezelfde als het balkje onder "N aanwezig" in
/// de agenda ([B4RespondedLine]).
Color eventStickerBarColor(AttendanceStatus status) => switch (status) {
  AttendanceStatus.present => const Color(0xFF1FBF75),
  AttendanceStatus.absent => const Color(0xFFFF6B5E),
  AttendanceStatus.nonplay => const Color(0xFF4CC9DC),
  AttendanceStatus.pending => const Color(0x00000000),
};

/// De lichte tint per antwoord, zoals een gekozen RSVP-rondje in de agenda.
Color eventStickerTint(BuildContext context, AttendanceStatus status) {
  final dark = AssistjeDesign.of(context).dark;
  return switch (status) {
    AttendanceStatus.present =>
      dark ? const Color(0xFF143D2A) : AssistjeDesign.chosenPresent,
    AttendanceStatus.absent =>
      dark ? const Color(0xFF42191A) : AssistjeDesign.chosenAbsent,
    AttendanceStatus.nonplay =>
      dark ? const Color(0xFF123A40) : AssistjeDesign.chosenWatching,
    AttendanceStatus.pending => AssistjeTokens.of(context).sunken,
  };
}

/// De tekstkleur bij [eventStickerTint] (haalt AA op de tint).
Color eventStickerTintInk(BuildContext context, AttendanceStatus status) {
  final dark = AssistjeDesign.of(context).dark;
  return switch (status) {
    AttendanceStatus.present =>
      dark ? const Color(0xFF7EE3A8) : AssistjeDesign.gainInk,
    AttendanceStatus.absent =>
      dark ? const Color(0xFFFF9D94) : AssistjeDesign.owedInk,
    AttendanceStatus.nonplay =>
      dark ? const Color(0xFF7FE3F0) : const Color(0xFF0A4F57),
    AttendanceStatus.pending => AssistjeTokens.of(context).inkSoft,
  };
}

/// Een label als sticker: wit (of [background]) met een inkrand en smalle
/// hoofdletters, zoals het WINTERSTOP-pilletje en de naamlabels op het veld.
class EventStickerTag extends StatelessWidget {
  const EventStickerTag({
    super.key,
    required this.label,
    this.leading,
    this.background,
    this.foreground,
    this.small = false,
  });

  final String label;
  final Widget? leading;
  final Color? background;
  final Color? foreground;

  /// Klein: binnen een rij naast een naam (keeper, gast).
  final bool small;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final fg = foreground ?? (dark ? t.ink : AssistjeDesign.ink);
    final size = small ? 10.0 : 12.0;
    return Container(
      padding: EdgeInsets.fromLTRB(
        leading == null ? (small ? 6 : 10) : 7,
        small ? 2 : 4,
        small ? 6 : 10,
        small ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: background ?? (dark ? t.surface : Colors.white),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: eventStickerInk(context),
          width: small ? 1.2 : 1.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading case final leading?) ...[
            leading,
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DesignType.cond(
                fontSize: size,
                color: fg,
                height: 1.15,
                letterSpacing: size * 0.06,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Een balk als sticker: een inkrand om aaneengesloten vlakken, zoals het
/// statusbalkje in de agenda. [parts] is (aantal, kleur); wat niet gevuld
/// is blijft de lichte ondergrond.
class EventStickerBar extends StatelessWidget {
  const EventStickerBar({
    super.key,
    required this.parts,
    this.total,
    this.height = 12,
  });

  final List<(int, Color)> parts;

  /// Waar de balk vol is; zonder: de som van [parts].
  final int? total;
  final double height;

  @override
  Widget build(BuildContext context) {
    final filled = parts.fold<int>(0, (sum, p) => sum + p.$1);
    final whole = total ?? filled;
    return StickerBar(
      height: height,
      parts: [
        if (whole > 0)
          for (final p in parts) (p.$1 / whole, p.$2),
      ],
    );
  }
}

/// Een stip met inkrand, voor in een legenda.
class EventStickerDot extends StatelessWidget {
  const EventStickerDot({super.key, required this.color, this.size = 10});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: eventStickerInk(context), width: 1.2),
    ),
  );
}

/// Een keuze als sticker (licht): wit of [fill] met een inkrand van 1,5 en
/// de harde schaduw van [lift]. Regel 2 van het stickervel: wat je kunt
/// aantikken ligt op de grond. Ingedrukt schuift hij in zijn schaduw.
/// Zonder [onTap] (vast) informeert hij alleen: geen schaduw. Ook je keuze
/// zelf ([chosen]) is plat, zoals overal in de app; hij blijft wel te tikken.
///
/// De RSVP-pillen, de kandidaten van de stemming en de carpoolkeuzes van
/// het wedstrijddetail; in het donker tekenen die hun oude vorm zelf.
class EventChoiceSticker extends StatefulWidget {
  const EventChoiceSticker({
    super.key,
    required this.child,
    required this.onTap,
    this.fill = Colors.white,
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
  final Color fill;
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
    return GestureDetector(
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
          color: widget.fill,
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
          boxShadow: tappable && !pressed
              ? design.shadow(widget.lift)
              : const [],
        ),
        child: widget.child,
      ),
    );
  }
}
