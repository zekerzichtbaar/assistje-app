import 'package:assistje/core/session/models/team.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// De app is altijd in de nieuwe stijl. `team.design` (klassiek of nieuw, per
// team in de console van vogels3) geldt alleen voor de webapp; de app leest
// hem wel, maar volgt hem niet.

void main() {
  test('Team.design: next, klassiek, ontbrekend en onbekend', () {
    Team team(Object? design) => Team.fromJson({
      'id': 1,
      'name': 'X',
      'slug': 'x',
      'sport': 'football',
      'design': ?design,
    });

    expect(team('next').design, 'next');
    expect(AppDesign.parse(team('next').design), AppDesign.next);
    expect(AppDesign.parse(team('classic').design), AppDesign.classic);
    expect(team(null).design, 'classic');
    expect(AppDesign.parse('iets-nieuws'), AppDesign.classic);
  });

  test('het thema draagt de vormgeving als extensie', () {
    final classic = AppTheme.light('#006837');
    final next = AppTheme.light('#006837', design: AppDesign.next);

    expect(classic.extension<AssistjeDesign>()!.isNext, isFalse);
    expect(next.extension<AssistjeDesign>()!.isNext, isTrue);
    expect(next.extension<AssistjeDesign>()!.hardShadow, isNotEmpty);
  });

  test('donker: klassiek houdt zijn palet, next krijgt het groen-zwart', () {
    final classic = AppTheme.dark('#006837').extension<AssistjeTokens>()!;
    final next = AppTheme.dark(
      '#006837',
      design: AppDesign.next,
    ).extension<AssistjeTokens>()!;

    expect(classic.sunken, const Color.fromARGB(255, 10, 10, 16));
    expect(next.sunken, const Color(0xFF0F1411));
    expect(next.surface, const Color(0xFF1A211C));
    // Geen inkt en geen harde schaduw op zwart.
    expect(
      AppTheme.dark(
        '#006837',
        design: AppDesign.next,
      ).extension<AssistjeDesign>()!.hardShadow,
      isEmpty,
    );
  });

  test('de app heeft altijd de nieuwe stijl, los van team.design', () {
    // Alleen de webapp volgt de keuze per team uit de console.
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(appDesignProvider), AppDesign.next);
  });
}
