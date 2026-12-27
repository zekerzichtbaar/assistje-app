import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

part 'glyph_data.dart';
part 'glyph_motion.dart';
part 'glyph_motion_data.dart';

/// De getekende iconen van assistje (vogels3 `Components/Glyph.tsx`): dikke
/// inktlijn, platte kleurvlakken, ronde hoeken. Eén set voor alles met
/// karakter — de tabbalk, verjaardag, blessure, vakantie, diensten, lege
/// schermen. Kleine functionele iconen (potlood, prullenbak, pijltjes)
/// blijven Phosphor.
///
/// De tekeningen staan als SVG in `glyph_data.dart`, gegenereerd uit de
/// web-component, zodat ze gelijk zijn aan het web. De bewegingsjes van de
/// tabbalk (`playing`) staan per onderdeel in `glyph_motion_data.dart`.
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
  thermometer,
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
    this.playing = false,
  });

  final GlyphName name;
  final double size;
  final GlyphTone tone;

  /// Zonder label is de tekening decoratief (`aria-hidden` op het web).
  final String? semanticLabel;

  /// Speelt het bewegingsje van deze tekening één keer (de bal stuitert, het
  /// podium groeit…), alleen in kleur en als de tekening er een heeft. Om het
  /// opnieuw te spelen: opnieuw opbouwen met een andere key, net als op het
  /// web. Met "beweging beperken" blijft de tekening stil.
  final bool playing;

  /// Heeft deze tekening een bewegingsje?
  static bool canMove(GlyphName name) => _motion.containsKey(name);

  /// Drawings with ink lines that lie outside the coloured part: a pole, a net,
  /// a saucer. On a dark card nothing would be left of them.
  static const _bareLines = {
    GlyphName.flag,
    GlyphName.goal,
    GlyphName.coffee,
    GlyphName.key,
  };
  static final _lit = <String, String>{};
  static final _bareLine = RegExp(
    '<path d="[^"]*" fill="none" stroke="#0c120d" stroke-width="([0-9.]+)"'
    '(?! opacity)[^>]*></path>',
  );

  /// A light edge behind those lines, like the edge of a sticker. Behind and
  /// not instead of: the same drawing can also be on a yellow or white sticker.
  static String _withLight(String svg) {
    final light = [
      for (final line in _bareLine.allMatches(svg))
        line[0]!
            .replaceFirst('stroke="#0c120d"', 'stroke="#f3f6ee"')
            .replaceFirst(
              'stroke-width="${line[1]}"',
              'stroke-width="${double.parse(line[1]!) + 1.8}"',
            ),
    ].join();
    final start = svg.indexOf('>') + 1;
    return svg.replaceRange(start, start, light);
  }

  static String _hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  static String _svgFor(
    BuildContext context,
    GlyphName name,
    double size,
    GlyphTone tone,
  ) {
    // Op kleine maten een iets stevigere lijn, net als op het web.
    final small = size <= 18;
    if (tone == GlyphTone.color) {
      final svg = (small ? _colorSmall : _color)[name]!;
      return AssistjeDesign.of(context).dark && _bareLines.contains(name)
          ? _lit[svg] ??= _withLight(svg)
          : svg;
    }
    final t = AssistjeTokens.of(context);
    return (small ? _quietSmall : _quiet)[name]!
        .replaceAll('{paper}', _hex(t.surface))
        .replaceAll('{ink}', _hex(t.muted));
  }

  @override
  Widget build(BuildContext context) {
    final svg = _svgFor(context, name, size, tone);
    final still = SvgPicture.string(
      svg,
      width: size,
      height: size,
      clipBehavior: Clip.none,
    );
    final scene = _motion[name];
    final picture = playing && tone == GlyphTone.color && scene != null
        ? _MovingGlyph(scene: scene, size: size, still: still)
        : still;
    if (semanticLabel == null) return ExcludeSemantics(child: picture);
    return Semantics(label: semanticLabel, image: true, child: picture);
  }
}

/// Houdt de tekeningen van [names] klaar: in kleur, gedempt en per bewegend
/// onderdeel. Een SVG wordt pas omgezet als hij voor het eerst in beeld komt
/// en is dan een paar frames leeg; daardoor knipperde een tabicoon bij de
/// eerste wissel. Zolang deze (onzichtbare) widget er staat, blijven de
/// plaatjes in het geheugen en staat een [Glyph] er meteen.
class GlyphWarmup extends StatelessWidget {
  const GlyphWarmup(this.names, {super.key, required this.size});

  final Iterable<GlyphName> names;

  /// De maat waarop de tekeningen straks staan (kleine hebben een eigen lijn).
  final double size;

  @override
  Widget build(BuildContext context) {
    final svgs = {
      for (final name in names) ...[
        for (final tone in GlyphTone.values)
          Glyph._svgFor(context, name, size, tone),
        ...?_motion[name]?.svgs,
      ],
    };
    return Offstage(
      child: Stack(
        children: [
          for (final svg in svgs)
            SvgPicture.string(
              svg,
              key: ValueKey(svg),
              width: size,
              height: size,
              clipBehavior: Clip.none,
            ),
        ],
      ),
    );
  }
}
