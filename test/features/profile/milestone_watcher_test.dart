import 'dart:async';

import 'package:assistje/core/session/models/team_membership.dart';
import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/features/profile/application/milestones.dart';
import 'package:assistje/features/profile/presentation/widgets/milestone_watcher.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/widgets/widget_harness.dart';
import '../../helpers/api_fixtures.dart';
import '../../helpers/test_app.dart';
import 'profile_fixtures.dart';

Future<void> _frames(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  late TestBackend backend;
  late ProviderContainer container;

  Future<void> pump(
    WidgetTester tester, {
    required Map<String, dynamic> career,
    List<String>? seen,
    String role = 'player',
    bool withSheet = false,
  }) async {
    final profile = ProfileFixtures.profile();
    ((profile['data'] as Map)['personal_stats'] as Map)['career'] = career;
    backend = TestBackend(
      token: '12|abc',
      prefs: {MilestoneStore.key(7, 3): ?seen},
    );
    await backend.init();
    backend.http
      ..on('GET /me', 200, ApiFixtures.meResponse())
      ..on('GET /teams/3/profile', 200, profile);
    container = backend.container();
    addTearDown(container.dispose);
    final membership = TeamMembership.fromJson(
      ApiFixtures.membership(role: role),
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(testTeamHex),
          locale: const Locale('nl'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(body: MilestoneWatcher(membership: membership)),
        ),
      ),
    );
    if (withSheet) {
      unawaited(
        showModalBottomSheet<void>(
          context: tester.element(find.byType(MilestoneWatcher)),
          builder: (_) => const Text('bezig'),
        ),
      );
    }
    await _frames(tester);
  }

  Set<String>? seen() => container.read(milestoneStoreProvider).seen(7, 3);

  testWidgets('eerste keer: alles wat er al was stil als gezien', (
    tester,
  ) async {
    await pump(tester, career: {'matches_played': 60, 'goals': 12});
    expect(find.text('Lekker!'), findsNothing);
    expect(seen(), containsAll(['goals:1', 'goals:10', 'matches:50']));
  });

  testWidgets('een nieuwe mijlpaal: Daan viert hem één keer', (tester) async {
    await pump(
      tester,
      career: {'matches_played': 50, 'goals': 0},
      seen: ['matches:10', 'matches:25'],
    );
    expect(find.text('50 wedstrijden!'), findsOneWidget);
    expect(
      find.text('Wedstrijd nummer 50 zit erop. Dat noem ik trouw.'),
      findsOneWidget,
    );
    expect(seen(), contains('matches:50'));
    await tester.tap(find.text('Lekker!'));
    await tester.pumpAndSettle();
  });

  testWidgets('someone is busy in a sheet: not now, but next time', (
    tester,
  ) async {
    await pump(
      tester,
      career: {'matches_played': 50, 'goals': 0},
      seen: ['matches:10', 'matches:25'],
      withSheet: true,
    );
    expect(find.text('50 wedstrijden!'), findsNothing);
    expect(seen(), isNot(contains('matches:50')));
  });

  testWidgets('toeschouwers krijgen niets', (tester) async {
    await pump(tester, role: 'spectator', career: {'goals': 1}, seen: const []);
    expect(find.text('Je eerste goal!'), findsNothing);
  });
}
