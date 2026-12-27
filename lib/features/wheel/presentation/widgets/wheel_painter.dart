import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../application/wheel_math.dart';

/// Casino-goud uit de PWA (de confetti bij een winnaar).
const Color wheelGold = Color(0xFFD4AF37);
const Color wheelGoldLight = Color(0xFFF0D666);
const Color wheelGoldDark = Color(0xFFA07B1E);

/// De kleuren van het rad: de clubkleur naast gras en wit.
@immutable
class WheelColors {
  const WheelColors({required this.primary});

  final Color primary;

  /// De segmenten om de beurt, in de vrolijke kleuren van assistje.nl
  /// (gras, geel, ijsblauw, perzik, lila); buren zijn nooit gelijk. De
  /// clubkleur zit in de naaf, niet in de vlakken: een rode of zwarte club
  /// maakt het rad anders zwaar.
  List<Color> get segments => const [
    AssistjeDesign.grass,
    AssistjeDesign.sun,
    AssistjeDesign.ice,
    AssistjeDesign.peach,
    AssistjeDesign.lilac,
  ];

  /// Inkt op licht, wit op donker.
  static Color textOn(Color fill) =>
      fill.computeLuminance() > 0.35 ? AssistjeDesign.ink : Colors.white;

  @override
  bool operator ==(Object other) =>
      other is WheelColors && other.primary == primary;

  @override
  int get hashCode => primary.hashCode;
}

/// Tekent het rad als Assistje-sticker: harde inkschaduw, witte rand met
/// inklijnen en stippen, gekleurde segmenten met namen en inklijnen
/// ertussen, een naaf in de clubkleur met het aantal deelnemers en een witte
/// wijzer met inkrand.
///
/// Alles in een 100×100-coördinatenstelsel (zoals de `viewBox`), geschaald
/// naar de canvasgrootte. [rotation] in graden (met de klok mee),
/// [pointerTilt] in graden, [bulbPhase] 0..1 laat de lampjes rondlopen.
class WheelPainter extends CustomPainter {
  WheelPainter({
    required this.names,
    required this.rotation,
    this.pointerTilt = 0,
    this.bulbPhase = 0,
    required this.colors,
    this.spinning = false,
  });

  final List<String> names;
  final double rotation;
  final double pointerTilt;
  final double bulbPhase;
  final bool spinning;

  /// Clubkleur voor de naaf (de segmenten hebben vaste kleuren).
  final WheelColors colors;

  static const int bulbCount = 24;

  static Offset _polar(double r, double angleDeg) {
    final rad = (angleDeg - 90) * math.pi / 180;
    return Offset(50 + r * math.cos(rad), 50 + r * math.sin(rad));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    canvas
      ..save()
      ..translate((size.width - side) / 2, (size.height - side) / 2)
      ..scale(side / 100);
    _paintSticker(canvas);
    canvas.restore();
  }

  void _paintSticker(Canvas canvas) {
    const center = Offset(50, 50);
    const ink = AssistjeDesign.ink;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = ink;

    // Harde schaduw en rand.
    canvas
      ..drawCircle(center.translate(0, 1.4), 49, Paint()..color = ink)
      ..drawCircle(center, 49, Paint()..color = Colors.white)
      ..drawCircle(center, 49, line..strokeWidth = 1.2);

    // Stippen in de rand: tijdens het draaien loopt er een groene rond.
    for (var i = 0; i < bulbCount; i++) {
      final pos = _polar(45.6, i * 360 / bulbCount);
      final distance = ((i / bulbCount) - bulbPhase) % 1;
      final lit = spinning ? distance < 0.18 : i.isEven;
      canvas
        ..drawCircle(
          pos,
          1.1,
          Paint()..color = lit ? AssistjeDesign.sun : Colors.white,
        )
        ..drawCircle(pos, 1.1, line..strokeWidth = 0.45);
    }

    // Het draaiende deel.
    canvas
      ..save()
      ..translate(50, 50)
      ..rotate(rotation * math.pi / 180)
      ..translate(-50, -50);
    const radius = 42;
    final rect = Rect.fromCircle(center: center, radius: radius.toDouble());
    final count = names.length;
    if (count == 0) {
      canvas.drawCircle(center, 42, Paint()..color = AssistjeDesign.grass);
    } else {
      final palette = colors.segments;
      final fills = [
        for (var i = 0; i < count; i++) palette[i % palette.length],
      ];
      // Het laatste segment grenst aan het eerste: nooit dezelfde kleur.
      if (count > 1 && fills.last == fills.first) {
        fills[count - 1] = palette[(count - 1 + 1) % palette.length];
        if (fills[count - 1] == fills[count - 2]) {
          fills[count - 1] = palette[(count + 1) % palette.length];
        }
      }
      final seg = segmentAngle(count);
      for (var i = 0; i < count; i++) {
        final path = Path()
          ..moveTo(50, 50)
          ..arcTo(
            rect,
            (i * seg - 90) * math.pi / 180,
            seg * math.pi / 180,
            false,
          )
          ..close();
        canvas
          ..drawPath(path, Paint()..color = fills[i])
          ..drawPath(path, line..strokeWidth = 0.9);
      }
      // With many names a segment is too narrow to write across it: then the
      // name runs from the hub to the rim, where there is room for all of it.
      final outward = seg < 45;
      final fontSize = count > 20
          ? 2.8
          : count > 6
          ? 3.4
          : 4.0;
      final maxChars = outward ? 15 : 13;
      for (var i = 0; i < count; i++) {
        final mid = i * seg + seg / 2;
        final pos = _polar(26, mid);
        canvas
          ..save()
          ..translate(pos.dx, pos.dy)
          ..rotate((outward ? mid - 90 : mid) * math.pi / 180);
        _paintText(
          canvas,
          shortWheelName(names[i], maxChars).toUpperCase(),
          Offset.zero,
          fontSize: fontSize,
          color: WheelColors.textOn(fills[i]),
          weight: FontWeight.w700,
          family: 'ArchivoNarrow',
          letterSpacing: 0.15,
        );
        canvas.restore();
      }
    }
    canvas
      ..restore()
      ..drawCircle(center, 42, line..strokeWidth = 1.2);

    // Naaf.
    canvas
      ..drawCircle(center.translate(0, 0.8), 9, Paint()..color = ink)
      ..drawCircle(center, 9, Paint()..color = colors.primary)
      ..drawCircle(center, 9, line..strokeWidth = 1.2);
    _paintText(
      canvas,
      '${names.length}',
      center,
      fontSize: 7,
      color: WheelColors.textOn(colors.primary),
      weight: FontWeight.w900,
      family: 'ArchivoBlack',
    );

    // Wijzer: wit met inkrand en harde schaduw.
    canvas
      ..save()
      ..translate(50, 0.6)
      ..rotate(pointerTilt * math.pi / 180);
    final pointer = Path()
      ..moveTo(0, 9)
      ..lineTo(-3.6, 1.6)
      ..quadraticBezierTo(-3.6, -0.6, 0, -0.6)
      ..quadraticBezierTo(3.6, -0.6, 3.6, 1.6)
      ..close();
    canvas
      ..drawPath(pointer.shift(const Offset(0, 0.9)), Paint()..color = ink)
      ..drawPath(pointer, Paint()..color = Colors.white)
      ..drawPath(
        pointer,
        line
          ..strokeWidth = 1
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawCircle(const Offset(0, 1.8), 0.9, Paint()..color = ink)
      ..restore();
  }

  static void _paintText(
    Canvas canvas,
    String text,
    Offset center, {
    required double fontSize,
    required Color color,
    required FontWeight weight,
    String? family,
    double? letterSpacing,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: family,
          fontSize: fontSize,
          fontWeight: weight,
          color: color,
          height: 1,
          letterSpacing: letterSpacing,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
    painter.dispose();
  }

  @override
  bool shouldRepaint(WheelPainter oldDelegate) =>
      oldDelegate.rotation != rotation ||
      oldDelegate.pointerTilt != pointerTilt ||
      oldDelegate.bulbPhase != bulbPhase ||
      oldDelegate.spinning != spinning ||
      oldDelegate.colors != colors ||
      !_sameNames(oldDelegate.names, names);

  static bool _sameNames(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
