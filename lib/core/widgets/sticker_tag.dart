import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

/// Een klein label (naast een naam: gast, geblesseerd, aanvoerder, …): een
/// pilletje in een huisstijltint met inkrand en de smalle hoofdletter, zoals
/// het "Winterstop"-pilletje in de agenda.
///
/// Hoort eigenlijk in `lib/core/widgets`; staat hier zolang de teamselectie
/// en het spelersbeheer de enige gebruikers zijn.
class StickerTag extends StatelessWidget {
  const StickerTag({
    super.key,
    required this.label,
    required this.fill,
    this.foreground,
    this.large = false,
  });

  final String label;

  /// De tint: `AssistjeDesign.sun`, `chosenAbsent`, de clubkleur, …
  final Color fill;

  /// Tekstkleur; standaard inkt (op een lichte tint) of wit (op een donkere).
  final Color? foreground;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final background = fill;
    final text =
        foreground ??
        (fill.computeLuminance() > 0.35 ? AssistjeDesign.ink : Colors.white);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 8 : 6,
        vertical: large ? 3 : 2,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: 1.5,
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
      ),
      child: Text(
        label.toUpperCase(),
        maxLines: 1,
        style: DesignType.cond(
          fontSize: large ? 12 : 10.5,
          color: text,
          height: 1.1,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

/// Het "Jij"-label (borden Agenda, Diensten, Stats): een zon-geel pilletje met
/// inkrand 2 en de smalle hoofdletter van 11, 3 graden scheef (op een gele
/// kaart, bord Stats: wit via [fill]). Het is het ene scheve ding van het
/// scherm (stickervel, regel 5), dus hooguit één per scherm.
class YouTag extends StatelessWidget {
  const YouTag({
    super.key,
    required this.label,
    this.tilt = 3,
    this.fill = AssistjeDesign.sun,
  });

  final String label;

  /// Het vlak; wit op een kaart die zelf al geel is.
  final Color fill;

  /// Hoe scheef, in graden (2 à 3; negatief = linksom).
  final double tilt;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: tilt * math.pi / 180,
      child: Container(
        // `padding: 3px 8px; border: 2px solid; border-radius: 999px`.
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AssistjeDesign.ink, width: 2),
        ),
        child: Text(
          label.toUpperCase(),
          maxLines: 1,
          style: DesignType.cond(
            fontSize: 11,
            color: AssistjeDesign.ink,
            height: 1.2,
            letterSpacing: 11 * 0.06,
          ),
        ),
      ),
    );
  }
}

/// Het rugnummer vóór een naam in een lijst, in de smalle letter van de
/// agenda (`DesignType.cond`), zodat lijsten en dagkoppen dezelfde cijfers
/// hebben. Leeg houdt de kolom zijn plek.
class StickerShirtNumber extends StatelessWidget {
  const StickerShirtNumber(this.number, {super.key, this.color});

  final int? number;

  /// The soft ink of the theme when null.
  final Color? color;

  /// The width of the column, a bit wider with large text.
  static double widthOf(BuildContext context) =>
      22 * (MediaQuery.textScalerOf(context).scale(10) / 10).clamp(1, 1.5);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widthOf(context),
    // Shrinks instead of putting "11" on two lines.
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        number?.toString() ?? '',
        style: DesignType.cond(
          fontSize: 15,
          color: color ?? AssistjeTokens.of(context).inkSoft,
          height: 1.2,
        ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    ),
  );
}
