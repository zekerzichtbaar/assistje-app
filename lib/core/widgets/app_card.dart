import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'daylight.dart';
import 'tap_ink.dart';

/// Een kaart als sticker (stickervel, regel 2): een inkrand van 1,5 en
/// ronding 18, zonder schaduw. Schaduw is voor knoppen ("wat een schaduw
/// heeft, druk je in"); alleen de wedstrijdkaart en de winterstop in de agenda
/// krijgen er een ([AppCard.shadow]), als hoofdmoment van het scherm. Een
/// kaart-in-een-kaart ([color] gezet) blijft plat en zonder rand; een sticker
/// in een andere kleur (jouw kaart in zon-geel) krijgt [tint].
///
/// Met [onTap] is de hele kaart tikbaar: hij krimpt bij indrukken een tikje.
/// Op iOS kleurt hij een tikje donkerder (geen ripple), op Android rimpelt
/// hij.
class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.tint,
    this.radius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  /// Overschrijft `surface` (bijv. `raised` voor een kaart in een kaart).
  final Color? color;

  /// De kleur van het stickervlak, bijv. `AssistjeDesign.sun` voor jouw kaart.
  /// Anders dan [color] houdt de kaart zijn inkrand.
  final Color? tint;

  /// Standaard de kaartronding van het thema: 18.
  final double? radius;

  /// Schaal terwijl de kaart ingedrukt is.
  static const double pressedScale = 0.98;

  /// De rand van een witte kaart: inkt. Voor kaarten die zichzelf tekenen
  /// (agenda-rijen, groepen); leg hem als `foregroundDecoration`, dan kost hij
  /// geen ruimte.
  static BoxBorder border(BuildContext context) {
    return Border.all(
      color: AssistjeDesign.ink,
      width: AssistjeDesign.stickerBorder,
    );
  }

  /// De schaduw onder een hoofdkaart (wedstrijd, winterstop); ingedrukt geen.
  /// Een gewone kaart heeft geen schaduw.
  static List<BoxShadow> shadow(BuildContext context, {bool pressed = false}) =>
      pressed ? const [] : AssistjeDesign.of(context).shadow(StickerLift.card);

  /// Hoe ver een ingedrukte hoofdkaart in zijn schaduw schuift.
  static Matrix4 pressedTransform(
    BuildContext context, {
    required bool pressed,
  }) {
    final offset = AssistjeDesign.of(context).pressedOffset(StickerLift.card);
    return pressed
        ? Matrix4.translationValues(offset.dx, offset.dy, 0)
        : Matrix4.identity();
  }

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  void didUpdateWidget(AppCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onTap == null) _pressed = false;
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);

    final sticker = widget.color == null;
    final radius = BorderRadius.circular(
      widget.radius ?? AssistjeDesign.cardRadius,
    );
    final shape = RoundedRectangleBorder(
      borderRadius: radius,
      side: sticker
          ? const BorderSide(
              color: AssistjeDesign.ink,
              width: AssistjeDesign.stickerBorder,
            )
          : BorderSide(color: t.surfaceHairline),
    );
    final platform = Theme.of(context).platform;
    final cupertino =
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;

    final fill = widget.color ?? widget.tint ?? t.surface;
    final content = Daylight(
      enabled: AssistjeDesign.isSticker(fill),
      child: widget.child,
    );
    final card = Material(
      color: fill,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: widget.onTap == null
          ? Padding(padding: widget.padding, child: content)
          : TapInk(
              onTap: widget.onTap,
              onHighlightChanged: _setPressed,
              // iOS heeft geen ripple: een korte, zachte verdonkering zoals
              // een ingedrukte lijstcel.
              highlightColor: cupertino ? t.ink.withValues(alpha: 0.05) : null,
              child: Padding(padding: widget.padding, child: content),
            ),
    );
    final duration = Duration(milliseconds: _pressed ? 90 : 160);
    return AnimatedScale(
      scale: _pressed ? AppCard.pressedScale : 1,
      duration: duration,
      curve: Curves.easeOut,
      child: card,
    );
  }
}
