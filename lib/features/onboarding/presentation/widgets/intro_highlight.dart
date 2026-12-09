import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';

/// Eén regel op een highlight-kaart: icoon + korte zin.
class IntroPoint {
  const IntroPoint(this.icon, this.text, {this.glyph});

  final IconData icon;
  final String text;

  /// De getekende versie voor de nieuwe stijl; wint daar van [icon].
  final GlyphName? glyph;
}

/// De tekening in de nieuwe stijl, anders het Phosphor-icoon.
Widget _mark(
  BuildContext context,
  IconData icon,
  GlyphName? glyph,
  double size,
  Color color,
) => glyph != null && AssistjeDesign.isNextOf(context)
    ? Glyph(glyph, size: size + 6)
    : PhosphorIcon(icon, size: size, color: color);

/// Groot icoon in een vlak in de teamkleur, bovenaan een intro-stap.
class IntroBadge extends StatelessWidget {
  const IntroBadge({
    super.key,
    required this.icon,
    this.glyph,
    this.daan,
    this.tint = IntroTint.grass,
  });

  final IconData icon;
  final GlyphName? glyph;

  /// De kleur van het stickervlak in de nieuwe stijl.
  final IntroTint tint;

  /// Wat Daan op deze stap zegt. In de nieuwe stijl staat hij dan bovenaan
  /// in plaats van het icoon: hij loodst de trainer door de intro.
  final String? daan;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final daan = this.daan;
    if (daan != null && AssistjeDesign.isNextOf(context)) {
      return IntroStage(daan: daan, tint: tint);
    }
    // Align: in een ListView zou het vlak anders de hele breedte pakken.
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: _badge(context, t),
    );
  }

  Widget _badge(BuildContext context, AssistjeTokens t) {
    final drawn = glyph != null && AssistjeDesign.isNextOf(context);
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        // De tekening heeft zijn eigen kleuren: een rustig vlak eronder,
        // zoals EmptyState.
        color: drawn ? t.raised : t.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(22),
      ),
      alignment: Alignment.center,
      child: _mark(context, icon, glyph, 38, t.primary),
    );
  }
}

/// Kop en uitleg van een intro-stap.
class IntroHeading extends StatelessWidget {
  const IntroHeading({
    super.key,
    required this.title,
    required this.body,
    this.withDaan = false,
  });

  final String title;
  final String body;

  /// Daan praat al boven de kop (nieuwe stijl): dan geen uitleg eronder.
  final bool withDaan;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AssistjeDesign.isNextOf(context)
              // Zoals DoorHeadline bij het aanmelden, iets kleiner.
              ? const TextStyle(
                  fontSize: 30,
                  height: 1.05,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                  color: AssistjeDesign.ink,
                )
              : TextStyle(
                  fontSize: 28,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: t.ink,
                ),
        ),
        if (!(withDaan && AssistjeDesign.isNextOf(context))) ...[
          const SizedBox(height: 10),
          Text(
            body,
            style: TextStyle(
              fontSize: 16,
              height: 1.4,
              color: AssistjeDesign.isNextOf(context)
                  ? AssistjeDesign.ink
                  : t.inkSoft,
            ),
          ),
        ],
      ],
    );
  }
}

/// Een highlight-stap van de intro: wat de app al kan, in drie regels op
/// een kaart (bestaande functies, niets nieuws).
class IntroHighlight extends StatelessWidget {
  const IntroHighlight({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.points,
    this.glyph,
    this.daan,
    this.footer,
    this.tint = IntroTint.grass,
  });

  final IconData icon;
  final GlyphName? glyph;

  /// Zie [IntroBadge.tint]; ook de rondjes achter de tekeningen.
  final IntroTint tint;

  /// Zie [IntroBadge.daan].
  final String? daan;
  final String title;
  final String body;
  final List<IntroPoint> points;

  /// Onder de kaart, bijv. de uitkomst van de meldingenvraag.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      children: [
        IntroBadge(icon: icon, glyph: glyph, daan: daan, tint: tint),
        const SizedBox(height: 22),
        IntroHeading(title: title, body: body, withDaan: daan != null),
        const SizedBox(height: 22),
        if (AssistjeDesign.isNextOf(context))
          IntroStickerCard(
            child: Column(
              children: [
                for (var i = 0; i < points.length; i++) ...[
                  if (i > 0) Divider(height: 22, color: t.lineSoft),
                  Row(
                    children: [
                      IntroDisc(
                        color: tint.color(context),
                        child: _mark(
                          context,
                          points[i].icon,
                          points[i].glyph,
                          20,
                          t.primary,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          points[i].text,
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.35,
                            fontWeight: FontWeight.w500,
                            color: t.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          )
        else
          AppCard(
            child: Column(
              children: [
                for (var i = 0; i < points.length; i++) ...[
                  if (i > 0) Divider(height: 24, color: t.lineSoft),
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: t.raised,
                          borderRadius: BorderRadius.circular(
                            AssistjeTokens.radiusXl,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: _mark(
                          context,
                          points[i].icon,
                          points[i].glyph,
                          22,
                          t.primary,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          points[i].text,
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.35,
                            color: t.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        if (footer != null) ...[const SizedBox(height: 16), footer!],
      ],
    );
  }
}

/// De kleur van een intro-stap in de nieuwe stijl.
enum IntroTint {
  grass,
  peach,
  ice,
  sun;

  Color color(BuildContext context) {
    final design = AssistjeDesign.of(context);
    return switch (this) {
      IntroTint.grass => design.field,
      IntroTint.peach => AssistjeDesign.peach,
      IntroTint.ice => design.iceField,
      IntroTint.sun => AssistjeDesign.sun,
    };
  }
}

/// De kop van een intro-stap in de nieuwe stijl: Daan op het veld met zijn
/// gele ballon, net als bij het aanmelden. [tint] kleurt de rondjes op de
/// kaart eronder.
class IntroStage extends StatelessWidget {
  const IntroStage({super.key, required this.daan, required this.tint});

  final String daan;
  final IntroTint tint;

  @override
  Widget build(BuildContext context) => PresenterSays(
    key: const ValueKey('intro-stage'),
    text: daan,
    size: 76,
    fill: AssistjeDesign.sun,
  );
}

/// Een witte stickerkaart: inkrand, ronding en de harde schaduw (in het
/// donker de haarlijn, zoals elke kaart).
class IntroStickerCard extends StatelessWidget {
  const IntroStickerCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AssistjeDesign.stickerRadius),
        boxShadow: design.hardShadow,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AssistjeDesign.stickerRadius),
        border: design.dark
            ? Border.all(color: t.lineSoft)
            : Border.all(
                color: AssistjeDesign.ink,
                width: AssistjeDesign.stickerBorder,
              ),
      ),
      padding: padding,
      child: child,
    );
  }
}

/// Een rondje in de kleur van de stap met een inkring, achter een tekening
/// of een cijfer.
class IntroDisc extends StatelessWidget {
  const IntroDisc({
    super.key,
    required this.color,
    required this.child,
    this.size = 42,
  });

  final Color color;
  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: AssistjeDesign.ink, width: 1.5),
    ),
    child: child,
  );
}
