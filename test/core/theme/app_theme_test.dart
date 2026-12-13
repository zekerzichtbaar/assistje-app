import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/widgets/striped_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('licht thema gebruikt de clubkleur en de lichte tokens', () {
    final theme = AppTheme.light('#E30613');
    final tokens = theme.extension<AssistjeTokens>()!;

    expect(theme.brightness, Brightness.light);
    expect(theme.colorScheme.primary, const Color(0xFFE30613));
    expect(theme.colorScheme.onPrimary, const Color(0xFFFFFFFF));
    expect(tokens.surface, const Color(0xFFFFFFFF));
    // Het stickervel: crème grond en inkt; de Scaffold is doorzichtig
    // zodat de maaibanen eronder zichtbaar zijn.
    expect(tokens.sunken, const Color(0xFFF6F1E1));
    expect(tokens.ink, const Color(0xFF0C120D));
    expect(theme.scaffoldBackgroundColor, Colors.transparent);
  });

  test('donker thema gebruikt de opgetilde clubkleur en donkere tokens', () {
    final theme = AppTheme.dark('#006837');
    final tokens = theme.extension<AssistjeTokens>()!;

    expect(theme.brightness, Brightness.dark);
    expect(theme.colorScheme.primary, const Color(0xFF13EC86));
    expect(theme.colorScheme.onPrimary, const Color(0xFF000000));
    // Het groen-zwarte palet van board "B4 · Donkere modus".
    expect(tokens.surface, const Color(0xFF1A211C));
    expect(tokens.ink, const Color(0xFFEEF2EA));
  });

  test('iOS krijgt Cupertino-paginaovergangen, met de maaibanen eronder', () {
    final theme = AppTheme.light(null);
    final ios = theme.pageTransitionsTheme.builders[TargetPlatform.iOS];
    expect(ios, isA<StripedPageTransitionsBuilder>());
    expect(
      (ios! as StripedPageTransitionsBuilder).inner,
      isA<CupertinoPageTransitionsBuilder>(),
    );
  });
}
