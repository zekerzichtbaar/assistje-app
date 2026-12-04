import 'package:flutter/material.dart';

import '../../../../core/widgets/widgets.dart';

/// De getekende variant per titel- of prestatiesleutel (`TITLE_GLYPH` in
/// `Components/TitleIcon.tsx`).
const Map<String, GlyphName> titleGlyphs = {
  // Titels (TitlesService)
  'topscorer': GlyphName.crown,
  'mvp': GlyphName.goat,
  'streak': GlyphName.fire,
  'trainingsbeest': GlyphName.muscle,
  'ijzeren_man': GlyphName.shield,
  'vuurwerk': GlyphName.sparkle,
  'sven_van_beek': GlyphName.oops,
  'stamgast': GlyphName.shirt,
  'op_dreef': GlyphName.rocket,
  'boetekoning': GlyphName.coins,
  'bankzitter': GlyphName.bench,
  'puntenmachine': GlyphName.target,
  'ace_koning': GlyphName.volleyball,
  'muurtje': GlyphName.shield,
  // Prestaties (AchievementsService)
  'hattrick_hero': GlyphName.medal,
  'geitje': GlyphName.goat,
  'motm': GlyphName.medal,
  'flag_and_pennant': GlyphName.flag,
  'eager_beast': GlyphName.fire,
  'ghost': GlyphName.ghost,
  'big_stack_bully': GlyphName.coins,
  'the_wall': GlyphName.shield,
  'slager': GlyphName.card,
  'training_tiger': GlyphName.muscle,
};

/// Het icoon van een titel of prestatie in de nieuwe stijl
/// (`TitleIcon.tsx`): de tekening als de sleutel er een heeft, anders de
/// emoji die de server meestuurt.
///
/// Afwijking van het web: de presentator (Daan) op de Bankzitter zit nog
/// niet in de app; daar staat het bankje.
class TitleIcon extends StatelessWidget {
  const TitleIcon({
    super.key,
    required this.titleKey,
    this.emoji = '',
    this.size = 26,
    this.muted = false,
  });

  final String titleKey;
  final String emoji;
  final double size;

  /// Nog niemand: de stille variant van de tekening.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final glyph = titleGlyphs[titleKey];
    if (glyph != null) {
      return Glyph(
        glyph,
        key: ValueKey('title-glyph-$titleKey'),
        size: size,
        tone: muted ? GlyphTone.quiet : GlyphTone.color,
      );
    }
    final text = Text(
      emoji,
      style: TextStyle(fontSize: size * 0.85, height: 1),
    );
    return muted ? Opacity(opacity: 0.3, child: text) : text;
  }
}
