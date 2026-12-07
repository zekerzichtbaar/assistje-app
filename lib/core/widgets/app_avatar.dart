import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

/// Ronde avatar (`Avatar.tsx`): initialen op `raised`, met de foto eroverheen
/// zodra die geladen is. Faalt de foto, dan blijven de initialen staan.
///
/// Optioneel een gekleurde [ring] (bijv. teamkleur of status) en een
/// [statusColor]-stip rechtsonder.
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = 40,
    this.ring,
    this.ringWidth = 2,
    this.statusColor,
    this.injuredLabel,
    this.plasterKey,
    this.vacationLabel,
    this.sunKey,
  });

  final String name;
  final String? imageUrl;

  /// Diameter. PWA-maten: xs 24, sm 32, smd 36, md 40, lg 56, xl 80.
  final double size;
  final Color? ring;
  final double ringWidth;
  final Color? statusColor;

  /// Geblesseerd: een pleistertje schuin over de rechterbovenhoek, en deze
  /// tekst achter de naam voor VoiceOver (bijv. "geblesseerd").
  final String? injuredLabel;

  /// Sleutel op het pleistertje (tests).
  final Key? plasterKey;

  /// Op vakantie: een zonnetje op de rechterbovenhoek, en deze tekst achter
  /// de naam voor VoiceOver. Geblesseerd gaat voor.
  final String? vacationLabel;

  /// Sleutel op het zonnetje (tests).
  final Key? sunKey;

  /// Max. twee initialen uit de eerste twee woorden, in hoofdletters; `?` als
  /// er niets bruikbaars is.
  static String initialsOf(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final out = parts.take(2).map((p) => p.characters.first).join();
    return out.isEmpty ? '?' : out.toUpperCase();
  }

  double get _fontSize {
    if (size <= 24) return 10;
    if (size <= 36) return 11;
    if (size <= 40) return 12;
    if (size <= 56) return 16;
    return 18;
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final url = imageUrl;

    final circle = Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: t.raised,
        shape: BoxShape.circle,
        boxShadow: AssistjeTokens.shadowSm,
        // ring-1 ring-ink/10, of de opgegeven ring.
        border: Border.all(
          color: ring ?? t.ink.withValues(alpha: 0.1),
          width: ring == null ? 1 : ringWidth,
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: Text(
              initialsOf(name),
              style: TextStyle(
                fontSize: _fontSize,
                fontWeight: FontWeight.w500,
                color: t.inkSoft,
              ),
            ),
          ),
          if (url != null && url.isNotEmpty)
            Image.network(
              url,
              fit: BoxFit.cover,
              // Decoderen op de getoonde maat, niet de volle foto: scheelt
              // geheugen en haperingen in lange lijsten (bank, opkomst).
              cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                  .ceil(),
              excludeFromSemantics: true,
              frameBuilder: (context, child, frame, sync) {
                if (sync) return child;
                return AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: child,
                );
              },
              errorBuilder: (context, error, stack) => const SizedBox.shrink(),
            ),
        ],
      ),
    );

    final dot = statusColor;
    final injured = injuredLabel;
    final vacation = injured == null ? vacationLabel : null;
    final extra = injured ?? vacation;
    final label = extra == null ? name : '$name, $extra';
    if (dot == null && extra == null) {
      return Semantics(label: label, child: circle);
    }

    final dotSize = (size * 0.28).clamp(8.0, 16.0);
    return Semantics(
      label: label,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            circle,
            if (dot != null)
              Positioned(
                right: -1,
                bottom: -1,
                child: Container(
                  key: const ValueKey('app-avatar-status'),
                  width: dotSize,
                  height: dotSize,
                  decoration: BoxDecoration(
                    color: dot,
                    shape: BoxShape.circle,
                    border: Border.all(color: t.surface, width: 2),
                  ),
                ),
              ),
            if (injured != null)
              Positioned(
                right: -size * 0.16,
                top: -size * 0.1,
                child: ExcludeSemantics(
                  child: AvatarPlaster(key: plasterKey, size: size * 0.8),
                ),
              ),
            if (vacation != null)
              Positioned(
                right: -size * 0.1,
                top: -size * 0.12,
                child: ExcludeSemantics(
                  child: AvatarSun(key: sunKey, size: size * 0.68),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Een pleistertje, schuin geplakt: beige strip met inkrand, een lichter
/// gaasje in het midden en ademgaatjes op de uiteinden. [size] is de lengte.
class AvatarPlaster extends StatelessWidget {
  const AvatarPlaster({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size * 0.75,
    child: CustomPaint(painter: _PlasterPainter()),
  );
}

class _PlasterPainter extends CustomPainter {
  static const _strip = Color(0xFFF3C79E);
  static const _pad = Color(0xFFFBE6CF);

  @override
  void paint(Canvas canvas, Size size) {
    final len = size.width;
    final h = len * 0.36;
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
    // Harde schaduw, net als de stickers.
    canvas
      ..drawRRect(
        strip.shift(Offset(0, len * 0.05)),
        Paint()..color = AssistjeDesign.ink,
      )
      ..drawRRect(strip, Paint()..color = _strip);
    final pad = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: len * 0.34, height: h * 0.62),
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

/// Een zonnetje als sticker: geel rondje met inkrand en korte stralen.
class AvatarSun extends StatelessWidget {
  const AvatarSun({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _SunPainter()),
  );
}

class _SunPainter extends CustomPainter {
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
