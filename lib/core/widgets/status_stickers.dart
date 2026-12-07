import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Een rond stickertje achter een naam dat een status laat opvallen:
/// koraalrood met een pleister (geblesseerd), lichtblauw met een zonnetje
/// (vakantie). Licht en zacht: geen inkrand of harde schaduw, zodat het naast
/// de naam niet zwaarder weegt dan de naam zelf. [label] is voor VoiceOver.
class StatusSticker extends StatelessWidget {
  const StatusSticker._({
    super.key,
    required this.label,
    required this.color,
    required this.painter,
    this.size = 20,
  });

  /// Geblesseerd: een pleister in een rood rondje.
  const StatusSticker.injured({
    Key? key,
    required String label,
    double size = 20,
  }) : this._(
         key: key,
         label: label,
         color: injuredRed,
         painter: const _PlasterPainter(),
         size: size,
       );

  /// Op vakantie: een zonnetje in een geel rondje.
  const StatusSticker.vacation({
    Key? key,
    required String label,
    double size = 20,
  }) : this._(
         key: key,
         label: label,
         color: vacationSky,
         painter: const _SunPainter(),
         size: size,
       );

  /// Het koraalrood van het blessurerondje.
  static const injuredRed = Color(0xFFFF7B70);

  /// Het lichtblauw van het vakantierondje.
  static const vacationSky = Color(0xFFBDE8FF);

  final String label;
  final Color color;
  final CustomPainter painter;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    excludeSemantics: true,
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        // Een vleugje diepte, geen stickerschaduw.
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.45),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      padding: EdgeInsets.all(size * 0.1),
      child: CustomPaint(painter: painter),
    ),
  );
}

class _PlasterPainter extends CustomPainter {
  const _PlasterPainter();

  static const _strip = Color(0xFFFFE2C2);
  static const _pad = Color(0xFFFFF6EC);
  static const _edge = Color(0xFFB8683F);

  @override
  void paint(Canvas canvas, Size size) {
    // Diagonaal in het rondje, dus iets langer dan het vak.
    final len = size.width * 1.18;
    final h = len * 0.4;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-math.pi / 4);
    final strip = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: len, height: h),
      Radius.circular(h / 2),
    );
    final pad = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: len * 0.32, height: h * 0.66),
      Radius.circular(h * 0.14),
    );
    canvas
      ..drawRRect(strip, Paint()..color = _strip)
      ..drawRRect(pad, Paint()..color = _pad);
    final hole = Paint()..color = _edge.withValues(alpha: 0.45);
    final r = (len * 0.028).clamp(0.5, 1.0);
    for (final side in [-1.0, 1.0]) {
      for (final dy in [-0.18, 0.18]) {
        canvas.drawCircle(Offset(side * len * 0.33, h * dy), r, hole);
      }
    }
    canvas
      ..drawRRect(
        strip,
        Paint()
          ..color = _edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = (len * 0.045).clamp(0.8, 1.2),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_PlasterPainter oldDelegate) => false;
}

class _SunPainter extends CustomPainter {
  const _SunPainter();

  static const _core = Color(0xFFFFD84A);
  static const _ray = Color(0xFFFFA928);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final ray = Paint()
      ..color = _ray
      ..strokeWidth = (size.width * 0.1).clamp(1.0, 1.6)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 + math.pi / 8;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * r * 0.68, c + d * r * 0.92, ray);
    }
    canvas
      ..drawCircle(c, r * 0.46, Paint()..color = _core)
      ..drawCircle(
        c,
        r * 0.46,
        Paint()
          ..color = _ray
          ..style = PaintingStyle.stroke
          ..strokeWidth = ray.strokeWidth * 0.7,
      );
  }

  @override
  bool shouldRepaint(_SunPainter oldDelegate) => false;
}
