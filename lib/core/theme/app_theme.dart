import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../widgets/striped_background.dart';
import 'assistje_design.dart';
import 'assistje_tokens.dart';
import 'sport_ground.dart';
import 'team_color.dart';

/// Bouwt de licht- en donker-[ThemeData] uit een teamkleur.
///
/// Material 3 als basis; de Assistje-tokens zitten erin als [AssistjeTokens]
/// en bepalen de [ColorScheme]-rollen die Material-widgets zelf gebruiken.
/// In donker wordt de opgetilde teamkleur gebruikt (`liftForDark`), precies
/// zoals app.css tussen `--color-primary-light` en `-dark` kiest.
abstract final class AppTheme {
  static const String fontFamily = 'Figtree';

  /// [fieldVariant]: `field_variant` uit het sportprofiel, voor de
  /// ondergrond van het wedstrijdveld ([SportGround]).
  static ThemeData light(String? teamColorHex, {Object? fieldVariant}) {
    final palette = TeamPalette.fromHex(teamColorHex);
    return _build(
      Brightness.light,
      AssistjeTokens.light(
        primary: palette.light,
        primaryContrast: palette.lightContrast,
      ),
      AssistjeDesign(dark: false, sport: SportGround.of(fieldVariant)),
    );
  }

  static ThemeData dark(String? teamColorHex, {Object? fieldVariant}) {
    final palette = TeamPalette.fromHex(teamColorHex);
    final tokens = AssistjeTokens.dark(
      primary: palette.dark,
      primaryContrast: palette.darkContrast,
    );
    return _build(
      Brightness.dark,
      tokens,
      AssistjeDesign(
        dark: true,
        daylight: light(teamColorHex, fieldVariant: fieldVariant),
        sport: SportGround.of(fieldVariant),
      ),
    );
  }

  static ThemeData _build(
    Brightness brightness,
    AssistjeTokens t,
    AssistjeDesign d,
  ) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: t.primary,
          brightness: brightness,
        ).copyWith(
          primary: t.primary,
          onPrimary: t.primaryContrast,
          surface: t.surface,
          onSurface: t.ink,
          onSurfaceVariant: t.muted,
          surfaceContainerLowest: t.surface,
          surfaceContainerLow: t.raised,
          surfaceContainer: t.raised,
          surfaceContainerHigh: t.raised,
          surfaceContainerHighest: t.track,
          outline: t.line,
          outlineVariant: t.lineSoft,
        );

    // De Scaffolds zijn doorzichtig, zodat de grond onder elke pagina
    // ([StripedPageTransitionsBuilder]) zichtbaar is.
    const scaffold = Colors.transparent;

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: scaffold,
      canvasColor: t.surface,
      dividerColor: t.line,
      splashFactory: _isCupertino ? NoSplash.splashFactory : null,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS: StripedPageTransitionsBuilder(
            CupertinoPageTransitionsBuilder(),
          ),
          TargetPlatform.android: StripedPageTransitionsBuilder(
            FadeForwardsPageTransitionsBuilder(),
          ),
        },
      ),
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: brightness,
        primaryColor: t.primary,
        scaffoldBackgroundColor: scaffold,
      ),
      extensions: [t, d],
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: t.ink,
        displayColor: t.ink,
        fontFamily: fontFamily,
      ),
      // Eén vorm voor elk invoerveld: een wit vakje met afgeronde hoek en
      // dunne lijn, zoals de datum- en tijdvelden. Zonder dit valt een veld
      // zonder eigen rand terug op het Android-streepje.
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        // Warm wit (`#fffefa`) op de witte kaart.
        fillColor: t.raised,
        hintStyle: TextStyle(color: t.muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        // Bord Inloggen: inkrand en ronding 14, focus in de clubkleur.
        border: _stickerField(AssistjeDesign.ink),
        enabledBorder: _stickerField(AssistjeDesign.ink),
        disabledBorder: _stickerField(AssistjeDesign.dashedLine),
        focusedBorder: _stickerField(t.primary),
        errorBorder: _stickerField(_errorRed),
        focusedErrorBorder: _stickerField(_errorRed),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: t.primaryText),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: t.surface,
        foregroundColor: t.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: t.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AssistjeTokens.radius2xl),
          side: BorderSide(color: t.surfaceHairline),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: t.primary,
          foregroundColor: t.primaryContrast,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
          ),
        ),
      ),
    );
  }

  /// Foutrand van een veld (red-600, zoals `StatusColors.red600`).
  static const _errorRed = Color(0xFFDC2626);

  /// Het invoerveld als sticker: inkrand 2,5, ronding 14 (zonder schaduw:
  /// je tikt erin, maar het ligt in de kaart).
  static OutlineInputBorder _stickerField(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
    borderSide: BorderSide(color: color, width: AssistjeDesign.stickerBorder),
  );

  static bool get _isCupertino =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;
}

/// Native scrollgedrag per platform: bounce op iOS, clamp + glow op Android.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    switch (getPlatform(context)) {
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        );
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
        return const ClampingScrollPhysics();
    }
  }
}
