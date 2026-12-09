import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

/// Een voortgangsbalk die de vormgeving volgt. Klassiek: de dunne
/// `LinearProgressIndicator` van altijd. Nieuwe stijl: een witte baan met
/// inkrand en een vulling in de clubkleur, zoals de opkomstbalk in de
/// agenda (in het donker zonder inkrand).
class StickerProgressBar extends StatelessWidget {
  const StickerProgressBar({super.key, required this.value});

  /// 0..1.
  final double value;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final v = value.clamp(0.0, 1.0);
    if (!design.isNext) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: LinearProgressIndicator(
          value: v,
          minHeight: 4,
          backgroundColor: t.raised,
          color: t.primary,
        ),
      );
    }
    return Semantics(
      value: '${(v * 100).round()}%',
      child: StickerBar(
        height: 10,
        parts: [(v, t.primary)],
        edge: design.dark ? t.lineSoft : null,
        track: design.dark ? t.raised : null,
      ),
    );
  }
}

/// De stickerbalk zelf: een baan met inkrand en een of meer vlakken erin,
/// met een inklijntje tussen twee vlakken.
///
/// Getekend in één [CustomPainter]: de vulling wordt binnen de rand
/// geknipt en de rand komt er pas daarna overheen, zodat de vlakken nooit
/// met rechte hoekjes buiten de ronde kop steken. Groeit bij het tonen
/// (en bij een andere waarde) mee vanaf de linkerkant.
class StickerBar extends StatelessWidget {
  const StickerBar({
    super.key,
    required this.parts,
    this.height = 12,
    this.track,
    this.edge,
  });

  /// De vlakken van links naar rechts: (fractie 0..1, kleur). Samen ≤ 1.
  final List<(double, Color)> parts;
  final double height;

  /// De baan; standaard wit (in het donker de verzonken tint).
  final Color? track;

  /// De rand; standaard inkt (in het donker een zachte lijn).
  final Color? edge;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final shown = [
      for (final p in parts)
        if (p.$1 > 0) (p.$1.clamp(0.0, 1.0), p.$2),
    ];
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    Widget paint(double f) => CustomPaint(
      size: Size.fromHeight(height),
      painter: _StickerBarPainter(
        parts: shown,
        grow: f,
        track: track ?? (dark ? t.sunken : Colors.white),
        edge:
            edge ??
            (dark ? Colors.white.withValues(alpha: 0.7) : AssistjeDesign.ink),
        stroke: height >= 10 ? 1.5 : 1.2,
      ),
    );
    return SizedBox(
      height: height,
      width: double.infinity,
      child: still
          ? paint(1)
          : TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 650),
              curve: Curves.easeOutCubic,
              builder: (context, f, _) => paint(f),
            ),
    );
  }
}

class _StickerBarPainter extends CustomPainter {
  const _StickerBarPainter({
    required this.parts,
    required this.grow,
    required this.track,
    required this.edge,
    required this.stroke,
  });

  final List<(double, Color)> parts;
  final double grow;
  final Color track;
  final Color edge;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(stroke / 2),
      Radius.circular(size.height / 2),
    );
    final inner = outer.deflate(stroke / 2);
    canvas
      ..save()
      ..clipRRect(inner)
      ..drawRRect(inner, Paint()..color = track);
    final line = Paint()
      ..color = edge
      ..strokeWidth = stroke;
    final w = inner.width;
    var x = inner.left;
    for (final (f, color) in parts) {
      final seg = w * f * grow;
      if (seg <= 0) continue;
      canvas.drawRect(
        Rect.fromLTWH(x, inner.top, seg, inner.height),
        Paint()..color = color,
      );
      x += seg;
      // Een inklijntje waar het vlak ophoudt, niet tegen de rand aan.
      if (x < inner.right - stroke) {
        canvas.drawLine(Offset(x, inner.top), Offset(x, inner.bottom), line);
      }
    }
    canvas
      ..restore()
      ..drawRRect(
        outer,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
  }

  @override
  bool shouldRepaint(_StickerBarPainter old) =>
      old.grow != grow ||
      old.track != track ||
      old.edge != edge ||
      old.stroke != stroke ||
      !_sameParts(old.parts, parts);

  static bool _sameParts(List<(double, Color)> a, List<(double, Color)> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
