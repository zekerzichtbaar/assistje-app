import 'package:flutter/material.dart';

/// De stickertokens als [ThemeExtension], naast `AssistjeTokens`.
///
/// Widgets lezen `AssistjeDesign.of(context)` voor inkt, harde schaduw en het
/// veld; in het donker vallen inkt en schaduw weg.
///
/// Bron: `resources/js/lib/buttonStyles.ts`, `tailwind.config.js` en
/// `resources/css/app.css` in vogels3.
@immutable
class AssistjeDesign extends ThemeExtension<AssistjeDesign> {
  const AssistjeDesign({required this.dark});

  /// Donker thema. In het donker vallen inkt en harde schaduw weg (board
  /// "B4 · Donkere modus"): dan een dunne lichte rand, of bij primary alleen
  /// de clubkleur.
  final bool dark;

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
  static const Color dangerTextDark = Color(0xFFFF9D94);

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

  /// De ronding in deze modus, voor alles wat ook in het donker tekent: daar
  /// blijven een kaart (16), een knop (12) en een veldkaart (20) zoals ze
  /// waren. De vaste maten hierboven zijn die van het stickervel (licht).
  double get cardCorner => dark ? 16 : cardRadius;
  double get buttonCorner => dark ? 12 : buttonRadius;

  /// Een kaart met een veld of een vlak in kleur erin (wedstrijd, winnaar).
  double get fieldCorner => dark ? 20 : cardRadius;

  /// De rand van een stickerknop in deze modus.
  Color stickerBorderColor(Color darkLine) => dark ? darkLine : ink;

  /// De harde schaduw naar rechtsonder, zonder blur: 4 onder een kaart,
  /// 3 onder een knop, 2 onder een rondje. In het donker geen schaduw, of
  /// met [darkColor] het smalle randje van 1 recht omlaag dat daar al stond.
  List<BoxShadow> shadow(StickerLift lift, {Color? darkColor}) {
    if (dark) {
      return darkColor == null
          ? const []
          : [BoxShadow(color: darkColor, offset: const Offset(0, 1))];
    }
    return [BoxShadow(color: ink, offset: Offset(lift.depth, lift.depth))];
  }

  /// Ingedrukt schuift de sticker in zijn schaduw; in het donker blijft hij
  /// staan.
  Offset pressedOffset(StickerLift lift) =>
      dark ? Offset.zero : Offset(lift.depth, lift.depth);

  Color get field => dark ? grassDark : grass;
  Color get fieldStripe => dark ? grassDarkStripe : grassStripe;
  Color get iceField => dark ? iceDark : ice;
  Color get iceFieldStripe => dark ? iceDarkStripe : iceStripe;

  static AssistjeDesign of(BuildContext context) =>
      Theme.of(context).extension<AssistjeDesign>() ??
      const AssistjeDesign(dark: false);

  @override
  AssistjeDesign copyWith({bool? dark}) =>
      AssistjeDesign(dark: dark ?? this.dark);

  @override
  AssistjeDesign lerp(covariant AssistjeDesign? other, double t) =>
      t < 0.5 || other == null ? this : other;
}

/// Hoe hoog een sticker boven de grond ligt: de diepte van zijn schaduw.
enum StickerLift {
  card(4),
  button(3),
  dot(2);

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
