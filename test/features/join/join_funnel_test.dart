import 'package:assistje/app.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../../helpers/test_app.dart';
import 'join_fixtures.dart';

const _steps = 'POST /flow-steps';
final _show = 'GET ${JoinFixtures.joinPath}';
final _join = 'POST ${JoinFixtures.joinPath}';
final _account = 'POST ${JoinFixtures.joinPath}/account';

/// Start de app (uitgelogd, of ingelogd met [token] en [teams]) en opent de
/// teamlink.
Future<FakeHttpAdapter> _open(
  WidgetTester tester, {
  String? token,
  List<Map<String, dynamic>>? teams,
  required Finder until,
  required void Function(FakeHttpAdapter http) setup,
}) async {
  tester.view
    ..physicalSize = const Size(1800, 4200)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final memberships = teams ?? [ApiFixtures.zwaluwenMembership()];
  final backend = TestBackend(
    token: token,
    prefs: {'current_team_id': 9, ...introSeenPrefs(memberships)},
  );
  await backend.init();
  backend.http
    ..on('GET /me', 200, ApiFixtures.meResponse(teams: memberships))
    ..on('GET /teams/3/agenda', 200, ApiFixtures.emptyAgendaResponse())
    ..on('GET /teams/9/agenda', 200, ApiFixtures.emptyAgendaResponse());
  setup(backend.http);
  final container = ProviderContainer(
    overrides: backend.overrides,
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  await pumpUntilFound(
    tester,
    token == null
        ? find.byKey(const Key('login-email'))
        : find.byKey(const Key('glass-tab-bar')),
  );
  container.read(routerProvider).go(AppRoutes.joinLink(JoinFixtures.token));
  await pumpUntilFound(tester, until);
  return backend.http;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

List<Map<String, dynamic>> _reported(FakeHttpAdapter http) => [
  for (final request in http.requestsTo(_steps))
    request.body! as Map<String, dynamic>,
];

List<Object?> _stepNames(FakeHttpAdapter http) => [
  for (final body in _reported(http)) body['step'],
];

void main() {
  group('telling van meedoen', () {
    testWidgets('naam aantikken, adres → visit, name, email, done; '
        'met de sport van het team', (tester) async {
      final http = await _open(
        tester,
        until: find.byKey(const ValueKey('join-player-12')),
        setup: (http) => http
          ..on(_show, 200, JoinFixtures.link())
          ..on(_join, 200, JoinFixtures.tokenResponse())
          ..on(_steps, 204),
      );
      expect(_stepNames(http), ['visit']);

      await _tap(tester, find.byKey(const ValueKey('join-player-12')));
      // De bevestiging is nog geen naam gekozen.
      expect(_stepNames(http), ['visit']);
      await _tap(tester, find.byKey(const Key('join-claim-yes')));
      expect(_stepNames(http), ['visit', 'name']);

      await tester.enterText(
        find.byKey(const Key('join-email')),
        'jeroen@example.com',
      );
      await _tap(tester, find.byKey(const Key('join-submit')));
      await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));

      final reported = _reported(http);
      expect(_stepNames(http), ['visit', 'name', 'email', 'done']);
      final visit = reported.first['visit']! as String;
      expect(visit, matches(RegExp(r'^[A-Za-z0-9-]{16,64}$')));
      for (final body in reported) {
        // Geen naam, adres, team of token: alleen de stap.
        expect(body, {
          'flow': 'join',
          'step': body['step'],
          'visit': visit,
          'platform': 'android',
          'sport': 'korfball',
        });
      }
    });

    testWidgets('adres overslaan → email_skipped; een kapotte telling houdt '
        'niets op', (tester) async {
      final http = await _open(
        tester,
        until: find.byKey(const Key('join-role-spectator')),
        setup: (http) => http
          ..on(_show, 200, JoinFixtures.link())
          ..on(_join, 200, JoinFixtures.tokenResponse())
          ..on(_steps, 500, {'message': 'Server Error'}),
      );

      await _tap(tester, find.byKey(const Key('join-role-spectator')));
      await tester.enterText(find.byKey(const Key('join-name')), 'Oma Bakker');
      await tester.pump();
      await _tap(tester, find.byKey(const Key('join-next')));
      await _tap(tester, find.byKey(const Key('join-skip')));
      await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));

      expect(http.requestsTo(_join), hasLength(1));
      expect(_stepNames(http), ['visit', 'name', 'email_skipped', 'done']);
    });

    testWidgets('een afgewezen verzending telt niet als gelukt', (
      tester,
    ) async {
      final http = await _open(
        tester,
        until: find.byKey(const ValueKey('join-player-12')),
        setup: (http) => http
          ..on(_show, 200, JoinFixtures.link())
          ..on(
            _join,
            422,
            JoinFixtures.validation('email', 'Dit adres klopt niet.'),
          )
          ..on(_steps, 204),
      );

      await _tap(tester, find.byKey(const ValueKey('join-player-12')));
      await _tap(tester, find.byKey(const Key('join-claim-yes')));
      await tester.enterText(
        find.byKey(const Key('join-email')),
        'jeroen@example.com',
      );
      await _tap(tester, find.byKey(const Key('join-submit')));
      await _tap(tester, find.byKey(const Key('join-submit')));

      expect(find.text('Dit adres klopt niet.'), findsOneWidget);
      expect(_stepNames(http), ['visit', 'name', 'email']);
    });

    testWidgets('met het eigen account: visit, name, done', (tester) async {
      final http = await _open(
        tester,
        token: '12|abc',
        until: find.byKey(const Key('join-account-yes')),
        setup: (http) => http
          ..on(_show, 200, JoinFixtures.link(accountName: 'Sam de Vries'))
          ..on(_account, 200, {
            'data': {'status': 'joined', 'team_id': 3},
          })
          ..on(_steps, 204),
      );

      await _tap(tester, find.byKey(const Key('join-account-yes')));
      await _tap(tester, find.byKey(const ValueKey('join-player-12')));
      await _tap(tester, find.byKey(const Key('join-claim-yes')));
      await tester.pumpAndSettle();

      expect(http.requestsTo(_account), hasLength(1));
      expect(_stepNames(http), ['visit', 'name', 'done']);
      // Geen token naar de telling.
      expect(http.requestsTo(_steps).first.authorization, isNull);
    });

    testWidgets('verlopen link: geen bezoek', (tester) async {
      final http = await _open(
        tester,
        until: find.byKey(const ValueKey('join-invalid')),
        setup: (http) => http
          ..on(_show, 410, JoinFixtures.expired())
          ..on(_steps, 204),
      );
      expect(_stepNames(http), isEmpty);
    });

    testWidgets('al lid: geen bezoek', (tester) async {
      final http = await _open(
        tester,
        token: '12|abc',
        teams: [
          ApiFixtures.zwaluwenMembership(),
          ApiFixtures.vogelsMembership(),
        ],
        until: find.byKey(const Key('glass-tab-bar')),
        setup: (http) => http
          ..on(_show, 200, JoinFixtures.link(alreadyMember: true))
          ..on(_steps, 204),
      );
      await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));
      await tester.pumpAndSettle();

      expect(http.requestsTo(_show), isNotEmpty);
      expect(_stepNames(http), isEmpty);
    });
  });
}
