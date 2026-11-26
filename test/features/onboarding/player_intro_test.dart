import 'package:assistje/app.dart';
import 'package:assistje/core/api/api_client.dart';
import 'package:assistje/core/push/device_repository.dart';
import 'package:assistje/core/push/local_notifier.dart';
import 'package:assistje/core/push/push_messaging.dart';
import 'package:assistje/core/push/push_prompt.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/features/onboarding/application/player_intro.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/push/fake_push.dart';
import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../../helpers/test_app.dart';
import '../join/join_fixtures.dart';

const _devices = 'POST /devices';
final _show = 'GET ${JoinFixtures.joinPath}';
final _join = 'POST ${JoinFixtures.joinPath}';
final _confirmShow = 'GET ${JoinFixtures.confirmPath}';
final _confirm = 'POST ${JoinFixtures.confirmPath}';
final _invite = 'GET ${JoinFixtures.invitePath}';
final _accept = 'POST ${JoinFixtures.invitePath}/accept';

/// Gebruiker 7 (die van `ApiFixtures.meResponse`), team Vogels 3.
final _pendingKey = PlayerIntroStore.pendingKey(7, 3);
final _seenKey = PlayerIntroStore.seenKey(7, 3);

Finder _key(String key) => find.byKey(ValueKey(key));

/// Push "geconfigureerd" met [push] als pushdienst.
List<Override> _pushOverrides(FakePushMessaging push) => [
  pushMessagingProvider.overrideWithValue(push),
  localNotifierProvider.overrideWithValue(FakeLocalNotifier()),
  deviceRepositoryProvider.overrideWith(
    (ref) => DeviceRepository(
      ref.watch(apiClientProvider),
      platform: TargetPlatform.iOS,
    ),
  ),
];

Map<String, dynamic> _demo(Map<String, dynamic> membership) => {
  ...membership,
  'team': {...(membership['team'] as Map<String, dynamic>), 'is_demo': true},
};

/// Start de app uitgelogd en opent [location] (teamlink, bevestiglink of
/// uitnodiging). Na het inloggen geeft `/me` [teams]; [currentTeam] is het
/// bewaarde team (de uitnodiging noemt er geen).
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester,
  String location, {
  required Finder until,
  List<Map<String, dynamic>>? teams,
  int currentTeam = 9,
  FakePushMessaging? push,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  tester.view
    ..physicalSize = const Size(1800, 4200)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final members =
      teams ??
      [ApiFixtures.zwaluwenMembership(), ApiFixtures.vogelsMembership()];
  final backend = TestBackend(
    prefs: {
      'current_team_id': currentTeam,
      // De trainer-intro heeft eigen tests.
      ...introSeenPrefs(members),
    },
  );
  await backend.init();
  backend.http
    ..on('GET /me', 200, ApiFixtures.meResponse(teams: members))
    ..on(_devices, 201, {
      'data': {'id': 42, 'platform': 'ios', 'app_version': '1.0.0+1'},
    });
  for (final m in members) {
    final id = (m['team'] as Map<String, dynamic>)['id'] as int;
    backend.http.on(
      'GET /teams/$id/agenda',
      200,
      ApiFixtures.emptyAgendaResponse(),
    );
  }
  setup?.call(backend.http);
  final container = ProviderContainer(
    overrides: [
      ...backend.overrides,
      if (push != null) ..._pushOverrides(push),
    ],
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  await pumpUntilFound(tester, find.byKey(const Key('login-email')));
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
    container.read(routerProvider).state.uri.path;

/// Via de teamlink als speler Jeroen Bakker (12), zonder adres.
Future<(ProviderContainer, FakeHttpAdapter)> _joinViaTeamlink(
  WidgetTester tester, {
  FakePushMessaging? push,
}) async {
  final (container, http) = await _open(
    tester,
    AppRoutes.joinLink(JoinFixtures.token),
    until: find.byKey(const Key('join-role-player')),
    push: push,
    setup: (http) => http
      ..on(_show, 200, JoinFixtures.link())
      ..on(_join, 200, JoinFixtures.tokenResponse()),
  );
  await _tap(tester, find.byKey(const Key('join-role-player')));
  await _tap(tester, find.byKey(const ValueKey('join-player-12')));
  await _tap(tester, find.byKey(const Key('join-claim-yes')));
  await _tap(tester, find.byKey(const Key('join-skip')));
  await pumpUntilFound(tester, _key('player-intro-step-rsvp'));
  await tester.pumpAndSettle();
  return (container, http);
}

/// Na het verlaten van de intro: op de agenda van Vogels 3, intro gezien.
Future<void> _expectAgenda(
  WidgetTester tester,
  ProviderContainer container,
) async {
  await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));
  expect(_location(container), AppRoutes.agenda);
  expect(_key('player-intro-screen'), findsNothing);
  expect(container.read(currentMembershipProvider)?.team.id, 3);
  final prefs = container.read(sharedPreferencesProvider);
  expect(prefs.getBool(_seenKey), isTrue);
  expect(prefs.getBool(_pendingKey), isNull);
}

/// Herstart: een verse, ingelogde app met wat er in SharedPreferences
/// staat. Landt op de agenda, zonder speler-intro.
Future<void> _expectNoIntroAfterRestart(
  WidgetTester tester,
  ProviderContainer container,
) async {
  final saved = container.read(sharedPreferencesProvider);
  final prefs = {for (final k in saved.getKeys()) k: saved.get(k)!};
  await tester.pumpWidget(const SizedBox());
  final (restarted, _) = await pumpSignedIn(
    tester,
    teams: [ApiFixtures.vogelsMembership()],
    prefs: prefs,
  );
  await tester.pumpAndSettle();
  expect(_location(restarted), AppRoutes.agenda);
  expect(_key('player-intro-screen'), findsNothing);
}

void main() {
  group('speler-intro na het joinen', () {
    testWidgets('teamlink: aan-/afmelden, meldingen aan (pas dan de '
        'vraag), naar de agenda; niet opnieuw bij de volgende start', (
      tester,
    ) async {
      final push = FakePushMessaging(status: PushPermissionStatus.undecided);
      final (container, http) = await _joinViaTeamlink(tester, push: push);

      expect(_location(container), AppRoutes.playerIntro);
      expect(find.text('Zo meld je je aan of af'), findsOneWidget);
      expect(find.textContaining('Welkom bij Vogels 3!'), findsOneWidget);
      expect(_key('intro-dots-0'), findsOneWidget);
      expect(_key('intro-later'), findsOneWidget);
      expect(find.text('Volgende'), findsOneWidget);
      expect(push.permissionRequests, 0);

      await _tap(tester, _key('intro-next'));
      expect(_key('player-intro-step-push'), findsOneWidget);
      expect(_key('intro-dots-1'), findsOneWidget);
      expect(find.text('Mis niets van je team'), findsOneWidget);
      expect(_key('intro-later'), findsOneWidget);
      // Eerst de uitleg, nog geen systeemvraag.
      expect(push.permissionRequests, 0);

      await _tap(tester, _key('intro-push-enable'));
      expect(push.permissionRequests, 1);
      expect(_key('intro-push-granted'), findsOneWidget);
      expect(http.requestsTo(_devices), hasLength(1));
      expect(find.text('Naar de app'), findsOneWidget);

      await _tap(tester, _key('intro-next'));
      await _expectAgenda(tester, container);

      // Op de agenda opnieuw landen: geen intro meer.
      container.read(routerProvider).go(AppRoutes.home);
      await tester.pumpAndSettle();
      expect(_location(container), AppRoutes.agenda);

      await _expectNoIntroAfterRestart(tester, container);
    });

    testWidgets('meldingen geweigerd: geen aanmelding, uitleg dat het uit '
        'staat, dan naar de agenda', (tester) async {
      final push = FakePushMessaging(
        status: PushPermissionStatus.undecided,
        permission: PushPermission.denied,
      );
      final (container, http) = await _joinViaTeamlink(tester, push: push);
      await _tap(tester, _key('intro-next'));
      await _tap(tester, _key('intro-push-enable'));

      expect(push.permissionRequests, 1);
      expect(_key('intro-push-denied'), findsOneWidget);
      expect(http.requestsTo(_devices), isEmpty);

      await _tap(tester, _key('intro-next'));
      await _expectAgenda(tester, container);
    });

    testWidgets('niets te vragen over meldingen: één scherm, dan de agenda', (
      tester,
    ) async {
      // Push niet geconfigureerd (zoals zonder Firebase).
      final (container, _) = await _joinViaTeamlink(tester);

      expect(_key('player-intro-step-rsvp'), findsOneWidget);
      expect(_key('intro-dots-0'), findsNothing);
      expect(find.text('Naar de app'), findsOneWidget);
      expect(_key('intro-push-enable'), findsNothing);

      await _tap(tester, _key('intro-next'));
      await _expectAgenda(tester, container);
    });

    testWidgets('al toestemming gegeven: geen meldingen-stap', (tester) async {
      final push = FakePushMessaging();
      final (_, _) = await _joinViaTeamlink(tester, push: push);

      expect(find.text('Naar de app'), findsOneWidget);
      expect(_key('player-intro-step-push'), findsNothing);
      expect(push.permissionRequests, 0);
    });

    for (final page in [0, 1]) {
      testWidgets('"Later" op stap ${page + 1}: agenda, geen vraag, en na '
          'een herstart geen intro meer', (tester) async {
        final push = FakePushMessaging(status: PushPermissionStatus.undecided);
        final (container, _) = await _joinViaTeamlink(tester, push: push);
        for (var i = 0; i < page; i++) {
          await _tap(tester, _key('intro-next'));
        }
        expect(_key('intro-dots-$page'), findsOneWidget);

        await _tap(tester, _key('intro-later'));
        await _expectAgenda(tester, container);
        expect(push.permissionRequests, 0);
        // Wie oversloeg, krijgt de vraag later nog (na een aan-/afmelding).
        expect(await container.read(pushPromptProvider).shouldOffer(), isTrue);

        await _expectNoIntroAfterRestart(tester, container);
      });
    }

    testWidgets('Android-terug telt als "Later"', (tester) async {
      final (container, _) = await _joinViaTeamlink(tester);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _expectAgenda(tester, container);
    });

    testWidgets('bevestiglink uit de mail: ook de speler-intro', (
      tester,
    ) async {
      final (container, _) = await _open(
        tester,
        AppRoutes.joinConfirmLink(
          JoinFixtures.token,
          JoinFixtures.login,
          query: {'role': 'player', 'player': '12'},
        ),
        until: find.byKey(const Key('join-confirm-submit')),
        setup: (http) => http
          ..on(_confirmShow, 200, JoinFixtures.confirmation())
          ..on(_confirm, 200, JoinFixtures.tokenResponse(token: '42|conf')),
      );
      await _tap(tester, find.byKey(const Key('join-confirm-submit')));
      await pumpUntilFound(tester, _key('player-intro-step-rsvp'));
      expect(_location(container), AppRoutes.playerIntro);

      await _tap(tester, _key('intro-next'));
      await _expectAgenda(tester, container);
    });

    testWidgets('uitnodiging: aan-/afmelden en meldingen, dan de agenda', (
      tester,
    ) async {
      final push = FakePushMessaging(status: PushPermissionStatus.undecided);
      final (container, _) = await _open(
        tester,
        AppRoutes.inviteLink(JoinFixtures.invite),
        until: find.byKey(const Key('invite-accept')),
        // Nieuw account: alleen het team van de uitnodiging.
        teams: [ApiFixtures.vogelsMembership()],
        currentTeam: 3,
        push: push,
        setup: (http) => http
          ..on(_invite, 200, JoinFixtures.inviteInfo())
          ..on(_accept, 200, JoinFixtures.tokenResponse(token: '43|inv')),
      );
      await _tap(tester, find.byKey(const Key('invite-accept')));
      await pumpUntilFound(tester, _key('player-intro-step-rsvp'));
      await tester.pumpAndSettle();
      expect(_location(container), AppRoutes.playerIntro);

      await _tap(tester, _key('intro-next'));
      expect(_key('player-intro-step-push'), findsOneWidget);
      expect(push.permissionRequests, 0);
      await _tap(tester, _key('intro-push-enable'));
      expect(push.permissionRequests, 1);
      await _tap(tester, _key('intro-next'));
      await _expectAgenda(tester, container);

      await _expectNoIntroAfterRestart(tester, container);
    });
  });

  group('geen speler-intro', () {
    testWidgets('gewone login van een bestaande speler', (tester) async {
      final (container, _) = await pumpSignedIn(
        tester,
        teams: [ApiFixtures.vogelsMembership()],
      );
      await tester.pumpAndSettle();

      expect(_location(container), AppRoutes.agenda);
      expect(_key('player-intro-screen'), findsNothing);
      expect(
        container.read(sharedPreferencesProvider).getBool(_pendingKey),
        isNull,
      );
    });

    testWidgets('toeschouwer via de teamlink', (tester) async {
      final (container, _) = await _open(
        tester,
        AppRoutes.joinLink(JoinFixtures.token),
        until: find.byKey(const Key('join-role-spectator')),
        teams: [
          ApiFixtures.zwaluwenMembership(),
          ApiFixtures.membership(role: 'spectator'),
        ],
        setup: (http) => http
          ..on(_show, 200, JoinFixtures.link())
          ..on(_join, 200, JoinFixtures.tokenResponse()),
      );
      await _tap(tester, find.byKey(const Key('join-role-spectator')));
      await tester.enterText(find.byKey(const Key('join-name')), 'Oma Bakker');
      await tester.pump();
      await _tap(tester, find.byKey(const Key('join-next')));
      await _tap(tester, find.byKey(const Key('join-skip')));
      await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));

      expect(_location(container), AppRoutes.agenda);
      expect(container.read(currentMembershipProvider)?.team.id, 3);
      expect(_key('player-intro-screen'), findsNothing);
    });

    testWidgets('trainer via een uitnodiging: geen speler-intro', (
      tester,
    ) async {
      final (container, _) = await _open(
        tester,
        AppRoutes.inviteLink(JoinFixtures.invite),
        until: find.byKey(const Key('invite-accept')),
        teams: [ApiFixtures.membership(role: 'trainer')],
        currentTeam: 3,
        setup: (http) => http
          ..on(_invite, 200, JoinFixtures.inviteInfo())
          ..on(_accept, 200, JoinFixtures.tokenResponse(token: '43|inv')),
      );
      await _tap(tester, find.byKey(const Key('invite-accept')));
      await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));

      expect(_location(container), AppRoutes.agenda);
      expect(_key('player-intro-screen'), findsNothing);
      expect(
        container.read(sharedPreferencesProvider).getBool(_pendingKey),
        isNull,
      );
      // Ook niet via een directe link.
      container.read(routerProvider).go(AppRoutes.playerIntro);
      await tester.pumpAndSettle();
      expect(_location(container), AppRoutes.agenda);
    });

    testWidgets('uitnodiging van een speler die al in een ander team zit: '
        'niet zeker welk team nieuw is, dus geen intro', (tester) async {
      final (container, _) = await _open(
        tester,
        AppRoutes.inviteLink(JoinFixtures.invite),
        until: find.byKey(const Key('invite-accept')),
        currentTeam: 3,
        setup: (http) => http
          ..on(_invite, 200, JoinFixtures.inviteInfo())
          ..on(_accept, 200, JoinFixtures.tokenResponse(token: '43|inv')),
      );
      await _tap(tester, find.byKey(const Key('invite-accept')));
      await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));

      expect(_location(container), AppRoutes.agenda);
      expect(_key('player-intro-screen'), findsNothing);
      final prefs = container.read(sharedPreferencesProvider);
      expect(
        prefs.getKeys().where((k) => k.contains('player_intro_pending')),
        isEmpty,
      );
    });

    testWidgets('demo-team: geen speler-intro', (tester) async {
      final (container, _) = await _open(
        tester,
        AppRoutes.inviteLink(JoinFixtures.invite),
        until: find.byKey(const Key('invite-accept')),
        teams: [_demo(ApiFixtures.vogelsMembership())],
        currentTeam: 3,
        setup: (http) => http
          ..on(_invite, 200, JoinFixtures.inviteInfo())
          ..on(_accept, 200, JoinFixtures.tokenResponse(token: '43|inv')),
      );
      await _tap(tester, find.byKey(const Key('invite-accept')));
      await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));

      expect(_location(container), AppRoutes.agenda);
      expect(_key('player-intro-screen'), findsNothing);
    });
  });
}
