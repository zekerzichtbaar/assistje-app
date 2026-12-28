import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../report/report_fixtures.dart';
import 'event_fixtures.dart';

// Scherm 9: "Uitslag" op de wedstrijdpagina opent meteen het venster "Stand
// aanpassen", zonder het verslag ertussen. Een sport met een
// statistiekenblad (volleybal) houdt het verslagscherm; oude links ook.

const _past = '2026-10-11T14:30:00+02:00';

Finder _key(String key) => find.byKey(ValueKey(key));

String _path(ProviderContainer c) => c.read(routerProvider).state.uri.path;

Map<String, dynamic> _member({
  String role = 'trainer',
  List<String> abilities = const ['lineup'],
  bool postmatch = false,
}) {
  final m = ApiFixtures.membership(role: role, abilities: abilities);
  if (!postmatch) return m;
  return {
    ...m,
    'sport': {
      ...m['sport'] as Map<String, dynamic>,
      'match_stats_mode': 'postmatch',
    },
  };
}

Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  Map<String, dynamic>? member,
  Map<String, dynamic> detail = const {},
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [member ?? _member()],
    setup: (http) {
      http
        ..on(
          ReportFixtures.eventGet,
          200,
          EventFixtures.eventDetail({
            'starts_at': _past,
            'is_trainer': true,
            'home_score': 2,
            'away_score': 1,
            ...detail,
          }),
        )
        ..on(
          ReportFixtures.get,
          200,
          ReportFixtures.wrap(ReportFixtures.goalsData()),
        );
      setup?.call(http);
    },
  );
  unawaited(container.read(routerProvider).push(AppRoutes.event(412)));
  await pumpUntilFound(tester, _key('event-detail-screen'));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Uitslag opent meteen het venster en slaat de stand op', (
    tester,
  ) async {
    final (container, http) = await _open(
      tester,
      setup: (http) => http.on(
        ReportFixtures.score,
        200,
        ReportFixtures.wrap(ReportFixtures.goalsData(home: 3)),
      ),
    );
    final detailsBefore = http.requestsTo(ReportFixtures.eventGet).length;

    await _tap(tester, _key('event-action-report'));

    // Geen tussenscherm: nog op de wedstrijd, met het venster open.
    expect(_path(container), AppRoutes.event(412));
    expect(_key('report-screen'), findsNothing);
    expect(find.text('Stand aanpassen'), findsOneWidget);
    expect(
      find.descendant(of: _key('report-score-home'), matching: find.text('2')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _key('report-score-away'), matching: find.text('1')),
      findsOneWidget,
    );

    await tester.enterText(_key('report-score-home'), '3');
    await _tap(tester, _key('report-score-save'));

    expect(http.requestsTo(ReportFixtures.score).single.body, {
      'home_score': 3,
      'away_score': 1,
    });
    expect(_key('report-score-save'), findsNothing);
    expect(find.text('Opgeslagen'), findsOneWidget);
    // De wedstrijdpagina haalt de nieuwe stand op.
    expect(
      http.requestsTo(ReportFixtures.eventGet).length,
      greaterThan(detailsBefore),
    );
    expect(_path(container), AppRoutes.event(412));
  });

  testWidgets('ook wie de wedstrijd bijhoudt (lineup) vult zo in', (
    tester,
  ) async {
    final (container, _) = await _open(
      tester,
      member: _member(role: 'player'),
      detail: {'is_trainer': false},
    );
    await _tap(tester, _key('event-action-report'));
    expect(_key('report-score-home'), findsOneWidget);
    expect(_path(container), AppRoutes.event(412));
  });

  testWidgets('verslag laden mislukt: een melding, geen venster', (
    tester,
  ) async {
    final (container, _) = await _open(
      tester,
      setup: (http) =>
          http.on(ReportFixtures.get, 500, {'message': 'Server error'}),
    );
    await _tap(tester, _key('event-action-report'));

    expect(_key('report-score-home'), findsNothing);
    expect(find.text('Uitslag laden mislukt'), findsOneWidget);
    expect(_path(container), AppRoutes.event(412));
  });

  testWidgets('volleybal houdt het verslagscherm', (tester) async {
    final (container, _) = await _open(
      tester,
      member: _member(postmatch: true),
      setup: (http) => http.on(
        ReportFixtures.get,
        200,
        ReportFixtures.wrap(ReportFixtures.setsData()),
      ),
    );
    await _tap(tester, _key('event-action-report'));

    expect(_path(container), '${AppRoutes.event(412)}/report');
    expect(_key('report-score-home'), findsNothing);
  });

  testWidgets('een trainer zonder lineup-ability kan bij de vlaggers', (
    tester,
  ) async {
    await _open(
      tester,
      member: _member(abilities: const []),
      detail: {'flag': ReportFixtures.flag()},
    );
    await _tap(tester, _key('event-duty-flag'));
    expect(_key('report-flag-save'), findsOneWidget);
  });
}
