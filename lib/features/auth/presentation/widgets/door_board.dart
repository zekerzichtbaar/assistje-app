import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/theme_providers.dart';
import '../../../../core/widgets/app_spinner.dart';
import '../../../../core/widgets/presenter.dart';

// De deur volgens het bord Inloggen (`ontwerp/Inloggen.dc.html`): een veld
// met middenlijn en middencirkel, het logo met de merknaam eronder en één
// witte stickerkaart onderaan, waarin Daan je er als avatar doorheen loodst.
// Voor inloggen (beide stappen) en de laadfout bij het opstarten. Meedoen, voorwaarden, geen-team, aanmelden en de intro's
// bouwen hierop voort (`DoorBoardScaffold`, of alleen `DoorBoardGround`).
//
// Altijd licht, ook in het donkere thema: alles staat in `AppTheme.light`.

/// Kleuren van het bord die de app verder niet kent.
abstract final class DoorBoardColors {
  /// De tweede maaibaan (`#55eb9c`), om en om met het veldgroen.
  static const Color stripe = Color(0xFF55EB9C);

  /// De lijnen van het veld: wit op 70 %.
  static const Color fieldLine = Color(0xB3FFFFFF);

  /// Lopende tekst in de kaart (`inkSoft`).
  static const Color inkSoft = Color(0xFF2A332C);

  /// Placeholder in een veld (`muted`).
  static const Color muted = Color(0xFF4A544C);

  /// De crème-witte invoer van de app (`raised`).
  static const Color input = Color(0xFFFFFDF4);
}

/// Het lichte stickerontwerp, los van het thema: de deur is altijd licht.
const AssistjeDesign _light = AssistjeDesign(dark: false);

/// Status- en navigatiebalk op het veldgroen: donkere iconen.
const SystemUiOverlayStyle _systemBars = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarDividerColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.dark,
  systemNavigationBarContrastEnforced: true,
);

/// De grond van de deur: veldgroen met banen van 48, de middenlijn en de
/// middencirkel. Vast aan het scherm; [child] ligt erop.
class DoorBoardGround extends ConsumerWidget {
  const DoorBoardGround({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Theme(
      data: AppTheme.light(ref.watch(teamColorProvider)),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _systemBars,
        child: Scaffold(
          backgroundColor: AssistjeDesign.grass,
          body: Stack(
            fit: StackFit.expand,
            children: [
              const Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    key: Key('door-ground'),
                    painter: DoorFieldPainter(),
                  ),
                ),
              ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// Het veld van het bord: banen van [band] breed (`#61f6a9` / `#55eb9c`) en
/// een witte middenlijn met middencirkel en middenstip op [centerY] van boven.
class DoorFieldPainter extends CustomPainter {
  const DoorFieldPainter();

  static const double band = 48;
  static const double centerY = 250;
  static const double circleRadius = 118;
  static const double spotRadius = 6;
  static const double lineWidth = 4;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AssistjeDesign.grass);
    final stripe = Paint()..color = DoorBoardColors.stripe;
    for (var x = band; x < size.width; x += band * 2) {
      canvas.drawRect(Rect.fromLTWH(x, 0, band, size.height), stripe);
    }
    final line = Paint()
      ..color = DoorBoardColors.fieldLine
      ..style = PaintingStyle.stroke
      ..strokeWidth = lineWidth;
    final center = Offset(size.width / 2, centerY);
    canvas
      ..drawLine(const Offset(0, centerY), Offset(size.width, centerY), line)
      ..drawCircle(center, circleRadius, line)
      ..drawCircle(
        center,
        spotRadius,
        Paint()..color = DoorBoardColors.fieldLine,
      );
  }

  @override
  bool shouldRepaint(DoorFieldPainter oldDelegate) => false;
}

/// Het scherm van het bord: [hero] bovenin ([heroTop] van de bovenkant van
/// het scherm), [card] onderaan (18 van de zijkanten, 44 van onder). Past
/// het niet, dan krimpt de held eerst; daarna scrolt het geheel. Met het
/// toetsenbord open verdwijnt de held en ligt de kaart (veld en knop) net
/// boven het toetsenbord.
class DoorBoardScaffold extends StatelessWidget {
  const DoorBoardScaffold({
    required this.card,
    this.hero,
    this.heroTop = boardHeroTop,
    this.leading,
    super.key,
  });

  final Widget card;
  final Widget? hero;

  /// Bovenkant van de held, gemeten vanaf de bovenkant van het scherm.
  final double heroTop;

  /// Optionele knop linksboven (bv. terug), vast boven de inhoud.
  final Widget? leading;

  /// Bovenkant van de held op het bord.
  static const double boardHeroTop = 96;
  static const double cardInset = 18;
  static const double cardBottom = 44;

  /// Hoe ver de held hooguit krimpt voordat het scherm gaat scrollen.
  static const double heroMinScale = 0.6;

  static const double _leadingTop = 8;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final leading = this.leading;
    final hero = this.hero;
    final leadingHeight = leading == null ? 0.0 : _leadingTop + 44;
    // Met het toetsenbord open telt elke pixel: dan 16 onder de kaart.
    final bottom = keyboard ? 16.0 : math.max(cardBottom, padding.bottom + 8);

    return DoorBoardGround(
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (leading != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  cardInset,
                  _leadingTop,
                  cardInset,
                  0,
                ),
                child: leading,
              ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  // Met het toetsenbord blijft de kaart (veld en knop)
                  // onderaan in beeld; zonder begint het scherm bovenaan.
                  reverse: keyboard,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _HeroSlot(
                              maxTop: math.max(
                                16,
                                heroTop - padding.top - leadingHeight,
                              ),
                              minTop: 16,
                              minGap: 24,
                              minScale: heroMinScale,
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 180),
                                child: keyboard || hero == null
                                    ? const SizedBox.shrink(
                                        key: ValueKey('door-hero-none'),
                                      )
                                    : KeyedSubtree(
                                        key: const ValueKey('door-hero'),
                                        child: hero,
                                      ),
                              ),
                            ),
                          ),
                          // Hooguit 460 breed, in het midden. Met padding en
                          // niet met een ConstrainedBox: die geeft de volle
                          // breedte door aan de intrinsieke maat, en dan
                          // meet IntrinsicHeight de tekst te breed (en dus te
                          // laag) en loopt een lange kaart over.
                          Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal:
                                  cardInset +
                                  math.max(0, constraints.maxWidth - 460) / 2,
                            ),
                            child: card,
                          ),
                          SizedBox(height: bottom),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// De held van het bord: het logo in een wit rondje (−4°), "Assistje" en de
/// tagline als gele pil (+2°). [compact]: alleen een kleiner rondje.
class DoorBoardHero extends StatelessWidget {
  const DoorBoardHero({this.tagline, this.compact = false, super.key});

  final String? tagline;
  final bool compact;

  /// De merknaam: geen vertaling.
  static const String brand = 'Assistje';

  /// De maat van het rondje zonder [compact] en met.
  static const double badgeSize = 136;
  static const double compactBadgeSize = 104;

  @override
  Widget build(BuildContext context) {
    final logo = _LogoBadge(size: compact ? compactBadgeSize : badgeSize);
    final tagline = this.tagline;
    if (compact) return logo;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        logo,
        // Gap 14 plus de 8 marge boven de kop.
        const SizedBox(height: 22),
        Semantics(
          header: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              brand,
              key: const Key('door-brand'),
              // Al 46: groeit niet verder mee met grote tekst.
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1),
              // De gewone letter van de app, zonder rand of schaduw.
              style: const TextStyle(
                fontSize: 46,
                height: 1,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.02 * 46,
                color: AssistjeDesign.ink,
              ),
            ),
          ),
        ),
        if (tagline != null) ...[const SizedBox(height: 14), _Tagline(tagline)],
      ],
    );
  }
}

/// Het logo (de mascotte) in een wit rondje met inkrand en kaartschaduw, 4°
/// naar links.
class _LogoBadge extends StatelessWidget {
  const _LogoBadge({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    // 66×84 in een rondje van 136; de tekening is 63×80.
    final scale = size / DoorBoardHero.badgeSize;
    return Transform.rotate(
      angle: -4 * math.pi / 180,
      child: Container(
        key: const Key('door-logo'),
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
          boxShadow: _light.shadow(StickerLift.card),
        ),
        child: ExcludeSemantics(
          child: SvgPicture.asset(
            Presenter.assistje.asset,
            width: (66 * scale).roundToDouble(),
            height: (84 * scale).roundToDouble(),
          ),
        ),
      ),
    );
  }
}

/// De tagline als zon-gele pil, 2° naar rechts.
class _Tagline extends StatelessWidget {
  const _Tagline(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: 2 * math.pi / 180,
      child: Container(
        key: const Key('door-tagline'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: AssistjeDesign.sun,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
        ),
        child: Text(
          text.toUpperCase(),
          semanticsLabel: text,
          textAlign: TextAlign.center,
          style: DesignType.cond(
            fontSize: 14,
            color: AssistjeDesign.ink,
            letterSpacing: 14 * 0.06,
          ),
        ),
      ),
    );
  }
}

/// De witte kaart van het bord: inkrand, ronding 24, kaartschaduw, 14 tussen
/// de [children].
class DoorBoardCard extends StatelessWidget {
  const DoorBoardCard({required this.children, super.key});

  final List<Widget> children;

  static const double radius = 24;
  static const double gap = 14;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('door-card'),
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
        boxShadow: _light.shadow(StickerLift.card),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: gap),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Kop (Archivo Black 24) met optioneel een uitleg eronder.
class DoorBoardHeading extends StatelessWidget {
  const DoorBoardHeading({required this.title, this.text, super.key});

  final String title;
  final String? text;

  @override
  Widget build(BuildContext context) {
    final text = this.text;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: DesignType.wide(
              fontSize: 24,
              height: 1.15,
              color: AssistjeDesign.ink,
            ),
          ),
        ),
        if (text != null) ...[
          const SizedBox(height: 4),
          Text(
            text,
            style: const TextStyle(
              fontSize: 15,
              height: 1.45,
              color: DoorBoardColors.inkSoft,
            ),
          ),
        ],
      ],
    );
  }
}

/// Een invoerveld met het label (cond 13) erboven. VoiceOver leest het label
/// bij het veld.
class DoorBoardField extends StatelessWidget {
  const DoorBoardField({required this.label, required this.field, super.key});

  final String label;
  final Widget field;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label.toUpperCase(),
            semanticsLabel: label,
            style: DesignType.cond(
              fontSize: 13,
              color: AssistjeDesign.ink,
              letterSpacing: 13 * 0.06,
            ),
          ),
          const SizedBox(height: 6),
          field,
        ],
      ),
    );
  }
}

/// De tekststijl in een veld: Figtree 17 in inkt.
const TextStyle doorBoardInputStyle = TextStyle(
  fontSize: 17,
  color: AssistjeDesign.ink,
);

/// Het veld van het bord: crème `#fffdf4`, inkrand 1,5, ronding 14,
/// minstens 52 hoog. Met focus een dikkere inkrand.
InputDecoration doorBoardInputDecoration({String? hint, TextStyle? hintStyle}) {
  const radius = BorderRadius.all(Radius.circular(AssistjeDesign.buttonRadius));
  const border = OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide(
      color: AssistjeDesign.ink,
      width: AssistjeDesign.stickerBorder,
    ),
  );
  const focused = OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide(color: AssistjeDesign.ink, width: 2.5),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle:
        hintStyle ??
        const TextStyle(fontSize: 17, color: DoorBoardColors.muted),
    filled: true,
    fillColor: DoorBoardColors.input,
    constraints: const BoxConstraints(minHeight: 52),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: border,
    enabledBorder: border,
    disabledBorder: border,
    focusedBorder: focused,
    errorBorder: border,
    focusedErrorBorder: focused,
    counterText: '',
  );
}

/// De hoofdknop van het bord: inkt met veldgroene letters en een pijl,
/// knopschaduw; ingedrukt schuift hij in zijn schaduw. [busy]: een spinner
/// in veldgroen.
class DoorBoardButton extends StatefulWidget {
  const DoorBoardButton({
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.icon = PhosphorIconsBold.arrowRight,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  /// Achter de tekst; `null` = geen icoon.
  final IconData? icon;

  static const double height = 54;

  @override
  State<DoorBoardButton> createState() => _DoorBoardButtonState();
}

class _DoorBoardButtonState extends State<DoorBoardButton> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final onPressed = widget.onPressed;
    final enabled = onPressed != null && !widget.busy;
    final pressed = _pressed && enabled;
    final offset = _light.pressedOffset(StickerLift.button);
    final icon = widget.icon;

    final face = AnimatedContainer(
      key: const Key('door-button-face'),
      duration: const Duration(milliseconds: 90),
      constraints: const BoxConstraints(minHeight: DoorBoardButton.height),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      alignment: Alignment.center,
      transform: pressed
          ? Matrix4.translationValues(offset.dx, offset.dy, 0)
          : Matrix4.identity(),
      decoration: BoxDecoration(
        color: AssistjeDesign.ink,
        borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
        boxShadow: pressed ? const [] : _light.shadow(StickerLift.button),
      ),
      child: widget.busy
          ? const AppSpinner(
              size: 22,
              strokeWidth: 2.5,
              color: AssistjeDesign.grass,
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 17,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: AssistjeDesign.grass,
                    ),
                  ),
                ),
                if (icon != null) ...[
                  const SizedBox(width: 8),
                  Icon(icon, size: 18, color: AssistjeDesign.grass),
                ],
              ],
            ),
    );

    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: widget.label,
      onTap: enabled ? onPressed : null,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: enabled ? onPressed : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: onPressed == null ? 0.6 : 1,
          child: face,
        ),
      ),
    );
  }
}

/// Een onderstreepte tekstlink van het bord (Figtree 700 15, streep 2 dik,
/// 4 onder de basislijn), gecentreerd, met een tikvlak van minstens 44.
class DoorBoardLink extends StatelessWidget {
  const DoorBoardLink({
    required this.label,
    required this.onPressed,
    this.centered = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;

  /// `false`: zo breed als de tekst, om naast een andere link te staan
  /// (in een [Wrap]).
  final bool centered;

  static const TextStyle _style = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AssistjeDesign.ink,
  );

  @override
  Widget build(BuildContext context) {
    final onPressed = this.onPressed;
    final enabled = onPressed != null;
    final link = Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: label,
      onTap: onPressed,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Center(
              widthFactor: 1,
              child: Opacity(
                opacity: enabled ? 1 : 0.45,
                child: _UnderlinedText(label, style: _style),
              ),
            ),
          ),
        ),
      ),
    );
    return centered ? Center(child: link) : link;
  }
}

/// Tekst met een eigen onderstreping: Flutter kent geen
/// `text-underline-offset`, dus de streep wordt per regel zelf getekend.
class _UnderlinedText extends StatelessWidget {
  const _UnderlinedText(this.text, {required this.style});

  final String text;
  final TextStyle style;

  static const double thickness = 2;
  static const double offset = 4;

  @override
  Widget build(BuildContext context) {
    final effective = DefaultTextStyle.of(context).style.merge(style);
    final scaler = MediaQuery.textScalerOf(context);
    return CustomPaint(
      foregroundPainter: _UnderlinePainter(
        text: text,
        style: effective,
        textScaler: scaler,
        textDirection: Directionality.of(context),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: effective,
        textScaler: scaler,
      ),
    );
  }
}

class _UnderlinePainter extends CustomPainter {
  const _UnderlinePainter({
    required this.text,
    required this.style,
    required this.textScaler,
    required this.textDirection,
  });

  final String text;
  final TextStyle style;
  final TextScaler textScaler;
  final TextDirection textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: TextAlign.center,
      textDirection: textDirection,
      textScaler: textScaler,
    )..layout(maxWidth: size.width);
    final paint = Paint()..color = style.color ?? AssistjeDesign.ink;
    for (final line in painter.computeLineMetrics()) {
      canvas.drawRect(
        Rect.fromLTWH(
          line.left,
          line.baseline + _UnderlinedText.offset,
          line.width,
          _UnderlinedText.thickness,
        ),
        paint,
      );
    }
    painter.dispose();
  }

  @override
  bool shouldRepaint(_UnderlinePainter oldDelegate) =>
      oldDelegate.text != text ||
      oldDelegate.style != style ||
      oldDelegate.textScaler != textScaler ||
      oldDelegate.textDirection != textDirection;
}

/// Daan praat (regel 6): zijn gezichtje met een ballon ernaast, voor uitleg
/// en fouten in de kaart. Alleen informerend, dus zonder schaduw. Een fout
/// staat in rode letters (nooit een rood vlak) en wordt voorgelezen.
class DoorBoardNote extends StatelessWidget {
  const DoorBoardNote({required this.text, this.error = false, super.key});

  final String text;
  final bool error;

  /// De ballon wijst met de hoek linksboven naar Daan.
  static const BorderRadius radius = BorderRadius.only(
    topLeft: Radius.circular(4),
    topRight: Radius.circular(16),
    bottomLeft: Radius.circular(16),
    bottomRight: Radius.circular(16),
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: error,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ExcludeSemantics(child: PresenterFace(size: 32)),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              key: const Key('door-note-bubble'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: DoorBoardColors.input,
                borderRadius: radius,
                border: Border.all(
                  color: AssistjeDesign.ink,
                  width: AssistjeDesign.stickerBorder,
                ),
              ),
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  fontWeight: error ? FontWeight.w600 : FontWeight.w500,
                  color: error ? AssistjeDesign.dangerText : AssistjeDesign.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Zet de held zo hoog als het bord wil ([maxTop]), maar schuift hem omhoog
/// (tot [minTop]) en laat hem krimpen (tot [minScale]) als de kaart eronder
/// anders niet past. Daaronder blijft minstens [minGap] vrij.
class _HeroSlot extends SingleChildRenderObjectWidget {
  const _HeroSlot({
    required this.maxTop,
    required this.minTop,
    required this.minGap,
    required this.minScale,
    super.child,
  });

  final double maxTop;
  final double minTop;
  final double minGap;
  final double minScale;

  @override
  _RenderHeroSlot createRenderObject(BuildContext context) => _RenderHeroSlot(
    maxTop: maxTop,
    minTop: minTop,
    minGap: minGap,
    minScale: minScale,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderHeroSlot renderObject) {
    renderObject
      ..maxTop = maxTop
      ..minTop = minTop
      ..minGap = minGap
      ..minScale = minScale;
  }
}

class _RenderHeroSlot extends RenderShiftedBox {
  _RenderHeroSlot({
    required double maxTop,
    required double minTop,
    required double minGap,
    required double minScale,
  }) : _maxTop = maxTop,
       _minTop = minTop,
       _minGap = minGap,
       _minScale = minScale,
       super(null);

  double _maxTop;
  set maxTop(double value) {
    if (value == _maxTop) return;
    _maxTop = value;
    markNeedsLayout();
  }

  double _minTop;
  set minTop(double value) {
    if (value == _minTop) return;
    _minTop = value;
    markNeedsLayout();
  }

  double _minGap;
  set minGap(double value) {
    if (value == _minGap) return;
    _minGap = value;
    markNeedsLayout();
  }

  double _minScale;
  set minScale(double value) {
    if (value == _minScale) return;
    _minScale = value;
    markNeedsLayout();
  }

  /// De schaal waarop de held nu getekend wordt.
  double _scale = 1;

  double get _fixed => _minTop + _minGap;

  @override
  double computeMinIntrinsicHeight(double width) =>
      _fixed + (child?.getMinIntrinsicHeight(width) ?? 0) * _minScale;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _fixed + (child?.getMaxIntrinsicHeight(width) ?? 0) * _minScale;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final natural =
        child?.getDryLayout(BoxConstraints(maxWidth: constraints.maxWidth)) ??
        Size.zero;
    return constraints.constrain(
      Size(constraints.maxWidth, _fixed + natural.height * _minScale),
    );
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      _scale = 1;
      size = constraints.constrain(Size(constraints.maxWidth, _fixed));
      return;
    }
    child.layout(
      BoxConstraints(maxWidth: constraints.maxWidth),
      parentUsesSize: true,
    );
    final natural = child.size;
    size = constraints.constrain(
      Size(constraints.maxWidth, _fixed + natural.height * _minScale),
    );
    final room = size.height - _fixed;
    _scale = natural.height <= 0
        ? 1
        : (room / natural.height).clamp(_minScale, 1.0);
    final height = natural.height * _scale;
    final width = natural.width * _scale;
    final top = (size.height - height - _minGap)
        .clamp(_minTop, math.max(_minTop, _maxTop))
        .toDouble();
    (child.parentData! as BoxParentData).offset = Offset(
      (size.width - width) / 2,
      top,
    );
  }

  Matrix4 _childTransform() {
    final offset = (child!.parentData! as BoxParentData).offset;
    return Matrix4.translationValues(offset.dx, offset.dy, 0)
      ..scaleByDouble(_scale, _scale, 1, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final childOffset = offset + (child.parentData! as BoxParentData).offset;
    if (_scale == 1) {
      layer = null;
      context.paintChild(child, childOffset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      childOffset,
      Matrix4.diagonal3Values(_scale, _scale, 1),
      (context, offset) => context.paintChild(child, offset),
      oldLayer: layer as TransformLayer?,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.multiply(_childTransform());
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    return result.addWithPaintTransform(
      transform: _childTransform(),
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    );
  }
}
