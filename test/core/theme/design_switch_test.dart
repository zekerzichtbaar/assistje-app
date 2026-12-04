import 'package:assistje/core/auth/auth_controller.dart';
import 'package:assistje/core/session/models/team.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/test_app.dart';

// Klassiek of de nieuwe stijl: `team.design` uit /me, per team gezet in de
// console van vogels3 (docs/api/v1/me.md).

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

  test('een teamwissel zet de vormgeving om, zonder herstart', () async {
    final backend = TestBackend(token: '12|abc');
    await backend.init();
    backend.http.on(
      'GET /me',
      200,
      ApiFixtures.meResponse(
        teams: [
          ApiFixtures.membership(teamId: 3, name: 'Vogels 3'),
          ApiFixtures.membership(teamId: 9, name: 'Vogels 1', design: 'next'),
        ],
      ),
    );
    final container = backend.container();
    addTearDown(container.dispose);
    container
      ..listen(appDesignProvider, (_, _) {})
      ..read(authControllerProvider);
    await Future<void>.delayed(Duration.zero);
    await container.read(meProvider.future);
    await Future<void>.delayed(Duration.zero);

    expect(container.read(appDesignProvider), AppDesign.classic);

    await container.read(currentTeamIdProvider.notifier).select(9);
    expect(container.read(appDesignProvider), AppDesign.next);

    await container.read(currentTeamIdProvider.notifier).select(3);
    expect(container.read(appDesignProvider), AppDesign.classic);
  });
}
