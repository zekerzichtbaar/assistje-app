import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';

/// De scheiding tussen rijen in een stickergroep (`.fld` op het bord Profiel:
/// `border-top: 2px dashed rgba(12,18,13,.35)`): een gestippelde inktlijn van
/// 2.
///
/// Tussen twee rijen in een kaart loopt de lijn van rand tot rand. Heeft de
/// kaart een eigen binnenmarge, geef die dan als [bleed]: de lijn steekt dan
/// aan beide kanten zo ver buiten zijn ouder, tot aan de rand van de kaart.
class StickerDivider extends StatelessWidget {
  const StickerDivider({
    super.key,
    this.indent = 0,
    this.endIndent = 0,
    this.bleed = 0,
  }) : assert(bleed == 0 || (indent == 0 && endIndent == 0));

  final double indent;
  final double endIndent;

  /// Hoe ver de lijn aan beide kanten buiten zijn ouder steekt (de
  /// binnenmarge van de kaart).
  final double bleed;

  /// De dikte van de lijn.
  static const double thickness = 2;

  @override
  Widget build(BuildContext context) {
    final line = CustomPaint(
      painter: DashedLinePainter(color: AssistjeDesign.of(context).dashes),
    );
    if (bleed > 0) {
      return SizedBox(
        key: const ValueKey('sticker-divider'),
        height: thickness,
        width: double.infinity,
        child: LayoutBuilder(
          builder: (context, box) => OverflowBox(
            minWidth: box.maxWidth + 2 * bleed,
            maxWidth: box.maxWidth + 2 * bleed,
            child: SizedBox(height: thickness, child: line),
          ),
        ),
      );
    }
    return Padding(
      padding: EdgeInsetsDirectional.only(start: indent, end: endIndent),
      child: SizedBox(
        key: const ValueKey('sticker-divider'),
        height: thickness,
        width: double.infinity,
        child: line,
      ),
    );
  }
}

/// Streepjes van 6 met gaten van 4, zoals een CSS-`dashed` rand van 2.
class DashedLinePainter extends CustomPainter {
  const DashedLinePainter({required this.color, this.dash = 6, this.gap = 4});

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
