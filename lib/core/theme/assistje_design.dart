import 'package:flutter/material.dart';

import 'sport_ground.dart';

/// De stickertokens als [ThemeExtension], naast `AssistjeTokens`.
///
/// Licht en donker hebben dezelfde vorm: dezelfde stickers met een inkrand en
/// een harde schaduw, alleen met het licht uit ("avondwedstrijd"). De vlakken
/// en letters wisselen mee via `AssistjeTokens`; de gekleurde stickers (zon,
/// gras, de RSVP-tinten) houden hun kleur, met inkt erop. Voor een letter op
/// een vlak dat beide kan zijn: [inkOn].
///
/// Bron: `resources/js/lib/buttonStyles.ts`, `tailwind.config.js` en
/// `resources/css/app.css` in vogels3.
@immutable
class AssistjeDesign extends ThemeExtension<AssistjeDesign> {
  const AssistjeDesign({
    required this.dark,
    this.daylight,
    this.sport = SportGround.football,
  });

  /// Donker thema. Alleen voor kleuren: de indeling en de maten zijn in beide
  /// thema's gelijk.
  final bool dark;

  /// Het lichte thema, voor een gekleurde sticker in het donker (zie
  /// `Daylight`); `null` in het lichte thema zelf.
  final ThemeData? daylight;

  /// De ondergrond van het wedstrijdveld bij de sport van het actieve team.
  final SportGround sport;

  /// De lichte letter op een donker vlak (`ink` van de donkere tokens).
  static const Color paper = Color(0xFFF3F6EE);

  /// Inkt of [paper], wat op [fill] leesbaar is: inkt op een gekleurde of
  /// witte sticker, licht op een vlak in het donker.
  static Color inkOn(Color fill) => isSticker(fill) ? ink : paper;

  /// Is [fill] een lichte sticker (geel, gras, wit, …), waar inkt op hoort?
  /// Een (half) doorzichtig vlak telt niet.
  static bool isSticker(Color fill) =>
      fill.a > 0.5 && fill.computeLuminance() > 0.3;

  /// De inkt van de stickertaal (`#0c120d`): randen, harde schaduw, cijfers.
  static const Color ink = Color(0xFF0C120D);

  /// Assistje-groen: het wedstrijdveld en de "aanwezig"-tel.
  static const Color grass = Color(0xFF61F6A9);
  static const Color grassStripe = Color(0xFF59EF9F);
  static const Color grassDark = Color(0xFF45D18B);
  static const Color grassDarkStripe = Color(0xFF3EC683);

  /// Geel van assistje.nl (de denkwolkjes): de winnaar van het rad.
  static const Color sun = Color(0xFFFFFF87);

  /// Perzik en lila van assistje.nl (de denkwolkjes): het rad.
  static const Color peach = Color(0xFFFFC787);
  static const Color lilac = Color(0xFFDACFF4);

  /// IJsblauw van assistje.nl (`--tile-cyan`): het veld in de winterstop,
  /// zodat "geen voetbal" niet op een wedstrijd lijkt.
  static const Color ice = Color(0xFF95FEFF);
  static const Color iceStripe = Color(0xFF88F4F6);
  static const Color iceDark = Color(0xFF4FC9CF);
  static const Color iceDarkStripe = Color(0xFF48BEC4);

  /// Koraal van de ongelezen-badge op de bel (borden Agenda, Boetepot):
  /// met inkt erop, dus geen alarmrood.
  static const Color badge = Color(0xFFFF6B5E);

  /// De stippellijn tussen rijen in een groep (`.fld` op het bord Profiel):
  /// inkt op 35 %.
  static const Color dashedLine = Color(0x590C120D);

  /// De gekozen tinten van de drie RSVP-rondjes (licht).
  static const Color chosenPresent = Color(0xFFD3F8E2);
  static const Color chosenAbsent = Color(0xFFFFE1DE);
  static const Color chosenWatching = Color(0xFFD9F6FB);

  /// Danger: nooit vol rood (botst met rode clubs), alleen rode letters.
  static const Color dangerText = Color(0xFFB91C1C); // red-700
  static const Color dangerTextDark = Color(0xFFFFB4AC);

  /// Groene letters in licht (bord Boetepot): aanwezig, gedaan, betaald of
  /// de pot in. Leesbaar op [chosenPresent] en wit.
  static const Color gainInk = Color(0xFF0D5C34);

  /// Rode letters in licht (bord Boetepot): afwezig, staat nog open of de
  /// pot uit. Donkerder dan [dangerText], leesbaar op [chosenAbsent] en wit.
  static const Color owedInk = Color(0xFF8F1010);

  /// De maten van het stickervel (`ontwerp/Main.dc.html`, "De sticker"):
  /// rand 1,5 inkt (het bord zegt 2,5; dunner op verzoek), ronding 18 voor
  /// een kaart en 14 voor een knop.
  static const double stickerBorder = 1.5;
  static const double cardRadius = 18;
  static const double buttonRadius = 14;

  /// De harde schaduw recht naar beneden, zonder blur, zoals op de site:
  /// 3 onder een kaart, 2 onder een knop, 1 onder een rondje.
  List<BoxShadow> shadow(StickerLift lift) => [
    BoxShadow(color: ink, offset: Offset(0, lift.depth)),
  ];

  /// Ingedrukt schuift de sticker in zijn schaduw.
  Offset pressedOffset(StickerLift lift) => Offset(0, lift.depth);

  /// Groene, rode en waarschuwende letters direct op een vlak van het thema.
  /// Op een gekleurde sticker de vaste kleuren ([gainInk], [owedInk],
  /// [dangerText]).
  Color get gain => dark ? const Color(0xFF8BEBB4) : gainInk;
  Color get owed => dark ? dangerTextDark : owedInk;
  Color get danger => dark ? dangerTextDark : dangerText;

  /// Het rood van "Uitloggen" en "Verwijderen" in een lijst.
  Color get dangerRed => dark ? dangerTextDark : const Color(0xFFDC2626);

  /// De lege baan van een voortgangsbalk of ring.
  Color get barTrack => dark ? const Color(0xFF1D2B23) : Colors.white;

  /// Een knop of ongekozen keuze: wit, in het donker een tint lichter dan de
  /// kaart eronder (`raised`).
  Color get chip => dark ? const Color(0xFF3C5044) : Colors.white;

  /// Een zachte rand in plaats van inkt: een ongekozen keuze (de
  /// RSVP-rondjes) die niet om aandacht vraagt. De tekening erin draagt het
  /// contrast; pas gekozen krijgt hij inkt en kleur.
  Color get softEdge =>
      dark ? const Color(0x66F3F6EE) : const Color(0xFFBFBAAE);

  /// De rand van een leeg vakje: inkt, in het donker licht en dicht genoeg om
  /// ook op een `raised` vlak te zien (WCAG 1.4.11, 3:1).
  Color get boxEdge => dark ? const Color(0x80F3F6EE) : ink;

  /// De stippellijn op een vlak van het thema.
  Color get dashes => dark ? const Color(0x4DF3F6EE) : dashedLine;

  Color get field => dark ? grassDark : grass;
  Color get fieldStripe => dark ? grassDarkStripe : grassStripe;

  /// Het wedstrijdveld van de sport ([sport]): vlak en patroon.
  Color get pitch => sport.ground(dark: dark);
  CustomPainter get pitchPattern => sport.pattern(dark: dark);

  Color get iceField => dark ? iceDark : ice;
  Color get iceFieldStripe => dark ? iceDarkStripe : iceStripe;

  static AssistjeDesign of(BuildContext context) =>
      Theme.of(context).extension<AssistjeDesign>() ??
      const AssistjeDesign(dark: false);

  @override
  AssistjeDesign copyWith({
    bool? dark,
    ThemeData? daylight,
    SportGround? sport,
  }) => AssistjeDesign(
    dark: dark ?? this.dark,
    daylight: daylight ?? this.daylight,
    sport: sport ?? this.sport,
  );

  @override
  AssistjeDesign lerp(covariant AssistjeDesign? other, double t) =>
      t < 0.5 || other == null ? this : other;
}

/// Hoe hoog een sticker boven de grond ligt: de diepte van zijn schaduw.
enum StickerLift {
  card(3),
  button(2),
  dot(1);

  const StickerLift(this.depth);

  final double depth;
}

/// De twee sportletters van de nieuwe stijl (`font-wide`, `font-cond`).
///
/// Alleen voor cijfers en korte hoofdletterlabels (dagkop, tijd, stand),
/// nooit lopende tekst.
abstract final class DesignType {
  /// Archivo Black (`font-wide`): dagnummer, kopjes in de stickertaal.
  static TextStyle wide({double? fontSize, Color? color, double? height}) =>
      TextStyle(
        fontFamily: 'ArchivoBlack',
        fontWeight: FontWeight.w900,
        fontSize: fontSize,
        color: color,
        height: height,
      );

  /// Archivo Narrow (`font-cond`), variabel: de gewichtsas wordt gezet met
  /// [FontVariation] zodat 600/700 echt smaller-zwaar rendert.
  static TextStyle cond({
    double? fontSize,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
    double? height,
    double? letterSpacing,
  }) => TextStyle(
    fontFamily: 'ArchivoNarrow',
    fontWeight: fontWeight,
    fontVariations: [FontVariation.weight(fontWeight.value.toDouble())],
    fontSize: fontSize,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );
}
