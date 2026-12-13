import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

/// De scheiding tussen rijen in een stickergroep (`.fld` op het bord
/// Profiel: `border-top: 2px dashed rgba(12,18,13,.35)`): een gestippelde
/// inktlijn van 2. In het donker de haarlijn die er al stond.
class StickerDivider extends StatelessWidget {
  const StickerDivider({super.key, this.indent = 0, this.endIndent = 0});

  final double indent;
  final double endIndent;

  /// De dikte van de lijn (licht).
  static const double thickness = 2;

  @override
  Widget build(BuildContext context) {
    if (AssistjeDesign.of(context).dark) {
      return Divider(
        height: 1,
        thickness: 1,
        indent: indent,
        endIndent: endIndent,
        color: AssistjeTokens.of(context).lineSoft,
      );
    }
    return Padding(
      padding: EdgeInsetsDirectional.only(start: indent, end: endIndent),
      child: const SizedBox(
        key: ValueKey('sticker-divider'),
        height: thickness,
        width: double.infinity,
        child: CustomPaint(painter: DashedLinePainter()),
      ),
    );
  }
}

/// Streepjes van 6 met gaten van 4, zoals een CSS-`dashed` rand van 2.
class DashedLinePainter extends CustomPainter {
  const DashedLinePainter({
    this.color = AssistjeDesign.dashedLine,
    this.dash = 6,
    this.gap = 4,
  });

  final Color color;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      final end = (x + dash).clamp(0.0, size.width);
      canvas.drawRect(Rect.fromLTRB(x, 0, end, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(DashedLinePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.dash != dash ||
      oldDelegate.gap != gap;
}
