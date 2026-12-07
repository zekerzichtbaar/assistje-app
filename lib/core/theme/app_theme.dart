import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'assistje_design.dart';
import 'assistje_tokens.dart';
import 'team_color.dart';

/// Bouwt de licht- en donker-[ThemeData] uit een teamkleur.
///
/// Material 3 als basis; de Assistje-tokens zitten erin als [AssistjeTokens]
/// en bepalen de [ColorScheme]-rollen die Material-widgets zelf gebruiken.
/// In donker wordt de opgetilde teamkleur gebruikt (`liftForDark`), precies
/// zoals app.css tussen `--color-primary-light` en `-dark` kiest.
abstract final class AppTheme {
  static const String fontFamily = 'Figtree';

  /// [design] is de vormgeving van het actieve team (`Team.design`);
  /// klassiek als hij ontbreekt, zodat klassiek precies blijft wat hij was.
  static ThemeData light(
    String? teamColorHex, {
    AppDesign design = AppDesign.classic,
  }) {
    final palette = TeamPalette.fromHex(teamColorHex);
    return _build(
      Brightness.light,
      AssistjeTokens.light(
        primary: palette.light,
        primaryContrast: palette.lightContrast,
      ),
      AssistjeDesign(design: design, dark: false),
    );
  }

  static ThemeData dark(
    String? teamColorHex, {
    AppDesign design = AppDesign.classic,
  }) {
    final palette = TeamPalette.fromHex(teamColorHex);
    final tokens = AssistjeTokens.dark(
      primary: palette.dark,
      primaryContrast: palette.darkContrast,
    );
    return _build(
      Brightness.dark,
      design == AppDesign.next ? _nextDark(tokens) : tokens,
      AssistjeDesign(design: design, dark: true),
    );
  }

  /// Het donkere palet van board "B4 · Donkere modus" (vogels3 app.css,
  /// commit `a0d57907`): zwart met een groene ondertoon in plaats van een
  /// blauwe. Alleen voor de nieuwe stijl.
  static AssistjeTokens _nextDark(AssistjeTokens t) => t.copyWith(
    surface: const Color(0xFF1A211C),
    sunken: const Color(0xFF0F1411),
    raised: const Color(0xFF262E28),
    ink: const Color(0xFFEEF2EA),
    inkSoft: const Color(0xFFCDD4CC),
    muted: const Color(0xFF9AA69C),
    line: const Color(0xFF2C352F),
    lineSoft: const Color(0xFF29312B),
    control: const Color(0xFF2C352F),
    track: const Color(0xFF1D241F),
    surfaceHairline: const Color(0xFF29312B),
  );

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

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: t.sunken,
      canvasColor: t.surface,
      dividerColor: t.line,
      splashFactory: _isCupertino ? NoSplash.splashFactory : null,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: brightness,
        primaryColor: t.primary,
        scaffoldBackgroundColor: t.sunken,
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
        fillColor: t.surface,
        hintStyle: TextStyle(color: t.muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        border: _field(t.line),
        enabledBorder: _field(t.line),
        disabledBorder: _field(t.lineSoft),
        focusedBorder: _field(t.primary, width: 1.5),
        errorBorder: _field(_errorRed),
        focusedErrorBorder: _field(_errorRed, width: 1.5),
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

  static OutlineInputBorder _field(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
        borderSide: BorderSide(color: color, width: width),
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
