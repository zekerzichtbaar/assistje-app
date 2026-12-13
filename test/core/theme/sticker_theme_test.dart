import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// De app heeft één vormgeving: de stickertaal, licht en donker.

void main() {
  test('het thema draagt de stickerextensie', () {
    final light = AppTheme.light('#006837').extension<AssistjeDesign>()!;

    expect(light.dark, isFalse);
    expect(light.shadow(StickerLift.card), isNotEmpty);
  });

  test('donker: het groen-zwarte palet, zonder harde schaduw', () {
    final theme = AppTheme.dark('#006837');
    final tokens = theme.extension<AssistjeTokens>()!;

    expect(tokens.sunken, const Color(0xFF0F1411));
    expect(tokens.surface, const Color(0xFF1A211C));
    expect(
      theme.extension<AssistjeDesign>()!.shadow(StickerLift.card),
      isEmpty,
    );
  });
}
