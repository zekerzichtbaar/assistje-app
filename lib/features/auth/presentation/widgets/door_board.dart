import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/theme_providers.dart';
import '../../../../core/widgets/app_spinner.dart';
import '../../../../core/widgets/presenter.dart';
import '../../../../core/widgets/tap_area.dart';
import 'edge_swipe_back.dart';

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
  static const Color stripe = AssistjeDesign.grassStripe;

  /// De lijnen van het veld: wit op 70 %.
  static const Color fieldLine = Color(0xB3FFFFFF);

  /// Lopende tekst in de kaart (`inkSoft`).
  static const Color inkSoft = Color(0xFF2A332C);

  /// Placeholder in een veld (`muted`).
  static const Color muted = Color(0xFF4A544C);

  /// De warm-witte invoer van de app (`raised`).
  static const Color input = Color(0xFFFFFEFA);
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
/// toetsenbord open verdwijnt de held en schuift het actieve veld in beeld.
/// Een kaart met een andere key is een nieuwe stap: die begint bovenaan.
class DoorBoardScaffold extends StatefulWidget {
  const DoorBoardScaffold({
    required this.card,
    this.hero,
    this.heroTop = boardHeroTop,
    this.leading,
    this.onBack,
    super.key,
  });

  final Widget card;
  final DoorBoardHero? hero;

  /// Bovenkant van de held, gemeten vanaf de bovenkant van het scherm.
  final double heroTop;

  /// Optionele knop linksboven (bv. terug), vast boven de inhoud.
  final Widget? leading;

  /// Back for a screen with nothing below it on the stack: the system back
  /// button (otherwise Android closes the app) and the iOS edge swipe.
  final VoidCallback? onBack;

  /// Bovenkant van de held op het bord: het grote rondje op de middenstip.
  static const double boardHeroTop =
      DoorFieldPainter.centerY - DoorBoardHero.badgeSize / 2;
  static const double cardInset = 18;
  static const double cardBottom = 44;

  /// Hoe ver de held hooguit krimpt voordat het scherm gaat scrollen.
  static const double heroMinScale = 0.6;

  static const double _leadingTop = 8;

  @override
  State<DoorBoardScaffold> createState() => _DoorBoardScaffoldState();
}

class _DoorBoardScaffoldState extends State<DoorBoardScaffold> {
  final _scroll = ScrollController();
  bool _keyboard = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (keyboard == _keyboard) return;
    _keyboard = keyboard;
    if (!_scroll.hasClients) return;
    // The hero above the card leaves or returns: move along, so the card
    // stays where it is instead of jumping. Layout clamps to the end.
    final position = _scroll.position;
    if (position.pixels <= 0) return;
    // A page that scrolls shows the hero at its smallest size.
    final hero = (widget.hero?.size ?? 0) * DoorBoardScaffold.heroMinScale;
    position.correctBy(math.max(-position.pixels, keyboard ? -hero : hero));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const cardInset = DoorBoardScaffold.cardInset;
    const leadingTop = DoorBoardScaffold._leadingTop;
    final padding = MediaQuery.paddingOf(context);
    final keyboard = _keyboard;
    final card = widget.card;
    final leading = widget.leading;
    final hero = widget.hero;
    final leadingHeight = leading == null ? 0.0 : leadingTop + 44;
    // Met het toetsenbord open telt elke pixel: dan 16 onder de kaart.
    final bottom = keyboard
        ? 16.0
        : math.max(DoorBoardScaffold.cardBottom, padding.bottom + 8);

    final body = GestureDetector(
      // Naast een veld tikken sluit het toetsenbord; knoppen en velden winnen
      // hun eigen tik. Geen knop voor VoiceOver: het is de grond.
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (leading != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  cardInset,
                  leadingTop,
                  cardInset,
                  0,
                ),
                child: leading,
              ),
            Expanded(
              child: _TopFade(
                child: LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    clipBehavior: Clip.none,
                    // A new step must not inherit the previous step's offset.
                    key: ValueKey(card.key),
                    controller: _scroll,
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
                                  widget.heroTop - padding.top - leadingHeight,
                                ),
                                minTop: 16,
                                minGap: 24,
                                minScale: DoorBoardScaffold.heroMinScale,
                                child: keyboard ? null : hero,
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
            ),
          ],
        ),
      ),
    );
    final onBack = widget.onBack;
    return DoorBoardGround(
      child: onBack == null
          ? body
          : PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop) onBack();
              },
              child: EdgeSwipeBack(enabled: true, onBack: onBack, child: body),
            ),
    );
  }
}

/// The scrolling card fades into the grass at the top, and is not cut off at
/// the bottom: there the keyboard slides over it (cutting it at the keyboard's
/// target left a strip of grass during the slide).
class _TopFade extends StatelessWidget {
  const _TopFade({required this.child});

  final Widget child;

  static const double _height = 16;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      clipper: const _TopClipper(),
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          child,
          // A strip of the same grass: the stripes only depend on the width.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: _height,
            child: IgnorePointer(
              child: ClipRect(
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white, Color(0x00FFFFFF)],
                  ).createShader(rect),
                  child: const CustomPaint(painter: DoorFieldPainter()),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopClipper extends CustomClipper<Rect> {
  const _TopClipper();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, 0, size.width, size.height + 2000);

  @override
  bool shouldReclip(_TopClipper oldClipper) => false;
}

/// De held van het bord: het logo in een wit rondje (−4°), op de middenstip.
/// Bewust zonder merknaam en tagline eronder: rustiger, en het logo zegt het
/// al. [compact]: een kleiner rondje, voor de schermen met een terugknop.
class DoorBoardHero extends StatelessWidget {
  const DoorBoardHero({this.compact = false, super.key});

  final bool compact;

  /// De merknaam: geen vertaling. Voorgelezen bij het logo.
  static const String brand = 'Assistje';

  /// De maat van het rondje zonder [compact] en met.
  static const double badgeSize = 136;
  static const double compactBadgeSize = 104;

  double get size => compact ? compactBadgeSize : badgeSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: !compact,
      label: brand,
      image: true,
      child: _LogoBadge(size: size),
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
          container: true,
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

/// Ruimte onder de cursor voor de knop onder het veld, zodat die boven het
/// toetsenbord blijft. Groeit mee met de letters van de knop (17); [AppTextScaler]
/// stopt bij het dubbele, dus het veld zelf past er altijd nog bij.
double doorBoardButtonRoom(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(17) / 17 * 100;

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

/// De hoofdknop van het bord, als de knop op de site ("Maak je team aan"):
/// een zon-gele pil met inkrand en Archivo Black, de knopschaduw recht
/// eronder; ingedrukt zakt hij in zijn schaduw. [busy]: een spinner in inkt.
class DoorBoardButton extends StatefulWidget {
  const DoorBoardButton({
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.icon,
    this.secondary = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  /// Wit in plaats van zon-geel: een tweede actie onder de hoofdknop.
  final bool secondary;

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
        color: widget.secondary ? Colors.white : AssistjeDesign.sun,
        borderRadius: BorderRadius.circular(DoorBoardButton.height / 2),
        border: Border.all(color: AssistjeDesign.ink, width: 2),
        boxShadow: pressed ? const [] : _light.shadow(StickerLift.button),
      ),
      child: widget.busy
          ? const AppSpinner(
              size: 22,
              strokeWidth: 2.5,
              color: AssistjeDesign.ink,
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    style: DesignType.wide(
                      fontSize: 17,
                      height: 1.2,
                      color: AssistjeDesign.ink,
                    ),
                  ),
                ),
                if (icon != null) ...[
                  const SizedBox(width: 8),
                  Icon(icon, size: 18, color: AssistjeDesign.ink),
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
      child: TapArea(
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
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;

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
      child: TapArea(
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
    return Center(child: link);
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
