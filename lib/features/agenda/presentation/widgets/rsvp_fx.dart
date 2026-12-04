import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_tokens.dart';

/*
 * De animatie van een antwoord, overal hetzelfde: in de agenda, op de
 * wedstrijdpagina en bij de trainer die voor iemand invult. 1-op-1 met
 * vogels3 `resources/js/Components/Agenda/RsvpFx.tsx` en de keyframes in
 * `tailwind.config.js` (`rsvp-pop`, `rsvp-burst`, `rsvp-draw`, `rsvp-blink`).
 *
 * - Aanwezig: de knop ploft (even kleiner, dan groter, dan normaal) en er
 *   spatten streepjes uit in clubkleur, groen en geel; het vinkje tekent
 *   zichzelf.
 * - Afwezig en kijken: alleen de plof (kijken knippert met zijn oog). Een
 *   afmelding vieren we niet.
 *
 * Alleen na een tik, nooit bij het laden: anders ploft een hele lijst
 * tegelijk. Met "minder beweging" aan is er niets te zien.
 */

/// `cubic-bezier(0.34, 1.56, 0.64, 1)`: de plof en de count-bump.
const Curve rsvpSpring = Cubic(0.34, 1.56, 0.64, 1);

/// Houdt bij welke knop net gekozen is (`useRsvpFx`); [n] telt elke tik, zodat
/// dezelfde knop bij een tweede tik opnieuw afspeelt.
class RsvpFxState {
  String? _key;
  int _n = 0;

  /// Speel de animatie op [key] af.
  void play(String key) {
    _key = key;
    _n++;
  }

  /// Speelt de animatie op deze knop?
  bool playing(String key) => _key == key;

  /// Wissel-sleutel: verandert bij elke tik, zodat de animatie herstart.
  int get n => _n;
}

/// De plof (`rsvp-pop`): 1 → 0.86 → 1.14 → 1 in 0,42 s. Met [playing] uit, of
/// met minder beweging, gewoon [child].
class RsvpPop extends StatelessWidget {
  const RsvpPop({
    super.key,
    required this.playing,
    required this.playKey,
    required this.child,
  });

  final bool playing;

  /// Verandert bij elke tik; een nieuwe waarde speelt de plof opnieuw af.
  final int playKey;
  final Widget child;

  /// De keyframes van `rsvp-pop` op voortgang [v] (0..1).
  static double scaleAt(double v) {
    if (v < 0.25) return 1 - 0.14 * (v / 0.25);
    if (v < 0.65) return 0.86 + 0.28 * ((v - 0.25) / 0.4);
    return 1.14 - 0.14 * ((v - 0.65) / 0.35);
  }

  @override
  Widget build(BuildContext context) {
    if (!playing || MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey('rsvp-pop-$playKey'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      builder: (context, v, child) =>
          Transform.scale(scale: scaleAt(v), child: child),
      child: child,
    );
  }
}

/// De streepjes rond een knop (`RsvpBurst`): acht korte lijnen die naar buiten
/// spatten en verdwijnen. Rekt mee met de vorm eronder (rondje of pil); de
/// lijndikte blijft gelijk. Leg hem met [RsvpBurstHost] om de knop.
class RsvpBurst extends StatelessWidget {
  const RsvpBurst({super.key});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox.shrink();
    final primary = AssistjeTokens.of(context).primary;
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 550),
        curve: const Cubic(0.2, 0.7, 0.3, 1),
        builder: (context, v, _) {
          // 0%: scale .55, onzichtbaar; 20%: zichtbaar; 100%: scale 1.2, weg.
          final scale = 0.55 + 0.65 * v;
          final opacity = v < 0.2 ? v / 0.2 : 1 - (v - 0.2) / 0.8;
          return Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Transform.scale(
              scale: scale,
              child: CustomPaint(
                painter: _BurstPainter(primary: primary),
                size: Size.infinite,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  const _BurstPainter({required this.primary});

  final Color primary;

  static const Color _grass = Color(0xFF61F6A9);
  static const Color _sun = Color(0xFFFFC93C);

  @override
  void paint(Canvas canvas, Size size) {
    final colors = [
      primary,
      _grass,
      _sun,
      primary,
      _grass,
      _sun,
      primary,
      _sun,
    ];
    // viewBox 64×64 met preserveAspectRatio="none": uitrekken per as, de
    // lijn zelf blijft 3 px (`vector-effect: non-scaling-stroke`).
    final sx = size.width / 64;
    final sy = size.height / 64;
    for (var i = 0; i < colors.length; i++) {
      final a = (i * 45 - 90) * math.pi / 180;
      final p1 = Offset(
        (32 + 24 * math.cos(a)) * sx,
        (32 + 24 * math.sin(a)) * sy,
      );
      final p2 = Offset(
        (32 + 30 * math.cos(a)) * sx,
        (32 + 30 * math.sin(a)) * sy,
      );
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = colors[i]
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter oldDelegate) =>
      oldDelegate.primary != primary;
}

/// Zet [RsvpBurst] om [child] zolang [playing]; [outset] is hoe ver de
/// streepjes buiten de knop vallen (`-inset-3` = 12 aan elke kant).
class RsvpBurstHost extends StatelessWidget {
  const RsvpBurstHost({
    super.key,
    required this.playing,
    required this.playKey,
    required this.child,
    this.outset = const EdgeInsets.all(12),
  });

  final bool playing;
  final int playKey;
  final Widget child;
  final EdgeInsets outset;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      // Eerst de streepjes, dan de knop: net als op het web ligt de knop
      // erboven.
      if (playing)
        Positioned(
          left: -outset.left,
          top: -outset.top,
          right: -outset.right,
          bottom: -outset.bottom,
          child: RsvpBurst(key: ValueKey('rsvp-burst-$playKey')),
        ),
      child,
    ],
  );
}

/// Het vinkje als lijn, zodat het zichzelf kan tekenen (`CheckMark`,
/// `rsvp-draw`: 0,32 s na 0,08 s, ease-out).
class RsvpCheckMark extends StatelessWidget {
  const RsvpCheckMark({
    super.key,
    required this.draw,
    required this.color,
    this.size = 18,
  });

  final bool draw;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    Widget mark(double progress) => CustomPaint(
      size: Size.square(size),
      painter: _CheckPainter(color: color, progress: progress),
    );
    if (!draw || MediaQuery.disableAnimationsOf(context)) return mark(1);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 400),
      builder: (context, v, _) {
        // 0,08 s wachten (20% van 0,4 s), dan ease-out tekenen.
        final t = v < 0.2 ? 0.0 : Curves.easeOut.transform((v - 0.2) / 0.8);
        return mark(t);
      },
    );
  }
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter({required this.color, required this.progress});

  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final s = size.width / 24;
    // `M5 12.6 9.6 17.2 19 7.4` in een viewBox van 24.
    final path = Path()
      ..moveTo(5 * s, 12.6 * s)
      ..lineTo(9.6 * s, 17.2 * s)
      ..lineTo(19 * s, 7.4 * s);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (progress >= 1) {
      canvas.drawPath(path, paint);
      return;
    }
    final drawn = Path();
    var total = 0.0;
    for (final metric in path.computeMetrics()) {
      total += metric.length;
    }
    var left = total * progress;
    for (final metric in path.computeMetrics()) {
      final take = math.min(left, metric.length);
      drawn.addPath(metric.extractPath(0, take), Offset.zero);
      left -= take;
      if (left <= 0) break;
    }
    canvas.drawPath(drawn, paint);
  }

  @override
  bool shouldRepaint(_CheckPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Het oog dat even knippert (`rsvp-blink`: scaleY 1 → 0.1 → 1 in 0,45 s).
class RsvpBlink extends StatelessWidget {
  const RsvpBlink({super.key, required this.playing, required this.child});

  final bool playing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!playing || MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOut,
      builder: (context, v, child) {
        final y = v < 0.4 ? 1 - 0.9 * (v / 0.4) : 0.1 + 0.9 * ((v - 0.4) / 0.6);
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(1, y, 1),
          child: child,
        );
      },
      child: child,
    );
  }
}
