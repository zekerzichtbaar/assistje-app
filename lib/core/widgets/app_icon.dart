import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme/assistje_design.dart';
import 'glyph.dart';

/// Een icoon met karakter: in de nieuwe stijl de getekende [Glyph] die bij
/// het Phosphor-icoon hoort ([glyphForIcon]), anders het Phosphor-icoon
/// zelf. Zo krijgt elk scherm dezelfde getekende iconen zonder dat elke
/// aanroep een eigen glyph hoeft door te geven.
///
/// Alleen voor iconen met betekenis (kopjes, lege schermen, meldingen,
/// keuzes). Kleine functionele iconen (potlood, prullenbak, pijltjes,
/// sluiten) blijven gewoon [Icon]: die staan ook niet in [glyphForIcon].
class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.size = 20, this.color, this.glyph});

  final IconData icon;

  /// De maat van het Phosphor-icoon; de tekening wordt iets groter
  /// ([glyphSizeFor]) omdat hij binnen zijn vlak meer lucht heeft.
  final double size;
  final Color? color;

  /// Een vaste tekening, wint van [glyphForIcon].
  final GlyphName? glyph;

  /// Hoe groot de tekening wordt naast een Phosphor-icoon van [size].
  static double glyphSizeFor(double size) => (size * 1.25).roundToDouble();

  @override
  Widget build(BuildContext context) {
    final drawn = AssistjeDesign.isNextOf(context)
        ? glyph ?? glyphForIcon(icon)
        : null;
    if (drawn != null) return Glyph(drawn, size: glyphSizeFor(size));
    return Icon(icon, size: size, color: color);
  }
}

/// De getekende tegenhanger van een Phosphor-icoon met karakter, of `null`
/// als het een functioneel icoon is (of er geen tekening bij past).
GlyphName? glyphForIcon(IconData icon) => _glyphs[icon];

final Map<IconData, GlyphName> _glyphs = {
  for (final (icons, glyph) in _table)
    for (final icon in icons) icon: glyph,
};

/// Per tekening de Phosphor-iconen (alle gewichten) die erbij horen.
final List<(List<IconData>, GlyphName)> _table = [
  (_all(PhosphorIcons.trophy), GlyphName.trophy),
  (_all(PhosphorIcons.medal), GlyphName.medal),
  (_all(PhosphorIcons.crown), GlyphName.crown),
  (_all(PhosphorIcons.ranking), GlyphName.ranking),
  (_all(PhosphorIcons.listNumbers), GlyphName.poule),
  (_all(PhosphorIcons.soccerBall), GlyphName.football),
  (_all(PhosphorIcons.hockey), GlyphName.hockey),
  (_all(PhosphorIcons.volleyball), GlyphName.volleyball),
  (_all(PhosphorIcons.basketball), GlyphName.korfball),
  (_all(PhosphorIcons.courtBasketball), GlyphName.court),
  (_all(PhosphorIcons.target), GlyphName.target),
  (_all(PhosphorIcons.strategy), GlyphName.tactics),
  (_all(PhosphorIcons.shuffle), GlyphName.shuffle),
  (_all(PhosphorIcons.flag), GlyphName.flag),
  (_all(PhosphorIcons.flagCheckered), GlyphName.flag),
  (_all(PhosphorIcons.chartBar), GlyphName.chart),
  (
    [
      ..._all(PhosphorIcons.calendarBlank),
      ..._all(PhosphorIcons.calendar),
      ..._all(PhosphorIcons.calendarDots),
      ..._all(PhosphorIcons.calendarCheck),
      ..._all(PhosphorIcons.calendarX),
    ],
    GlyphName.agenda,
  ),
  (_all(PhosphorIcons.calendarPlus), GlyphName.calendarPlus),
  (
    [..._all(PhosphorIcons.users), ..._all(PhosphorIcons.usersThree)],
    GlyphName.team,
  ),
  (
    [..._all(PhosphorIcons.piggyBank), ..._all(PhosphorIcons.money)],
    GlyphName.piggy,
  ),
  (
    [..._all(PhosphorIcons.coins), ..._all(PhosphorIcons.currencyEur)],
    GlyphName.coins,
  ),
  (
    [..._all(PhosphorIcons.island), ..._all(PhosphorIcons.airplaneTilt)],
    GlyphName.vacation,
  ),
  (
    [
      ..._all(PhosphorIcons.ambulance),
      ..._all(PhosphorIcons.firstAid),
      ..._all(PhosphorIcons.firstAidKit),
    ],
    GlyphName.injury,
  ),
  (_all(PhosphorIcons.cake), GlyphName.cake),
  (_all(PhosphorIcons.gift), GlyphName.gift),
  (_all(PhosphorIcons.confetti), GlyphName.party),
  (
    [..._all(PhosphorIcons.megaphone), ..._all(PhosphorIcons.megaphoneSimple)],
    GlyphName.megaphone,
  ),
  (_all(PhosphorIcons.clipboardText), GlyphName.clipboard),
  (_all(PhosphorIcons.car), GlyphName.car),
  (_all(PhosphorIcons.bicycle), GlyphName.bike),
  (_all(PhosphorIcons.scroll), GlyphName.scroll),
  (_all(PhosphorIcons.rocket), GlyphName.rocket),
  (_all(PhosphorIcons.broom), GlyphName.broom),
  (
    [
      ..._all(PhosphorIcons.bell),
      ..._all(PhosphorIcons.bellRinging),
      ..._all(PhosphorIcons.bellSimple),
    ],
    GlyphName.bell,
  ),
  (_all(PhosphorIcons.mapPin), GlyphName.pin),
  (_all(PhosphorIcons.lightbulb), GlyphName.lightbulb),
  (_all(PhosphorIcons.handshake), GlyphName.handshake),
  (_all(PhosphorIcons.fire), GlyphName.fire),
  (_all(PhosphorIcons.binoculars), GlyphName.binoculars),
  (_all(PhosphorIcons.wrench), GlyphName.wrench),
  (
    [
      ..._all(PhosphorIcons.toolbox),
      ..._all(PhosphorIcons.gear),
      ..._all(PhosphorIcons.gearSix),
    ],
    GlyphName.toolbox,
  ),
  (
    [..._all(PhosphorIcons.tShirt), ..._all(PhosphorIcons.washingMachine)],
    GlyphName.shirt,
  ),
  (
    [
      ..._all(PhosphorIcons.timer),
      ..._all(PhosphorIcons.alarm),
      ..._all(PhosphorIcons.hourglass),
    ],
    GlyphName.timer,
  ),
  (_all(PhosphorIcons.ticket), GlyphName.ticket),
  (_all(PhosphorIcons.orange), GlyphName.orange),
  (_all(PhosphorIcons.key), GlyphName.key),
  (_all(PhosphorIcons.forkKnife), GlyphName.food),
  (_all(PhosphorIcons.drop), GlyphName.drop),
  (_all(PhosphorIcons.cookie), GlyphName.cookie),
  (_all(PhosphorIcons.coffee), GlyphName.coffee),
  (_all(PhosphorIcons.beerStein), GlyphName.beer),
  (
    [..._all(PhosphorIcons.shield), ..._all(PhosphorIcons.shieldCheck)],
    GlyphName.shield,
  ),
  (_all(PhosphorIcons.sealCheck), GlyphName.seal),
  (_all(PhosphorIcons.star), GlyphName.sparkle),
  (
    [..._all(PhosphorIcons.phone), ..._all(PhosphorIcons.deviceMobile)],
    GlyphName.phone,
  ),
  (_all(PhosphorIcons.checkSquare), GlyphName.done),
  // Er ging iets mis / er is niets: het geschrokken gezichtje.
  (
    [
      ..._all(PhosphorIcons.warningCircle),
      ..._all(PhosphorIcons.warning),
      ..._all(PhosphorIcons.wifiSlash),
      ..._all(PhosphorIcons.question),
      ..._all(PhosphorIcons.bug),
    ],
    GlyphName.oops,
  ),
];

/// Hetzelfde icoon in alle gewichten.
List<IconData> _all(PhosphorIconData Function([PhosphorIconsStyle]) icon) => [
  for (final style in PhosphorIconsStyle.values) icon(style),
];
