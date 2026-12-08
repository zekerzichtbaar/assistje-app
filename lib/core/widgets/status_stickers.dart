import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

/// Een rond stickertje achter een naam dat een status of rol laat opvallen:
/// een pleister (geblesseerd), een zonnetje (vakantie) of een
/// keepershandschoen (keeper). Zelfde taal als
/// [StickerTag]: een vlakke huisstijltint met een inkrand en een tekening in
/// inktlijn, geen gloed. In het donker zonder rand, met een gedempte tint en
/// lichte lijnen. [label] is voor VoiceOver.
class StatusSticker extends StatelessWidget {
  const StatusSticker._({
    super.key,
    required this.label,
    required this.fill,
    required this.kind,
    this.size = 20,
  });

  /// Geblesseerd: een pleister in een zachtrood rondje.
  const StatusSticker.injured({
    Key? key,
    required String label,
    double size = 20,
  }) : this._(
         key: key,
         label: label,
         fill: AssistjeDesign.chosenAbsent,
         kind: StatusStickerKind.injured,
         size: size,
       );

  /// Op vakantie: een zonnetje in een lichtblauw rondje.
  const StatusSticker.vacation({
    Key? key,
    required String label,
    double size = 20,
  }) : this._(
         key: key,
         label: label,
         fill: AssistjeDesign.chosenWatching,
         kind: StatusStickerKind.vacation,
         size: size,
       );

  /// Keeper: een handschoen in een lila rondje, in plaats van het woord.
  const StatusSticker.keeper({
    Key? key,
    required String label,
    double size = 20,
  }) : this._(
         key: key,
         label: label,
         fill: AssistjeDesign.lilac,
         kind: StatusStickerKind.keeper,
         size: size,
       );

  /// Nog geen app: een telefoontje met een streep erdoor, in een geel
  /// rondje, in plaats van het "Nog geen app"-label.
  const StatusSticker.noApp({Key? key, required String label, double size = 20})
    : this._(
        key: key,
        label: label,
        fill: AssistjeDesign.sun,
        kind: StatusStickerKind.noApp,
        size: size,
      );

  final String label;
  final Color fill;
  final StatusStickerKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = AssistjeDesign.of(context).dark;
    final line = dark ? AssistjeTokens.of(context).ink : AssistjeDesign.ink;
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: dark ? fill.withValues(alpha: 0.22) : fill,
          shape: BoxShape.circle,
          border: dark
              ? null
              : Border.all(
                  color: AssistjeDesign.ink,
                  width: 1.5,
                  strokeAlign: BorderSide.strokeAlignOutside,
                ),
        ),
        padding: EdgeInsets.all(size * 0.14),
        child: CustomPaint(
          painter: switch (kind) {
            StatusStickerKind.injured => _PlasterPainter(line),
            StatusStickerKind.vacation => _SunPainter(line),
            StatusStickerKind.keeper => _GlovePainter(line),
            StatusStickerKind.noApp => _NoAppPainter(line),
          },
        ),
      ),
    );
  }
}

/// Welk stickertje: pleister, zonnetje, handschoen of geen-app.
enum StatusStickerKind { injured, vacation, keeper, noApp }

/// Een wit telefoontje met speakerstreepje, en een streep er schuin door.
class _NoAppPainter extends CustomPainter {
  const _NoAppPainter(this.line);

  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.09).clamp(1.0, 1.4)
      ..strokeCap = StrokeCap.round;
    final phone = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w / 2, h / 2),
        width: w * 0.5,
        height: h * 0.86,
      ),
      Radius.circular(w * 0.1),
    );
    canvas
      ..drawRRect(phone, Paint()..color = Colors.white)
      ..drawRRect(phone, stroke)
      ..drawLine(
        Offset(w * 0.43, phone.top + h * 0.13),
        Offset(w * 0.57, phone.top + h * 0.13),
        stroke,
      );
    // De streep: eerst een gele 'gum' zodat hij los van het toestel staat.
    final from = Offset(w * 0.1, h * 0.12);
    final to = Offset(w * 0.9, h * 0.88);
    canvas
      ..drawLine(
        from,
        to,
        Paint()
          ..color = AssistjeDesign.sun
          ..strokeWidth = stroke.strokeWidth * 3
          ..strokeCap = StrokeCap.round,
      )
      ..drawLine(from, to, stroke);
  }

  @override
  bool shouldRepaint(_NoAppPainter oldDelegate) => oldDelegate.line != line;
}

class _PlasterPainter extends CustomPainter {
  const _PlasterPainter(this.line);

  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    // Diagonaal in het rondje, met lucht tot de rand.
    final len = size.width * 0.98;
    final h = len * 0.46;
    final stroke = (size.width * 0.09).clamp(1.0, 1.4);
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-math.pi / 4);
    final strip = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: len, height: h),
      Radius.circular(h / 2),
    );
    final pad = Rect.fromCenter(
      center: Offset.zero,
      width: len * 0.3,
      height: h,
    );
    final outline = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas
      ..drawRRect(strip, Paint()..color = AssistjeDesign.peach)
      ..drawRect(pad, Paint()..color = Colors.white)
      // Het gaasje: twee lijntjes, geen schaduwen of puntjes.
      ..drawLine(pad.topLeft, pad.bottomLeft, outline)
      ..drawLine(pad.topRight, pad.bottomRight, outline)
      ..drawRRect(strip, outline)
      ..restore();
  }

  @override
  bool shouldRepaint(_PlasterPainter oldDelegate) => oldDelegate.line != line;
}

class _SunPainter extends CustomPainter {
  const _SunPainter(this.line);

  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final ink = Paint()
      ..color = line
      ..strokeWidth = (size.width * 0.09).clamp(1.0, 1.4)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * r * 0.72, c + d * r, ink);
    }
    final core = r * 0.42;
    canvas
      ..drawCircle(c, core, Paint()..color = AssistjeDesign.sun)
      ..drawCircle(c, core, ink..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_SunPainter oldDelegate) => oldDelegate.line != line;
}

/// Een keepershandschoen: witte hand met duim, drie vingerlijnen en een
/// groene manchet, in inktlijn.
class _GlovePainter extends CustomPainter {
  const _GlovePainter(this.line);

  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.085).clamp(1.0, 1.3)
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final white = Paint()..color = Colors.white;

    // Duim, schuin links van de hand (onder de hand getekend).
    final thumb = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w * 0.22, height: h * 0.42),
      Radius.circular(w * 0.11),
    );
    canvas
      ..save()
      ..translate(w * 0.27, h * 0.56)
      ..rotate(-0.7)
      ..drawRRect(thumb, white)
      ..drawRRect(thumb, stroke)
      ..restore();

    // De hand: boven rond (vingers), onder recht.
    final hand = RRect.fromLTRBAndCorners(
      w * 0.3,
      h * 0.06,
      w * 0.84,
      h * 0.76,
      topLeft: Radius.circular(w * 0.2),
      topRight: Radius.circular(w * 0.2),
      bottomLeft: Radius.circular(w * 0.06),
      bottomRight: Radius.circular(w * 0.06),
    );
    canvas
      ..drawRRect(hand, white)
      ..drawRRect(hand, stroke);
    for (final x in [0.48, 0.66]) {
      canvas.drawLine(Offset(w * x, h * 0.1), Offset(w * x, h * 0.36), stroke);
    }

    // Manchet.
    final cuff = RRect.fromLTRBR(
      w * 0.32,
      h * 0.74,
      w * 0.82,
      h * 0.96,
      Radius.circular(w * 0.05),
    );
    canvas
      ..drawRRect(cuff, Paint()..color = AssistjeDesign.grass)
      ..drawRRect(cuff, stroke);
  }

  @override
  bool shouldRepaint(_GlovePainter oldDelegate) => oldDelegate.line != line;
}
