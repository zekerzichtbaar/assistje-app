import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../session/session_providers.dart';
import 'glyph.dart';
import 'presenter.dart';

/// Per titel- of prestatiesleutel de tekening (`TITLE_GLYPH` in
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
/// (`TitleIcon.tsx`): de getekende versie als de sleutel er een heeft,
/// anders de emoji die de server meestuurt.
///
/// [muted]: nog niemand heeft de titel — de stille variant van de tekening,
/// of een vervaagde grijze emoji.
class TitleIcon extends StatelessWidget {
  const TitleIcon({
    super.key,
    required this.titleKey,
    this.emoji,
    this.size = 26,
    this.muted = false,
  });

  final String titleKey;
  final String? emoji;
  final double size;
  final bool muted;

  static bool _isDemo(BuildContext context) {
    // Los gerenderd, zonder app eromheen: het bankje.
    final scope = context
        .getElementForInheritedWidgetOfExactType<UncontrolledProviderScope>();
    if (scope == null) return false;
    return ProviderScope.containerOf(
          context,
          listen: false,
        ).read(currentMembershipProvider)?.team.isDemo ??
        false;
  }

  /// CSS `grayscale(1)`: luminantie-gewogen grijs.
  static const _grayscale = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    // De Bankzitter is het plekje van de presentator: op een demoteam zit
    // daar Daan, elders het bankje (zoals `App\Support\Presenter`).
    if (titleKey == 'bankzitter' && !muted && _isDemo(context)) {
      return ExcludeSemantics(
        key: const ValueKey('title-presenter'),
        child: Image.asset(
          Presenter.daan.asset,
          width: (size * 0.85).roundToDouble(),
          height: (size * 1.05).roundToDouble(),
          fit: BoxFit.contain,
        ),
      );
    }
    final glyph = titleGlyphs[titleKey];
    if (glyph != null) {
      return Glyph(
        key: ValueKey('title-glyph-$titleKey'),
        glyph,
        size: size,
        tone: muted ? GlyphTone.quiet : GlyphTone.color,
      );
    }
    Widget text = Text(
      emoji ?? '',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: size * 0.85, height: 1),
    );
    if (muted) {
      text = Opacity(
        opacity: 0.3,
        child: ColorFiltered(colorFilter: _grayscale, child: text),
      );
    }
    return ExcludeSemantics(child: text);
  }
}
