import 'package:flutter/material.dart';

/// Welke vormgeving het actieve team heeft: `Team.design` uit `/api/v1/me`,
/// per team gezet in de console van vogels3 (`teams.design`).
///
/// - [classic]: de vormgeving zoals de app hem altijd had.
/// - [next]: de stickertaal van de webapp (vogels3-commit `6c4c70f0` e.v.):
///   inkranden, harde schaduw, Archivo, de agendarijen van ontwerp B4.
enum AppDesign {
  classic,
  next;

  /// Onbekende of lege waarde = klassiek, net als `TeamResource` in vogels3.
  static AppDesign parse(String? value) =>
      value == 'next' ? AppDesign.next : AppDesign.classic;
}

/// De stickertokens als [ThemeExtension], naast `AssistjeTokens`.
///
/// Widgets die per vormgeving verschillen lezen `AssistjeDesign.of(context)`
/// en vertakken op [isNext]; een teamwissel bouwt het thema opnieuw en zet de
/// hele boom om zonder herstart.
///
/// Bron: `resources/js/lib/buttonStyles.ts`, `tailwind.config.js` en
/// `resources/css/app.css` in vogels3.
@immutable
class AssistjeDesign extends ThemeExtension<AssistjeDesign> {
  const AssistjeDesign({required this.design, required this.dark});

  final AppDesign design;

  /// Donker thema. In het donker vallen inkt en harde schaduw weg (board
  /// "B4 · Donkere modus"): dan een dunne lichte rand, of bij primary alleen
  /// de clubkleur.
  final bool dark;

  bool get isNext => design == AppDesign.next;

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

  /// De gekozen tinten van de drie RSVP-rondjes (licht).
  static const Color chosenPresent = Color(0xFFD3F8E2);
  static const Color chosenAbsent = Color(0xFFFFE1DE);
  static const Color chosenWatching = Color(0xFFD9F6FB);

  /// Danger: nooit vol rood (botst met rode clubs), alleen rode letters.
  static const Color dangerText = Color(0xFFB91C1C); // red-700
  static const Color dangerTextDark = Color(0xFFFF9D94);

  /// Ronding van knoppen met een label (`rounded-xl`).
  static const double buttonRadius = 12;

  /// Ronding en randdikte van een stickerkaart (wedstrijdveld).
  static const double stickerRadius = 20;
  static const double stickerBorder = 2;

  /// Hoe ver de harde inkschaduw onder een sticker uitsteekt (onder de rand).
  static const double stickerDrop = 1;

  /// De rand van een stickerknop in deze modus.
  Color stickerBorderColor(Color darkLine) => dark ? darkLine : ink;

  /// De harde schaduw `0 2px 0 #0c120d`; in het donker geen schaduw.
  List<BoxShadow> get hardShadow => dark
      ? const []
      : const [BoxShadow(color: ink, offset: Offset(0, stickerDrop))];

  Color get field => dark ? grassDark : grass;
  Color get fieldStripe => dark ? grassDarkStripe : grassStripe;
  Color get iceField => dark ? iceDark : ice;
  Color get iceFieldStripe => dark ? iceDarkStripe : iceStripe;

  static AssistjeDesign of(BuildContext context) =>
      Theme.of(context).extension<AssistjeDesign>() ??
      const AssistjeDesign(design: AppDesign.classic, dark: false);

  /// Kort: is de nieuwe stijl actief?
  static bool isNextOf(BuildContext context) => of(context).isNext;

  @override
  AssistjeDesign copyWith({AppDesign? design, bool? dark}) =>
      AssistjeDesign(design: design ?? this.design, dark: dark ?? this.dark);

  @override
  AssistjeDesign lerp(covariant AssistjeDesign? other, double t) =>
      t < 0.5 || other == null ? this : other;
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
