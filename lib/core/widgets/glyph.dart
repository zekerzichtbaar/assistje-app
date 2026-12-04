import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/assistje_tokens.dart';

part 'glyph_data.dart';

/// De getekende iconen van assistje (vogels3 `Components/Glyph.tsx`): dikke
/// inktlijn, platte kleurvlakken, ronde hoeken. Eén set voor alles met
/// karakter — de tabbalk, verjaardag, blessure, vakantie, diensten, lege
/// schermen. Kleine functionele iconen (potlood, prullenbak, pijltjes)
/// blijven Phosphor.
///
/// De tekeningen staan als SVG in `glyph_data.dart`, gegenereerd uit de
/// web-component, zodat ze gelijk zijn aan het web. De bewegingsjes van de
/// tabbalk (`playing` op het web) zitten er niet in.
enum GlyphName {
  agenda,
  ranking,
  poule,
  football,
  hockey,
  volleyball,
  korfball,
  cake,
  injury,
  vacation,
  beer,
  flag,
  shirt,
  car,
  clipboard,
  coffee,
  piggy,
  team,
  broom,
  bell,
  phone,
  calendarPlus,
  trophy,
  medal,
  target,
  timer,
  tactics,
  party,
  binoculars,
  coins,
  handshake,
  scroll,
  lightbulb,
  megaphone,
  shuffle,
  chart,
  seal,
  fire,
  orange,
  cookie,
  court,
  drop,
  bin,
  bike,
  wrench,
  toolbox,
  key,
  ticket,
  camera,
  gift,
  food,
  shield,
  pin,
  done,
  fries,
  goal,
  crown,
  goat,
  muscle,
  rocket,
  sparkle,
  oops,
  bench,
  ghost,
  card,
}

/// `color`: in kleur met een zwarte lijn, als een stickertje. `quiet`:
/// dezelfde tekening met een gedempte lijn en zonder kleur (niet-actieve
/// tabs).
enum GlyphTone { color, quiet }

/// De bal van de sport als getekend icoon (`SPORT_GLYPH` op het web).
GlyphName? sportGlyph(String? sport) => switch (sport) {
  'football' => GlyphName.football,
  'hockey' => GlyphName.hockey,
  'volleyball' => GlyphName.volleyball,
  'korfball' => GlyphName.korfball,
  _ => null,
};

/// Zoekt een tekening op naam zoals het web hem schrijft (`calendarPlus`).
GlyphName? glyphByName(String? name) {
  if (name == null) return null;
  for (final glyph in GlyphName.values) {
    if (glyph.name == name) return glyph;
  }
  return null;
}

/// Eén getekend icoon.
class Glyph extends StatelessWidget {
  const Glyph(
    this.name, {
    super.key,
    this.size = 24,
    this.tone = GlyphTone.color,
    this.semanticLabel,
  });

  final GlyphName name;
  final double size;
  final GlyphTone tone;

  /// Zonder label is de tekening decoratief (`aria-hidden` op het web).
  final String? semanticLabel;

  static String _hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  @override
  Widget build(BuildContext context) {
    // Op kleine maten een iets stevigere lijn, net als op het web.
    final small = size <= 18;
    final String svg;
    if (tone == GlyphTone.color) {
      svg = (small ? _colorSmall : _color)[name]!;
    } else {
      final t = AssistjeTokens.of(context);
      svg = (small ? _quietSmall : _quiet)[name]!
          .replaceAll('{paper}', _hex(t.surface))
          .replaceAll('{ink}', _hex(t.muted));
    }
    final picture = SvgPicture.string(
      svg,
      width: size,
      height: size,
      clipBehavior: Clip.none,
    );
    if (semanticLabel == null) return ExcludeSemantics(child: picture);
    return Semantics(label: semanticLabel, image: true, child: picture);
  }
}
