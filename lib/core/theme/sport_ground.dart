import 'package:flutter/material.dart';

import 'assistje_design.dart';

/// De ondergrond van het wedstrijdveld (agenda, wedstrijdpagina, live) per
/// `field_variant` uit het sportprofiel: elke sport een eigen kleur met zijn
/// herkenningspunt erop, in half doorzichtig wit en zonder inkt, zodat het
/// rustig blijft.
///
/// Het patroon is getekend rond het midden van het vlak: daar staan de
/// clublogo's en het tijd- of scorebordje.
enum SportGround {
  /// Gras met maaibanen, middenlijn, middencirkel en stip.
  football,

  /// Blauw waterveld met de twee cirkels vanaf de zijkant.
  hockey,

  /// Limoengroen veld in twee vakken, met een kring om elke korf.
  korfball,

  /// Oranje speelveld met het net en de aanvalslijnen.
  volleyball;

  /// Kiest de ondergrond bij `field_variant`; een onbekende sport krijgt gras.
  static SportGround of(Object? fieldVariant) => switch (fieldVariant) {
    'hockey' => hockey,
    'korfball' => korfball,
    'volleyball' => volleyball,
    _ => football,
  };

  /// De kleur van het vlak.
  Color ground({required bool dark}) => switch (this) {
    football => dark ? AssistjeDesign.grassDark : AssistjeDesign.grass,
    hockey => dark ? const Color(0xFF5FB4E8) : const Color(0xFF8FD3FF),
    korfball => dark ? const Color(0xFFA6D44E) : const Color(0xFFC6F56A),
    volleyball => dark ? const Color(0xFFE89B5E) : const Color(0xFFFFBE8A),
  };

  /// De kleur van de lijnen: half doorzichtig wit.
  Color line({required bool dark}) =>
      dark ? const Color(0x73FFFFFF) : const Color(0x99FFFFFF);

  /// Een kring om elk clublogo (de korven bij korfbal), of `null`. Een veld
  /// dat zijn logo's zelf plaatst tekent hem daar, zodat hij er precies
  /// omheen valt; zie [pattern].
  double? get markRing => this == korfball ? 40 : null;

  /// Wat er op het vlak getekend staat. [marks]: ook de kringen van
  /// [markRing], op een vaste plek (17 % vanaf elke kant); uit als het veld
  /// ze zelf om de logo's tekent.
  CustomPainter pattern({required bool dark, bool marks = true}) =>
      _GroundPainter(
        this,
        line: line(dark: dark),
        stripe: dark
            ? AssistjeDesign.grassDarkStripe
            : AssistjeDesign.grassStripe,
        marks: marks,
      );
}

/// De kring van [SportGround.markRing] rond het midden van zijn vlak (het
/// clublogo); tekent buiten zijn eigen maat.
class SportMarkRing extends CustomPainter {
  const SportMarkRing({required this.radius, required this.color});

  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawCircle(
    size.center(Offset.zero),
    radius,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _GroundPainter._lineWidth,
  );

  @override
  bool shouldRepaint(SportMarkRing oldDelegate) =>
      oldDelegate.radius != radius || oldDelegate.color != color;
}

class _GroundPainter extends CustomPainter {
  const _GroundPainter(
    this.ground, {
    required this.line,
    required this.stripe,
    required this.marks,
  });

  final SportGround ground;
  final Color line;
  final Color stripe;
  final bool marks;

  static const double _lineWidth = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = _lineWidth;
    final mid = size.center(Offset.zero);
    final h = size.height;
    void midline() =>
        canvas.drawLine(Offset(mid.dx, 0), Offset(mid.dx, h), pen);

    switch (ground) {
      case SportGround.football:
        // Banen van 32, om en om; daarover de middenlijn met cirkel en stip.
        final mow = Paint()..color = stripe;
        for (double x = 32; x < size.width; x += 64) {
          canvas.drawRect(Rect.fromLTWH(x, 0, 32, h), mow);
        }
        midline();
        canvas
          ..drawCircle(mid, h * 0.36, pen)
          ..drawCircle(mid, 6, Paint()..color = line);
      case SportGround.hockey:
        midline();
        for (final x in [0.0, size.width]) {
          canvas.drawCircle(Offset(x, mid.dy), h * 0.5, pen);
        }
      case SportGround.korfball:
        midline();
        final ring = ground.markRing;
        if (marks && ring != null) {
          for (final x in [size.width * 0.17, size.width * 0.83]) {
            canvas.drawCircle(Offset(x, mid.dy), ring, pen);
          }
        }
      case SportGround.volleyball:
        // Het net dik in het midden, de aanvalslijnen op 17 % ernaast.
        canvas.drawRect(
          Rect.fromCenter(center: mid, width: 6, height: h),
          Paint()..color = line,
        );
        for (final dx in [-0.17, 0.17]) {
          final x = mid.dx + size.width * dx;
          canvas.drawLine(Offset(x, 0), Offset(x, h), pen);
        }
    }
  }

  @override
  bool shouldRepaint(_GroundPainter oldDelegate) =>
      oldDelegate.ground != ground ||
      oldDelegate.line != line ||
      oldDelegate.stripe != stripe ||
      oldDelegate.marks != marks;
}
