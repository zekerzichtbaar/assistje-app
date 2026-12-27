import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/sport_ground.dart';
import 'package:assistje/core/theme/team_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Names, clock words and "RUST" are written in ink straight on the match
/// field, across its lines. The a11y meter cannot judge text on a pattern.
void main() {
  for (final sport in SportGround.values) {
    for (final dark in [false, true]) {
      test('ink reads on the ${sport.name} field, dark: $dark', () {
        final ground = sport.ground(dark: dark);
        final stripe = dark
            ? AssistjeDesign.grassDarkStripe
            : AssistjeDesign.grassStripe;
        for (final under in [
          ground,
          if (sport == SportGround.football) stripe,
        ]) {
          final line = Color.alphaBlend(sport.line(dark: dark), under);
          for (final color in [under, line]) {
            expect(
              TeamColor.contrast(AssistjeDesign.ink, color),
              greaterThan(4.5),
            );
          }
        }
      });
    }
  }
}
