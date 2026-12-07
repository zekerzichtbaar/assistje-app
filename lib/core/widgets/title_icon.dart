import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:flutter/material.dart';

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

  /// CSS `grayscale(1)`: luminantie-gewogen grijs.
  static const _grayscale = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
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
    // De Sven van Beek-bokaal: het gezichtje wiebelt, net uit balans.
    if (titleKey == 'sven_van_beek' && !muted) {
      return _Wobble(
        child: Glyph(
          key: const ValueKey('title-glyph-sven_van_beek'),
          GlyphName.oops,
          size: size,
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

/// In widgettests staat hij stil: een eindeloze animatie laat
/// `pumpAndSettle` nooit klaar zijn.
final bool _inTest =
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

/// Wiebelt af en toe, als iemand die net de bal in eigen doel tikte: een
/// paar keer heen en weer, dan even stil. Stil bij "beperk beweging".
class _Wobble extends StatefulWidget {
  const _Wobble({required this.child});

  final Widget child;

  @override
  State<_Wobble> createState() => _WobbleState();
}

class _WobbleState extends State<_Wobble> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_inTest || MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      // Het eerste kwart: drie uitdempende wiebels; daarna rust.
      final t = (_controller.value / 0.25).clamp(0.0, 1.0);
      final angle = t >= 1 ? 0.0 : math.sin(t * math.pi * 6) * (1 - t) * 0.22;
      return Transform.rotate(angle: angle, child: child);
    },
  );
}
