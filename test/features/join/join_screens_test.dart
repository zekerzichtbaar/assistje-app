import 'package:assistje/app.dart';
import 'package:assistje/core/auth/auth_controller.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:assistje/features/join/application/join_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../../helpers/test_app.dart';
import 'join_fixtures.dart';

final _show = 'GET ${JoinFixtures.joinPath}';
final _join = 'POST ${JoinFixtures.joinPath}';
final _code = 'POST ${JoinFixtures.joinPath}/code';
final _confirmShow = 'GET ${JoinFixtures.confirmPath}';
final _confirm = 'POST ${JoinFixtures.confirmPath}';
final _invite = 'GET ${JoinFixtures.invitePath}';
final _accept = 'POST ${JoinFixtures.invitePath}/accept';

/// Start de app (uitgelogd, of ingelogd met [token]) en opent [location].
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester,
  String location, {
  String? token,
  required Finder until,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  tester.view
    ..physicalSize = const Size(1800, 4200)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final backend = TestBackend(
    token: token,
    prefs: {
      'current_team_id': 9,
      // Zwaluwen is al geland op "Aan de slag" (eigen test:
      // onboarding_landing_test).
      ...introSeenPrefs([ApiFixtures.zwaluwenMembership()]),
    },
  );
  await backend.init();
  backend.http
    ..on(
      'GET /me',
      200,
      ApiFixtures.meResponse(
        teams: [
          ApiFixtures.zwaluwenMembership(),
          ApiFixtures.vogelsMembership(),
        ],
      ),
    )
    ..on('GET /teams/3/agenda', 200, ApiFixtures.emptyAgendaResponse())
    ..on('GET /teams/9/agenda', 200, ApiFixtures.emptyAgendaResponse());
  setup?.call(backend.http);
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
  container.read(routerProvider).go(location);
  await pumpUntilFound(tester, until);
  return (container, backend.http);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String _location(ProviderContainer container) =>
    container.read(routerProvider).state.uri.toString();

/// Ingelogd in de app beland, op het team met [teamId].
Future<void> _expectHome(
  WidgetTester tester,
  ProviderContainer container,
  int teamId,
) async {
  await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));
  expect(container.read(authControllerProvider), AuthStatus.signedIn);
  expect(_location(container), AppRoutes.home);
  expect(container.read(currentMembershipProvider)?.team.id, teamId);
}

void main() {
  group('meedoen via de teamlink', () {
    testWidgets(
      'uitgelogd: naam aantikken, bevestigen, adres → ingelogd in dat team',
      (tester) async {
        final (container, http) = await _open(
          tester,
          AppRoutes.joinLink(JoinFixtures.token),
          until: find.byKey(const ValueKey('join-player-12')),
          setup: (http) => http
            ..on(_show, 200, JoinFixtures.link())
            ..on(_join, 200, JoinFixtures.tokenResponse()),
        );

        // Eén scherm: de vraag als kop, Daan heet je welkom, meekijken boven
        // de namen en "niet erbij" eronder.
        expect(find.text('Tik je naam aan'), findsOneWidget);
        expect(
          find.text('Hoi, ik ben Daan. Welkom bij Vogels 3!'),
          findsOneWidget,
        );
        expect(find.text('Linda de Lange'), findsOneWidget);
        expect(find.byKey(const Key('join-not-listed')), findsOneWidget);
        // Woorden die ook voor een ouder kloppen; de link blijft boven de
        // namen staan.
        expect(
          find.text('Geen speler of ouder van een speler? Kijk alleen mee.'),
          findsOneWidget,
        );
        expect(
          tester.getRect(find.byKey(const Key('join-role-spectator'))).bottom,
          lessThanOrEqualTo(
            tester.getRect(find.byKey(const ValueKey('join-player-12'))).top,
          ),
        );
        expect(find.byKey(const Key('join-role-player')), findsNothing);

        await _tap(tester, find.byKey(const ValueKey('join-player-12')));
        expect(find.text('Jeroen Bakker, klopt dat?'), findsOneWidget);
        expect(find.textContaining('Ben jij'), findsNothing);
        expect(
          find.text(
            'Voor jezelf of voor je kind: je krijgt deze plek in het team, '
            'met rugnummer 7.',
          ),
          findsOneWidget,
        );

        await _tap(tester, find.byKey(const Key('join-claim-yes')));
        expect(find.text('Hoe kom je er straks weer in?'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('join-email')),
          'jeroen@example.com',
        );
        await _tap(tester, find.byKey(const Key('join-submit')));
        await _expectHome(tester, container, 3);

        expect(http.requestsTo(_join).single.body, {
          'role': 'player',
          'player_id': 12,
          'claim_confirmed': true,
          'name': null,
          'email': 'jeroen@example.com',
          'device_name': 'iPhone',
        });
      },
    );

    testWidgets('toeschouwer met naam, adres overslaan', (tester) async {
      final (container, http) = await _open(
        tester,
        AppRoutes.joinLink(JoinFixtures.token),
        until: find.byKey(const Key('join-role-spectator')),
        setup: (http) => http
          ..on(_show, 200, JoinFixtures.link())
          ..on(_join, 200, JoinFixtures.tokenResponse()),
      );

      await _tap(tester, find.byKey(const Key('join-role-spectator')));
      expect(find.text('Hoe heet je?'), findsOneWidget);
      expect(
        find.text(
          'Leuk dat je meekijkt! Je ziet de agenda en de uitslagen, en je '
          'hoeft niets door te geven.',
        ),
        findsOneWidget,
      );
      await tester.enterText(find.byKey(const Key('join-name')), 'Oma Bakker');
      await tester.pump();
      await _tap(tester, find.byKey(const Key('join-next')));
      await _tap(tester, find.byKey(const Key('join-skip')));
      await _expectHome(tester, container, 3);

      expect(http.requestsTo(_join).single.body, {
        'role': 'spectator',
        'player_id': null,
        'claim_confirmed': false,
        'name': 'Oma Bakker',
        'email': null,
        'device_name': 'iPhone',
      });
    });

    testWidgets(
      'ingetikte naam uit de selectie vraagt "ben jij …?"; nee → nieuwe speler',
      (tester) async {
        final (_, http) = await _open(
          tester,
          AppRoutes.joinLink(JoinFixtures.token),
          until: find.byKey(const Key('join-not-listed')),
          setup: (http) => http
            ..on(_show, 200, JoinFixtures.link())
            ..on(_join, 202, JoinFixtures.confirmationSent()),
        );

        await _tap(tester, find.byKey(const Key('join-not-listed')));
        await tester.enterText(
          find.byKey(const Key('join-name')),
          '  linda  de lange ',
        );
        await tester.pump();
        await _tap(tester, find.byKey(const Key('join-next')));
        expect(find.text('Linda de Lange, klopt dat?'), findsOneWidget);
        expect(
          find.text(
            'Voor jezelf of voor je kind: je krijgt deze plek in het team.',
          ),
          findsOneWidget,
        );

        await _tap(tester, find.byKey(const Key('join-claim-no')));
        expect(find.text('Hoe kom je er straks weer in?'), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('join-email')),
          'linda@example.com',
        );
        await _tap(tester, find.byKey(const Key('join-submit')));

        final body = http.requestsTo(_join).single.body! as Map;
        expect(body['player_id'], isNull);
        expect(body['name'], 'linda  de lange');
      },
    );

    testWidgets('202 bestaand account: het codescherm; de code zet je als '
        'speler in het team', (tester) async {
      final (container, http) = await _open(
        tester,
        AppRoutes.joinLink(JoinFixtures.token),
        until: find.byKey(const Key('join-role-player')),
        setup: (http) => http
          ..on(_show, 200, JoinFixtures.link(players: const []))
          ..on(_join, 202, JoinFixtures.confirmationSent())
          ..on(_code, 200, JoinFixtures.tokenResponse()),
      );

      // Zonder selectie: meedoen of meekijken, dan het naamveld.
      expect(find.text('Wat doe jij bij dit team?'), findsOneWidget);
      expect(find.byKey(const Key('join-role-spectator')), findsOneWidget);
      await _tap(tester, find.byKey(const Key('join-role-player')));
      expect(find.text('Wie doet er mee?'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('join-name')), 'Jeroen');
      await tester.pump();
      await _tap(tester, find.byKey(const Key('join-next')));
      await tester.enterText(
        find.byKey(const Key('join-email')),
        'jeroen@example.com',
      );
      await _tap(tester, find.byKey(const Key('join-submit')));

      expect(find.text('Wat is de code uit je mail?'), findsOneWidget);
      expect(find.text('jeroen@example.com'), findsOneWidget);
      expect(find.byKey(const Key('join-code-login')), findsNothing);
      expect(container.read(authControllerProvider), AuthStatus.signedOut);

      await tester.enterText(find.byKey(const Key('login-code')), '042917');
      await _expectHome(tester, container, 3);
      expect(http.requestsTo(_code).single.body, {
        'email': 'jeroen@example.com',
        'code': '042917',
        'role': 'player',
        'player_id': null,
        'name': 'Jeroen',
        'device_name': 'iPhone',
      });
      expect(http.requestsTo('POST /auth/request'), isEmpty);
    });

    testWidgets('verlopen teamlink (410): de zin van de server', (
      tester,
    ) async {
      await _open(
        tester,
        AppRoutes.joinLink(JoinFixtures.token),
        until: find.byKey(const ValueKey('join-invalid')),
        setup: (http) => http.on(_show, 410, JoinFixtures.expired()),
      );

      expect(find.text('Deze teamlink werkt niet'), findsOneWidget);
      expect(find.text(JoinFixtures.expiredMessage), findsOneWidget);
    });

    testWidgets(
      'onbekende of afgekapte teamlink (404): eigen tekst (B-030), naar de app = loginscherm',
      (tester) async {
        final (container, _) = await _open(
          tester,
          AppRoutes.joinLink(JoinFixtures.token),
          until: find.byKey(const ValueKey('join-invalid')),
          // An incomplete link does not reach the join code on the server.
          setup: (http) => http.on(_show, 404, {
            'message': 'The route api/v1/join/Xk3 could not be found.',
          }),
        );

        expect(find.textContaining('The route'), findsNothing);
        expect(
          find.text(
            'Deze link is niet compleet of werkt niet meer. Kopieer hem '
            'opnieuw, of vraag je trainer om een nieuwe.',
          ),
          findsOneWidget,
        );
        await _tap(tester, find.text('Naar inloggen'));
        expect(_location(container), AppRoutes.login);
      },
    );

    testWidgets('naam net door een ander gekozen: terug naar een verse lijst '
        'met uitleg (B-031)', (tester) async {
      final (_, http) = await _open(
        tester,
        AppRoutes.joinLink(JoinFixtures.token),
        until: find.byKey(const ValueKey('join-player-12')),
        setup: (http) => http
          ..on(_show, 200, JoinFixtures.link())
          ..on(
            _join,
            422,
            JoinFixtures.validation(
              'player_id',
              'De gekozen speler bestaat niet (meer).',
            ),
          ),
      );
      await _tap(tester, find.byKey(const ValueKey('join-player-12')));
      await _tap(tester, find.byKey(const Key('join-claim-yes')));
      final email = find.byKey(const Key('join-email'));
      await tester.enterText(email, 'jeroen@example.com');
      http.on(
        _show,
        200,
        JoinFixtures.link(
          players: [
            {'id': 14, 'name': 'Linda de Lange', 'shirt_number': null},
          ],
        ),
      );
      await _tap(tester, find.byKey(const Key('join-submit')));

      expect(
        find.text(
          'Iemand anders koos deze naam net. Ben jij dit toch? Vraag je '
          'trainer.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('join-player-12')), findsNothing);

      // Another name: the address is still there.
      await _tap(tester, find.byKey(const ValueKey('join-player-14')));
      expect(find.byKey(const Key('join-error')), findsNothing);
      await _tap(tester, find.byKey(const Key('join-claim-yes')));
      expect(
        tester.widget<TextField>(email).controller!.text,
        'jeroen@example.com',
      );
    });

    testWidgets('422 en 403 (demo) blijven op het adresscherm met de melding', (
      tester,
    ) async {
      final (_, http) = await _open(
        tester,
        AppRoutes.joinLink(JoinFixtures.token),
        until: find.byKey(const Key('join-role-spectator')),
        setup: (http) => http
          ..on(_show, 200, JoinFixtures.link())
          ..on(
            _join,
            422,
            JoinFixtures.validation('email', 'Dit e-mailadres klopt niet.'),
          ),
      );

      await _tap(tester, find.byKey(const Key('join-role-spectator')));
      await tester.enterText(find.byKey(const Key('join-name')), 'Oma');
      await tester.pump();
      await _tap(tester, find.byKey(const Key('join-next')));
      await tester.enterText(
        find.byKey(const Key('join-email')),
        'oma@example.com',
      );
      await _tap(tester, find.byKey(const Key('join-submit')));
      expect(find.text('Dit e-mailadres klopt niet.'), findsOneWidget);

      // Leeg is geen stilzwijgend "Sla over": niet verzonden.
      await tester.enterText(find.byKey(const Key('join-email')), '');
      await _tap(tester, find.byKey(const Key('join-submit')));
      expect(
        find.text('Vul je e-mailadres in, of tik op Sla over.'),
        findsOneWidget,
      );
      expect(http.requestsTo(_join), hasLength(1));

      // Ongeldig adres: niet verzonden.
      await tester.enterText(find.byKey(const Key('join-email')), 'oma@');
      await _tap(tester, find.byKey(const Key('join-submit')));
      expect(find.text('Vul een geldig e-mailadres in.'), findsOneWidget);
      expect(http.requestsTo(_join), hasLength(1));

      http.on(_join, 403, JoinFixtures.demoRefusal());
      await tester.enterText(
        find.byKey(const Key('join-email')),
        'oma@example.com',
      );
      await _tap(tester, find.byKey(const Key('join-submit')));
      expect(
        find.text('Dit is een demo. Aanmelden kan hier niet.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('join-email')), findsOneWidget);
    });

    testWidgets('ingelogd en al lid (already_member): meteen naar dat team', (
      tester,
    ) async {
      final (container, http) = await _open(
        tester,
        AppRoutes.joinLink(JoinFixtures.token),
        token: '12|abc',
        until: find.byKey(const Key('glass-tab-bar')),
        setup: (http) =>
            http.on(_show, 200, JoinFixtures.link(alreadyMember: true)),
      );
      await tester.pumpAndSettle();

      await _expectHome(tester, container, 3);
      expect(http.requestsTo(_show).single.authorization, 'Bearer 12|abc');
      expect(http.requestsTo(_join), isEmpty);
    });

    testWidgets('al lid, maar geen speler (trainer): meteen naar het team', (
      tester,
    ) async {
      final (container, _) = await _open(
        tester,
        AppRoutes.joinLink(JoinFixtures.token),
        token: '12|abc',
        until: find.byKey(const ValueKey('agenda-screen')),
        setup: (http) => http.on(
          _show,
          200,
          JoinFixtures.link(alreadyMember: true, memberName: 'Tom'),
        ),
      );
      await _expectHome(tester, container, 3);
    });

    testWidgets('al lid als speler: uitleg voor een tweede kind, en dan naar '
        'het team', (tester) async {
      final (container, http) = await _open(
        tester,
        AppRoutes.joinLink(JoinFixtures.token),
        token: '12|abc',
        until: find.byKey(const ValueKey('join-already-member')),
        setup: (http) => http
          ..on(
            'GET /me',
            200,
            ApiFixtures.meResponse(
              teams: [
                ApiFixtures.zwaluwenMembership(),
                {...ApiFixtures.vogelsMembership(), 'player_name': 'Sam'},
              ],
            ),
          )
          ..on(
            _show,
            200,
            JoinFixtures.link(alreadyMember: true, memberName: 'Sam'),
          ),
      );
      expect(find.text('Je zit al in dit team als Sam'), findsOneWidget);
      expect(find.textContaining('tweede kind'), findsOneWidget);
      await _tap(tester, find.text('Naar het team'));
      await _expectHome(tester, container, 3);
      expect(http.requestsTo(_join), isEmpty);
    });

    testWidgets('ingelogd: eigen adres voorgevuld; 409 → naar dat team', (
      tester,
    ) async {
      final (container, http) = await _open(
        tester,
        AppRoutes.joinLink(JoinFixtures.token),
        token: '12|abc',
        until: find.byKey(const Key('join-role-spectator')),
        setup: (http) => http
          ..on(_show, 200, JoinFixtures.link())
          ..on(_join, 409, JoinFixtures.alreadyMember()),
      );
      expect(container.read(currentMembershipProvider)?.team.id, 9);

      await _tap(tester, find.byKey(const Key('join-role-spectator')));
      await tester.enterText(find.byKey(const Key('join-name')), 'Sam');
      await tester.pump();
      await _tap(tester, find.byKey(const Key('join-next')));
      expect(find.text('sam@example.com'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('join-submit')));

      await _expectHome(tester, container, 3);
      expect(
        http.requestsTo(_join).single.body,
        containsPair('email', 'sam@example.com'),
      );
    });
  });

  group('ingelogd en nog niet in dit team (B-026)', () {
    final account = 'POST ${JoinFixtures.joinPath}/account';
    Map<String, dynamic> zwaluwen() =>
        ApiFixtures.meResponse(teams: [ApiFixtures.zwaluwenMembership()]);

    /// Logged in as Sam, only in Zwaluwen; after `POST …/account`, `/me` also
    /// knows Vogels 3.
    Future<(ProviderContainer, FakeHttpAdapter)> openAsSam(
      WidgetTester tester, {
      List<Map<String, dynamic>>? players,
      FakeResponse Function()? onJoin,
    }) => _open(
      tester,
      AppRoutes.joinLink(JoinFixtures.token),
      token: '12|abc',
      until: find.byKey(const Key('join-account-yes')),
      setup: (http) {
        final both = http.routes['GET /me']!;
        var joined = false;
        http
          ..routes['GET /me'] = ((request) =>
              joined ? both(request) : FakeResponse(200, zwaluwen()))
          ..on(
            _show,
            200,
            JoinFixtures.link(accountName: 'Sam de Vries', players: players),
          )
          ..routes[account] = (_) {
            final response =
                onJoin?.call() ??
                const FakeResponse(200, {
                  'data': {'status': 'joined', 'team_id': 3},
                });
            joined = response.statusCode < 422;
            return response;
          };
      },
    );

    testWidgets('Ja: naam aantikken en je zit met hetzelfde account in beide '
        'teams, zonder naam, adres of code', (tester) async {
      final (container, http) = await openAsSam(tester);
      expect(find.text('Met dit account meedoen?'), findsOneWidget);
      expect(
        find.textContaining('Je bent ingelogd als Sam de Vries.'),
        findsOneWidget,
      );
      // The question first, then the names.
      expect(find.byKey(const ValueKey('join-player-12')), findsNothing);

      await _tap(tester, find.byKey(const Key('join-account-yes')));
      await _tap(tester, find.byKey(const ValueKey('join-player-12')));
      // Slow server: the question does not come back on the way out.
      http.delay = const Duration(milliseconds: 500);
      await tester.tap(find.byKey(const Key('join-claim-yes')));
      await tester.pump(const Duration(milliseconds: 450));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byKey(const Key('join-claim-yes')), findsNothing);
      }

      await _expectHome(tester, container, 3);
      expect(container.read(meProvider).value?.teams, hasLength(2));
      final request = http.requestsTo(account).single;
      expect(request.authorization, 'Bearer 12|abc');
      expect(request.body, {
        'role': 'player',
        'player_id': 12,
        'claim_confirmed': true,
      });
      expect(http.requestsTo(_join), isEmpty);
      // Same login as before.
      expect(http.requestsTo('GET /me').last.authorization, 'Bearer 12|abc');
    });

    testWidgets('Ja, naam staat er niet bij: meteen binnen onder de naam van '
        'het account', (tester) async {
      final (container, http) = await openAsSam(tester);
      await _tap(tester, find.byKey(const Key('join-account-yes')));
      await _tap(tester, find.byKey(const Key('join-not-listed')));

      await _expectHome(tester, container, 3);
      expect(http.requestsTo(account).single.body, {
        'role': 'player',
        'player_id': null,
        'claim_confirmed': false,
      });
    });

    testWidgets(
      'Ja, naam staat er niet bij maar toch wel: eerst "ben jij …?"',
      (tester) async {
        final (container, http) = await openAsSam(
          tester,
          players: [
            {'id': 20, 'name': 'Sam V.', 'shirt_number': null},
          ],
        );
        await _tap(tester, find.byKey(const Key('join-account-yes')));
        await _tap(tester, find.byKey(const Key('join-not-listed')));
        expect(find.text('Sam V., klopt dat?'), findsOneWidget);
        expect(http.requestsTo(account), isEmpty);

        await _tap(tester, find.byKey(const Key('join-claim-no')));
        await _expectHome(tester, container, 3);
        expect(
          http.requestsTo(account).single.body,
          containsPair('player_id', null),
        );
      },
    );

    testWidgets(
      'naam net bezet (422): terug naar de lijst en je blijft ingelogd',
      (tester) async {
        const taken = 'Iemand anders heeft deze naam net geclaimd.';
        final (container, _) = await openAsSam(
          tester,
          onJoin: () =>
              FakeResponse(422, JoinFixtures.validation('player_id', taken)),
        );
        await _tap(tester, find.byKey(const Key('join-account-yes')));
        await _tap(tester, find.byKey(const ValueKey('join-player-12')));
        await _tap(tester, find.byKey(const Key('join-claim-yes')));
        expect(find.textContaining('Iemand anders koos'), findsOneWidget);
        expect(find.text('Tik je naam aan'), findsOneWidget);
        expect(container.read(authControllerProvider), AuthStatus.signedIn);
        expect(container.read(currentMembershipProvider)?.team.id, 9);
      },
    );

    /// A parent with child Sam in Zwaluwen joins with child Kim here.
    Future<(ProviderContainer, FakeHttpAdapter)> openAsParent(
      WidgetTester tester, {
      required FakeResponse Function(RecordedRequest request) onJoin,
    }) async {
      final (container, http) = await openAsSam(tester);
      final both = http.routes[account]!;
      http
        ..on(
          _show,
          200,
          JoinFixtures.link(accountName: 'Sam de Vries', ownNamePerTeam: true),
        )
        ..routes[account] = (request) {
          final response = onJoin(request);
          return response.statusCode == 200 ? both(request) : response;
        };
      container.invalidate(joinLinkProvider(JoinFixtures.token));
      await tester.pumpAndSettle();
      await _tap(tester, find.byKey(const Key('join-account-yes')));
      expect(
        find.text('Doe je dit voor je kind? Kies de naam van je kind.'),
        findsOneWidget,
      );
      await _tap(tester, find.byKey(const Key('join-not-listed')));
      return (container, http);
    }

    testWidgets('tweede kind in een ander team: eigen naam per team, en een '
        'dubbele naam wordt eerst gevraagd', (tester) async {
      final (container, http) = await openAsParent(
        tester,
        onJoin: (request) =>
            (request.body! as Map<String, dynamic>)['name_confirmed'] == true
            ? const FakeResponse(200)
            : FakeResponse(
                422,
                JoinFixtures.validation('name_confirmed', 'Die is er al.'),
              ),
      );
      // The name of the account to start with, and what to do for a child.
      expect(find.text('Sam de Vries'), findsOneWidget);
      expect(find.textContaining('naam van je account'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('join-name')), 'Kim');
      await tester.pump();
      await _tap(tester, find.byKey(const Key('join-next')));
      expect(find.text('Er staat al een Kim in dit team'), findsOneWidget);

      // Back to the name, with what was typed.
      await _tap(tester, find.byKey(const Key('join-same-name-no')));
      expect(find.text('Kim'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('join-next')));
      await _tap(tester, find.byKey(const Key('join-same-name-yes')));

      await _expectHome(tester, container, 3);
      expect(http.requestsTo(account).last.body, {
        'role': 'player',
        'player_id': null,
        'claim_confirmed': false,
        'name': 'Kim',
        'name_confirmed': true,
      });
    });

    testWidgets('al in dit team (409): uitleg over een tweede kind', (
      tester,
    ) async {
      final (container, _) = await openAsParent(
        tester,
        onJoin: (_) => const FakeResponse(409, {
          'message': 'Eén account, één speler per team.',
          'team_id': 3,
          'member_name': 'Sam',
        }),
      );
      await _tap(tester, find.byKey(const Key('join-next')));
      expect(find.text('Eén account, één speler per team.'), findsOneWidget);
      expect(container.read(currentMembershipProvider)?.team.id, 9);
    });

    testWidgets('eerste antwoord kwijt, tweede keer 409: toch in het nieuwe '
        'team', (tester) async {
      final (container, _) = await openAsSam(
        tester,
        onJoin: () => FakeResponse(409, JoinFixtures.alreadyMember()),
      );
      await _tap(tester, find.byKey(const Key('join-account-yes')));
      await _tap(tester, find.byKey(const Key('join-role-spectator')));
      await _expectHome(tester, container, 3);
    });

    testWidgets('Nee: de route van nu, zonder het adres van dit account; terug '
        'brengt je bij de vraag', (tester) async {
      final (_, http) = await openAsSam(tester);
      http.on(_join, 202, JoinFixtures.confirmationSent());
      await _tap(tester, find.byKey(const Key('join-account-no')));
      expect(find.byKey(const ValueKey('join-player-12')), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('join-account-yes')), findsOneWidget);

      await _tap(tester, find.byKey(const Key('join-account-no')));
      await _tap(tester, find.byKey(const Key('join-role-spectator')));
      await tester.enterText(find.byKey(const Key('join-name')), 'Oma');
      await tester.pump();
      await _tap(tester, find.byKey(const Key('join-next')));
      expect(find.text('sam@example.com'), findsNothing);
      await tester.enterText(
        find.byKey(const Key('join-email')),
        'oma@example.com',
      );
      await _tap(tester, find.byKey(const Key('join-submit')));
      expect(find.byKey(const ValueKey('join-step-sent')), findsOneWidget);
      expect(
        http.requestsTo(_join).single.body,
        allOf(
          containsPair('name', 'Oma'),
          containsPair('email', 'oma@example.com'),
        ),
      );
      expect(http.requestsTo(account), isEmpty);
    });
  });

  group('bevestiglink uit de mail', () {
    final confirmLocation = AppRoutes.joinConfirmLink(
      JoinFixtures.token,
      JoinFixtures.login,
      query: {'role': 'player', 'player': '12'},
    );

    testWidgets('al in dit team: zegt dat er niets is toegevoegd', (
      tester,
    ) async {
      final response = JoinFixtures.tokenResponse(
        token: '42|conf',
        alreadyMember: true,
      );
      (response['data'] as Map<String, dynamic>)['member_name'] = 'Bas';
      final (container, _) = await _open(
        tester,
        confirmLocation,
        until: find.byKey(const Key('join-confirm-submit')),
        setup: (http) => http
          ..on(_confirmShow, 200, JoinFixtures.confirmation())
          ..on(_confirm, 200, response),
      );
      await _tap(tester, find.byKey(const Key('join-confirm-submit')));
      expect(find.text('Je zit al in dit team als Bas'), findsOneWidget);
      await _tap(tester, find.text('Naar het team'));
      await _expectHome(tester, container, 3);
    });

    testWidgets('uitgelogd: "Doe mee" → ingelogd in dat team', (tester) async {
      final (container, http) = await _open(
        tester,
        confirmLocation,
        until: find.byKey(const Key('join-confirm-submit')),
        setup: (http) => http
          ..on(_confirmShow, 200, JoinFixtures.confirmation())
          ..on(_confirm, 200, JoinFixtures.tokenResponse(token: '42|conf')),
      );

      expect(find.text('Hoi Jeroen Bakker'), findsOneWidget);
      expect(
        find.text(
          'Je doet als Jeroen Bakker mee met Vogels 3. Je andere teams blijven gewoon staan.',
        ),
        findsOneWidget,
      );
      expect(http.requestsTo(_confirmShow).single.options.uri.queryParameters, {
        'role': 'player',
        'player': '12',
      });

      await _tap(tester, find.byKey(const Key('join-confirm-submit')));
      await _expectHome(tester, container, 3);
      expect(http.requestsTo(_confirm).single.body, {
        'role': 'player',
        'player_id': 12,
        'name': null,
        'device_name': 'iPhone',
      });
    });

    testWidgets('422 errors.login toont de melding', (tester) async {
      await _open(
        tester,
        confirmLocation,
        until: find.byKey(const Key('join-confirm-submit')),
        setup: (http) => http
          ..on(_confirmShow, 200, JoinFixtures.confirmation())
          ..on(
            _confirm,
            422,
            JoinFixtures.validation(
              'login',
              'Deze link is ongeldig of verlopen. Tik opnieuw op de teamlink.',
            ),
          ),
      );

      await _tap(tester, find.byKey(const Key('join-confirm-submit')));
      expect(
        find.text(
          'Deze link is ongeldig of verlopen. Tik opnieuw op de teamlink.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('valid:false → link werkt niet meer, terug naar de teamlink', (
      tester,
    ) async {
      final (container, _) = await _open(
        tester,
        confirmLocation,
        until: find.byKey(const ValueKey('join-confirm-expired')),
        setup: (http) => http
          ..on(_confirmShow, 200, JoinFixtures.confirmation(valid: false))
          ..on(_show, 200, JoinFixtures.link()),
      );

      expect(find.text('Deze link werkt niet meer'), findsOneWidget);
      await _tap(tester, find.text('Naar de teamlink'));
      await pumpUntilFound(
        tester,
        find.byKey(const ValueKey('join-player-12')),
      );
      expect(_location(container), AppRoutes.joinLink(JoinFixtures.token));
    });
  });

  // Offline or busy says nothing about the link (B-029).
  group('laden lukt niet', () {
    final links = {
      'teamlink': (
        AppRoutes.joinLink(JoinFixtures.token),
        _show,
        JoinFixtures.link(),
        const ValueKey<String>('join-player-12'),
      ),
      'bevestiglink': (
        AppRoutes.joinConfirmLink(JoinFixtures.token, JoinFixtures.login),
        _confirmShow,
        JoinFixtures.confirmation(),
        const Key('join-confirm-submit'),
      ),
      'uitnodiging': (
        AppRoutes.inviteLink(JoinFixtures.invite),
        _invite,
        JoinFixtures.inviteInfo(),
        const Key('invite-accept'),
      ),
    };
    for (final MapEntry(key: name, value: (location, route, body, loaded))
        in links.entries) {
      // De kop zegt wat er niet laadt.
      final title = switch (name) {
        'teamlink' => 'Teamlink laden lukt nu niet',
        'bevestiglink' => 'Bevestiging laden lukt nu niet',
        _ => 'Uitnodiging laden lukt nu niet',
      };
      testWidgets('$name: niet de link is stuk, en opnieuw werkt', (
        tester,
      ) async {
        final (_, http) = await _open(
          tester,
          location,
          until: find.text(title),
          setup: (http) => http.routes[route] = (request) =>
              throw DioException.connectionError(
                requestOptions: request.options,
                reason: 'offline',
              ),
        );
        expect(
          find.text(
            'Geen verbinding. Controleer je internet en probeer het opnieuw.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('werkt niet'), findsNothing);
        expect(find.textContaining('erlopen'), findsNothing);

        http.on(route, 429, {'message': 'Too Many Attempts.'});
        await _tap(tester, find.text('Opnieuw proberen'));
        expect(find.text(title), findsOneWidget);
        expect(find.textContaining('Het is nu erg druk.'), findsOneWidget);

        http.on(route, 200, body);
        await _tap(tester, find.text('Opnieuw proberen'));
        expect(find.byKey(loaded), findsOneWidget);
      });
    }

    testWidgets('afgekapte bevestiglink: geen Engels, wel naar de teamlink '
        '(B-030)', (tester) async {
      await _open(
        tester,
        AppRoutes.joinConfirmLink(JoinFixtures.token, JoinFixtures.login),
        until: find.text('Naar de teamlink'),
        setup: (http) => http.on(_confirmShow, 404, {
          'message': 'The route api/v1/join/x/confirm/y could not be found.',
        }),
      );
      expect(find.textContaining('The route'), findsNothing);
      expect(find.textContaining('niet compleet'), findsOneWidget);
    });
  });

  group('uitnodiging', () {
    testWidgets('begroeting, Doorgaan → ingelogd', (tester) async {
      final (container, http) = await _open(
        tester,
        AppRoutes.inviteLink(JoinFixtures.invite),
        until: find.byKey(const Key('invite-accept')),
        setup: (http) => http
          ..on(_invite, 200, JoinFixtures.inviteInfo())
          ..on(_accept, 200, JoinFixtures.tokenResponse(token: '43|inv')),
      );

      expect(find.text('Hallo Sam de Vries'), findsOneWidget);
      // Een oudere server zegt niet welk team het is.
      expect(find.textContaining('Je trainer heeft je uitgen'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('invite-accept')));
      await _expectHome(tester, container, 9);
      expect(http.requestsTo(_accept).single.body, {'device_name': 'iPhone'});
    });

    testWidgets('zegt voor welk team je uitgenodigd bent', (tester) async {
      await _open(
        tester,
        AppRoutes.inviteLink(JoinFixtures.invite),
        until: find.byKey(const Key('invite-accept')),
        setup: (http) =>
            http.on(_invite, 200, JoinFixtures.inviteInfo(teamName: 'FC Test')),
      );
      expect(
        find.textContaining('Je bent uitgenodigd voor FC Test.'),
        findsOneWidget,
      );
    });

    testWidgets('verlopen (410) → melding + inloggen met een code', (
      tester,
    ) async {
      final (container, _) = await _open(
        tester,
        AppRoutes.inviteLink(JoinFixtures.invite),
        until: find.byKey(const ValueKey('invite-invalid')),
        setup: (http) => http.on(_invite, 410, {
          'message': JoinFixtures.inviteExpiredMessage,
        }),
      );

      expect(find.text('Log in met een code. Die mail ik je.'), findsOneWidget);
      await _tap(tester, find.text('Inloggen met een code'));
      expect(_location(container), AppRoutes.login);
    });

    testWidgets('al gebruikt bij accepteren (404) → melding', (tester) async {
      await _open(
        tester,
        AppRoutes.inviteLink(JoinFixtures.invite),
        until: find.byKey(const Key('invite-accept')),
        setup: (http) => http
          ..on(_invite, 200, JoinFixtures.inviteInfo())
          ..on(_accept, 404, {'message': JoinFixtures.inviteExpiredMessage}),
      );

      await _tap(tester, find.byKey(const Key('invite-accept')));
      expect(find.byKey(const ValueKey('invite-invalid')), findsOneWidget);
      expect(find.text('Log in met een code. Die mail ik je.'), findsOneWidget);
    });
  });
}
