import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';

/// Een rond stickertje achter een naam dat een status laat opvallen: rood
/// met een pleister (geblesseerd), geel met een zonnetje (vakantie). Inkrand
/// en harde schaduw zoals de andere stickers; [label] is voor VoiceOver.
class StatusSticker extends StatelessWidget {
  const StatusSticker._({
    super.key,
    required this.label,
    required this.color,
    required this.painter,
    this.size = 24,
  });

  /// Geblesseerd: een pleister in een rood rondje.
  const StatusSticker.injured({
    Key? key,
    required String label,
    double size = 24,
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
    double size = 24,
  }) : this._(
         key: key,
         label: label,
         color: AssistjeDesign.sun,
         painter: const _SunPainter(),
         size: size,
       );

  /// Het rood van het blessurerondje (red-500).
  static const injuredRed = Color(0xFFEF4444);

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
        border: Border.all(color: AssistjeDesign.ink, width: 1.5),
        boxShadow: const [
          BoxShadow(color: AssistjeDesign.ink, offset: Offset(0, 1.5)),
        ],
      ),
      padding: EdgeInsets.all(size * 0.08),
      child: CustomPaint(painter: painter),
    ),
  );
}

class _PlasterPainter extends CustomPainter {
  const _PlasterPainter();

  static const _strip = Color(0xFFF3C79E);
  static const _pad = Color(0xFFFBE6CF);

  @override
  void paint(Canvas canvas, Size size) {
    // In het rondje: diagonaal, dus hij mag iets langer dan het vak.
    final len = size.width * 1.2;
    final h = len * 0.44;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-math.pi / 4.5);
    final strip = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: len, height: h),
      Radius.circular(h / 2),
    );
    final stroke = Paint()
      ..color = AssistjeDesign.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = (len * 0.06).clamp(1.2, 2.0);
    canvas.drawRRect(strip, Paint()..color = _strip);
    final pad = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: len * 0.3, height: h * 0.7),
      Radius.circular(h * 0.12),
    );
    canvas
      ..drawRRect(pad, Paint()..color = _pad)
      ..drawRRect(
        pad,
        Paint()
          ..color = AssistjeDesign.ink.withValues(alpha: 0.25)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
    final hole = Paint()..color = AssistjeDesign.ink.withValues(alpha: 0.3);
    final r = (len * 0.025).clamp(0.6, 1.2);
    for (final side in [-1.0, 1.0]) {
      for (final (dx, dy) in [(0.32, -0.12), (0.32, 0.12), (0.4, 0.0)]) {
        canvas.drawCircle(Offset(side * len * dx, h * dy * 2.2), r, hole);
      }
    }
    canvas
      ..drawRRect(strip, stroke)
      ..restore();
  }

  @override
  bool shouldRepaint(_PlasterPainter oldDelegate) => false;
}

class _SunPainter extends CustomPainter {
  const _SunPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final ink = Paint()
      ..color = AssistjeDesign.ink
      ..strokeWidth = (size.width * 0.08).clamp(1.2, 2.0)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * r * 0.7, c + d * r, ink);
    }
    final core = r * 0.5;
    canvas
      // Harde schaduw, net als de stickers.
      ..drawCircle(
        c.translate(0, r * 0.1),
        core,
        Paint()..color = AssistjeDesign.ink,
      )
      ..drawCircle(c, core, Paint()..color = AssistjeDesign.sun)
      ..drawCircle(
        c,
        core,
        Paint()
          ..color = AssistjeDesign.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = ink.strokeWidth,
      );
  }

  @override
  bool shouldRepaint(_SunPainter oldDelegate) => false;
}
