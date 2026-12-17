import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/assistje_tokens.dart';
import 'glyph.dart';
import 'presenter.dart';

part 'title_icon_motion.dart';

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

/// Het icoon van een titel of prestatie (`TitleIcon.tsx`): de getekende versie als de sleutel er een heeft,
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

  /// CSS `grayscale(1)`: luminantie-gewogen grijs.
  static const _grayscale = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  /// Kleiner dan dit staat het icoon stil (chips, badges): daar leidt
  /// beweging af in plaats van dat hij iets toevoegt.
  static const _moveFrom = 20.0;

  @override
  Widget build(BuildContext context) {
    final icon = _icon(context);
    if (muted || size < _moveFrom) return icon;
    // De bokaal heeft zijn eigen bewegingsje (de bal gaat het net in).
    if (titleKey == 'sven_van_beek') return icon;
    return _Idle(
      kind: _idleKindFor(titleKey),
      phase: _phaseOf(titleKey),
      size: size,
      child: icon,
    );
  }

  Widget _icon(BuildContext context) {
    // De Bankzitter is het plekje van Daan: hij zat er zelf jaren. Zijn
    // gezicht in het gele rondje, grijs zolang niemand de titel heeft.
    if (titleKey == 'bankzitter') {
      Widget face = PresenterFace(size: size);
      if (muted) {
        face = Opacity(
          opacity: 0.35,
          child: ColorFiltered(colorFilter: _grayscale, child: face),
        );
      }
      return ExcludeSemantics(
        key: const ValueKey('title-presenter'),
        child: face,
      );
    }
    // De Sven van Beek-bokaal (meeste eigen doelpunten): een bal die met
    // een boogje in het eigen net valt.
    if (titleKey == 'sven_van_beek') {
      return OwnGoalIcon(
        key: const ValueKey('title-own-goal'),
        size: size,
        muted: muted,
        moving: size >= _moveFrom,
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
