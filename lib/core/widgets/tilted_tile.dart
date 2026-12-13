import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';

/// Het schuine "groot cijfer"-vlakje: wit, inkrand, ronding 12, schaduw 3,
/// Archivo Black, 2° tegen de klok in. De aftraptijd op het bord Agenda;
/// met [minWidth]/[minHeight] 54×64, ronding 14 en [angle] 0 de scoretegels
/// op het bord Wedstrijd (daar draait het hele bordje, niet elke tegel).
///
/// Regel 5 van het stickervel: één ding scheef per scherm.
class TiltedTile extends StatelessWidget {
  const TiltedTile({
    super.key,
    required this.text,
    this.fill = Colors.white,
    this.fontSize = 26,
    this.angle = -2,
    this.radius = 12,
    this.width,
    this.height,
    this.minWidth,
    this.minHeight,
    this.semanticsLabel,
  });

  final String text;
  final Color fill;
  final double fontSize;

  /// Graden; negatief is tegen de klok in.
  final double angle;
  final double radius;

  /// Vaste maat; zonder maat volgt het vlakje de tekst (padding 4/10).
  final double? width;
  final double? height;

  /// Minimale maat: het vlakje groeit mee met een tweede cijfer (korfbal)
  /// of grote tekst, de tekst staat in het midden.
  final double? minWidth;
  final double? minHeight;

  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);
    final label = Text(
      text,
      semanticsLabel: semanticsLabel,
      textAlign: TextAlign.center,
      style: DesignType.wide(
        fontSize: fontSize,
        color: AssistjeDesign.ink,
        height: 1.1,
      ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    );
    final fixed = width != null || height != null;
    final floor = minWidth != null || minHeight != null;
    final tile = Container(
      width: width,
      height: height,
      constraints: floor
          ? BoxConstraints(minWidth: minWidth ?? 0, minHeight: minHeight ?? 0)
          : null,
      padding: fixed
          ? null
          : floor
          ? const EdgeInsets.symmetric(horizontal: 8)
          : const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      alignment: fixed ? Alignment.center : null,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
        boxShadow: design.shadow(StickerLift.button),
      ),
      // Met een minimale maat in het midden, maar niet groter dan nodig
      // (een `alignment` zou elke ruimere ouder vullen).
      child: floor && !fixed
          ? Center(widthFactor: 1, heightFactor: 1, child: label)
          : label,
    );
    if (angle == 0) return tile;
    return Transform.rotate(angle: angle * math.pi / 180, child: tile);
  }
}
