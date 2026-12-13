import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../auth/presentation/widgets/door_board.dart';
import 'intro_board.dart';

/// Eén regel op een highlight-kaart: icoon + korte zin.
class IntroPoint {
  const IntroPoint(this.icon, this.text, {this.glyph});

  final IconData icon;
  final String text;

  /// De getekende versie; wint van [icon].
  final GlyphName? glyph;
}

/// De tekening, anders het Phosphor-icoon.
Widget _mark(IconData icon, GlyphName? glyph, double size, Color color) =>
    glyph != null
    ? Glyph(glyph, size: size + 6)
    : PhosphorIcon(icon, size: size, color: color);

/// Bovenaan een intro-stap: Daan die praat ([daan]), anders een groot icoon
/// in een vlak. Het icoon staat alleen nog in de sheet na een aan- of
/// afmelding in het donker; de intro's laten Daan altijd praten.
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

  /// De kleur van het stickervlak.
  final IntroTint tint;

  /// Wat Daan op deze stap zegt. Hij staat dan bovenaan
  /// in plaats van het icoon: hij loodst je door de intro.
  final String? daan;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final daan = this.daan;
    if (daan != null) {
      return IntroStage(daan: daan, tint: tint);
    }
    // Align: in een ListView zou het vlak anders de hele breedte pakken.
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: _badge(context, t),
    );
  }

  Widget _badge(BuildContext context, AssistjeTokens t) {
    final drawn = glyph != null;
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
      child: _mark(icon, glyph, 38, t.primary),
    );
  }
}

/// Kop en uitleg (de sheet na een aan- of afmelding, in het donker). De
/// intro zelf gebruikt de kop van de deur ([DoorBoardHeading]) in zijn kaart.
class IntroHeading extends StatelessWidget {
  const IntroHeading({
    super.key,
    required this.title,
    required this.body,
    this.withDaan = false,
  });

  final String title;
  final String body;

  /// Daan praat al boven de kop: dan geen uitleg eronder.
  final bool withDaan;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          // Zoals DoorHeadline bij het aanmelden, iets kleiner.
          style: const TextStyle(
            fontSize: 30,
            height: 1.05,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
            color: AssistjeDesign.ink,
          ),
        ),
        if (!withDaan) ...[
          const SizedBox(height: 10),
          Text(
            body,
            style: const TextStyle(
              fontSize: 16,
              height: 1.4,
              color: AssistjeDesign.ink,
            ),
          ),
        ],
      ],
    );
  }
}

/// Een highlight-stap van de intro: wat de app al kan, in drie regels op
/// een kaart (bestaande functies, niets nieuws).
///
/// Daan praat bovenaan op het veld (regel 6); de kop en de punten liggen in
/// één witte kaart met inkrand en zonder schaduw (alleen informerend,
/// regel 2), met stippellijnen ertussen.
class IntroHighlight extends StatelessWidget {
  const IntroHighlight({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.points,
    this.glyph,
    this.daan,
    this.daanKey,
    this.tint = IntroTint.grass,
  });

  final IconData icon;
  final GlyphName? glyph;

  /// Zie [IntroBadge.tint]; ook de rondjes achter de tekeningen.
  final IntroTint tint;

  /// Zie [IntroBadge.daan]. Zonder Daan staat [body] onder de kop.
  final String? daan;

  /// Een key om wat Daan zegt, bijv. de uitkomst van de meldingenvraag.
  final Key? daanKey;
  final String title;
  final String body;
  final List<IntroPoint> points;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return ListView(
      padding: introStepPadding,
      children: [
        KeyedSubtree(
          key: daanKey,
          child: IntroBadge(icon: icon, glyph: glyph, daan: daan, tint: tint),
        ),
        const SizedBox(height: 18),
        IntroStickerCard(
          key: const ValueKey('intro-points'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DoorBoardHeading(title: title, text: daan == null ? body : null),
              for (final point in points) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: StickerDivider(),
                ),
                Row(
                  children: [
                    IntroDisc(
                      color: tint.color(context),
                      child: _mark(point.icon, point.glyph, 20, t.primary),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        point.text,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                          color: AssistjeDesign.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// De kleur van een intro-stap (regel 3 van het stickervel: kleur is een
/// soort).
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

/// De kop van een intro-stap: Daan op het veld met zijn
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

/// De witte kaart van een intro-stap, zoals de kaart van de deur (inkrand
/// 1,5, ronding 24) maar zonder schaduw: hij informeert alleen (regel 2).
/// Wat erin tikbaar is, heeft zelf een schaduw.
class IntroStickerCard extends StatelessWidget {
  const IntroStickerCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 22, 20, 20),
  });

  final Widget child;
  final EdgeInsets padding;

  static const double radius = DoorBoardCard.radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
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
      border: Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
      ),
    ),
    child: child,
  );
}
