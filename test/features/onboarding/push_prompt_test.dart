import 'package:assistje/core/api/api_client.dart';
import 'package:assistje/core/push/device_repository.dart';
import 'package:assistje/core/push/local_notifier.dart';
import 'package:assistje/core/push/push_messaging.dart';
import 'package:assistje/core/push/push_prompt.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_b4.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/push/fake_push.dart';
import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../player_management/pm_fixtures.dart';

const _devices = 'POST /devices';
const _rsvpRoute = 'PATCH /teams/3/events/412/attendance';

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

void _devicesRoute(FakeHttpAdapter http) => http.on(_devices, 201, {
  'data': {'id': 42, 'platform': 'ios', 'app_version': '1.0.0+1'},
});

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pumpAndSettle();
  await tester.tap(_key(key));
  await tester.pumpAndSettle();
}

void main() {
  group('trainer-intro: meldingen-stap', () {
    final trainer = ApiFixtures.membership(
      role: 'trainer',
      onboardingOpen: true,
    );

    Future<(ProviderContainer, FakeHttpAdapter)> start(
      WidgetTester tester,
      FakePushMessaging push,
    ) async {
      final (container, backend) = await pumpSignedIn(
        tester,
        teams: [trainer],
        introSeen: false,
        overrides: _pushOverrides(push),
        setup: (http) {
          http.on('GET /teams/3/teamlink', 200, PmFixtures.teamLink());
          _devicesRoute(http);
        },
        waitFor: _key('intro-invite-active'),
      );
      await tester.pumpAndSettle();
      return (container, backend.http);
    }

    testWidgets('na inloggen geen vraag; "Meldingen aanzetten" stelt hem, '
        'meldt het token aan en daarna "Naar de app"', (tester) async {
      final push = FakePushMessaging(status: PushPermissionStatus.undecided);
      final (container, http) = await start(tester, push);

      expect(push.permissionRequests, 0);
      expect(http.requestsTo(_devices), isEmpty);

      for (var i = 0; i < 3; i++) {
        await _tap(tester, 'intro-next');
      }
      expect(_key('intro-step-push'), findsOneWidget);
      expect(_key('intro-dots-3'), findsOneWidget);
      expect(find.text('Mis niets van je team'), findsOneWidget);
      expect(_key('intro-later'), findsOneWidget);
      expect(_key('intro-next'), findsNothing);
      // Nog steeds niets gevraagd: eerst de uitleg.
      expect(push.permissionRequests, 0);

      await _tap(tester, 'intro-push-enable');

      expect(push.permissionRequests, 1);
      expect(http.requestsTo(_devices), hasLength(1));
      expect(
        (http.requestsTo(_devices).single.body! as Map)['token'],
        'fcm-token-1',
      );
      expect(_key('intro-push-granted'), findsOneWidget);
      expect(find.text('Naar de app'), findsOneWidget);

      await _tap(tester, 'intro-next');
      await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));
      expect(container.read(routerProvider).state.uri.path, AppRoutes.agenda);
      expect(
        container.read(sharedPreferencesProvider).getBool(PushPrompt.askedKey),
        isTrue,
      );
    });

    testWidgets('geweigerd: geen aanmelding, uitleg dat het uit staat', (
      tester,
    ) async {
      final push = FakePushMessaging(
        status: PushPermissionStatus.undecided,
        permission: PushPermission.denied,
      );
      final (_, http) = await start(tester, push);
      for (var i = 0; i < 3; i++) {
        await _tap(tester, 'intro-next');
      }
      await _tap(tester, 'intro-push-enable');

      expect(push.permissionRequests, 1);
      expect(http.requestsTo(_devices), isEmpty);
      expect(_key('intro-push-denied'), findsOneWidget);
      expect(find.text('Naar de app'), findsOneWidget);
    });

    testWidgets('"Later" op de meldingen-stap: geen vraag', (tester) async {
      final push = FakePushMessaging(status: PushPermissionStatus.undecided);
      final (container, _) = await start(tester, push);
      for (var i = 0; i < 3; i++) {
        await _tap(tester, 'intro-next');
      }
      await _tap(tester, 'intro-later');
      await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));

      expect(push.permissionRequests, 0);
      // De vraag komt later nog (na een aan- of afmelding).
      expect(await container.read(pushPromptProvider).shouldOffer(), isTrue);
    });

    testWidgets('al toestemming: token zonder vraag aangemeld, en geen '
        'meldingen-stap', (tester) async {
      final push = FakePushMessaging();
      final (_, http) = await start(tester, push);

      expect(push.permissionRequests, 0);
      expect(http.requestsTo(_devices), hasLength(1));

      await _tap(tester, 'intro-next');
      await _tap(tester, 'intro-next');
      expect(_key('intro-step-lineup'), findsOneWidget);
      expect(find.text('Naar de app'), findsOneWidget);
      expect(_key('intro-step-push'), findsNothing);
    });
  });

  group('na de eerste aan-/afmelding', () {
    final player = ApiFixtures.membership();

    Future<(ProviderContainer, FakeHttpAdapter)> start(
      WidgetTester tester,
      FakePushMessaging push, {
      Map<String, dynamic>? membership,
    }) async {
      final (container, backend) = await pumpSignedIn(
        tester,
        teams: [membership ?? player],
        agenda: ApiFixtures.agendaResponse(),
        overrides: _pushOverrides(push),
        setup: (http) {
          _devicesRoute(http);
          http.on(
            _rsvpRoute,
            200,
            ApiFixtures.attendanceResponse(status: 'present', reason: null),
          );
        },
      );
      await tester.pumpAndSettle();
      return (container, backend.http);
    }

    Future<void> rsvp(WidgetTester tester, String status) async {
      // Het agenda-rondje [status] in de rij van wedstrijd 412.
      await tester.tap(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is B4EventRow && w.event.id == 412,
          ),
          matching: _key('b4-rsvp-$status'),
        ),
      );
      await tester.pumpAndSettle();
      // Daan zegt kort iets over de aanmelding; die ballon ligt onderin over
      // de knoppen van de sheet. Wegtikken.
      final note = find.byKey(const Key('presenter-note'));
      if (note.evaluate().isNotEmpty) {
        await tester.tap(note);
        await tester.pumpAndSettle();
      }
    }

    testWidgets('uitleg, pas dan de systeemvraag; daarna nooit meer', (
      tester,
    ) async {
      final push = FakePushMessaging(status: PushPermissionStatus.undecided);
      final (_, http) = await start(tester, push);
      expect(push.permissionRequests, 0);

      await rsvp(tester, 'present');
      expect(_key('push-prompt-sheet'), findsOneWidget);
      expect(find.text('Meldingen aanzetten?'), findsOneWidget);
      expect(push.permissionRequests, 0);

      await _tap(tester, 'push-prompt-enable');
      expect(_key('push-prompt-sheet'), findsNothing);
      expect(push.permissionRequests, 1);
      expect(http.requestsTo(_devices), hasLength(1));

      await rsvp(tester, 'present');
      expect(_key('push-prompt-sheet'), findsNothing);
      expect(push.permissionRequests, 1);
    });

    testWidgets('"Niet nu": geen vraag, en ook niet bij de volgende '
        'aanmelding', (tester) async {
      final push = FakePushMessaging(status: PushPermissionStatus.undecided);
      await start(tester, push);

      await rsvp(tester, 'present');
      await _tap(tester, 'push-prompt-later');
      expect(_key('push-prompt-sheet'), findsNothing);

      await rsvp(tester, 'present');
      expect(_key('push-prompt-sheet'), findsNothing);
      expect(push.permissionRequests, 0);
    });

    testWidgets('al besloten of demo: geen uitleg', (tester) async {
      final granted = FakePushMessaging();
      await start(tester, granted);
      await rsvp(tester, 'present');
      expect(_key('push-prompt-sheet'), findsNothing);
      expect(granted.permissionRequests, 0);

      await tester.pumpWidget(const SizedBox());
      final denied = FakePushMessaging(status: PushPermissionStatus.denied);
      await start(tester, denied);
      await rsvp(tester, 'present');
      expect(_key('push-prompt-sheet'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      final demo = ApiFixtures.membership();
      demo['team'] = {
        ...(demo['team'] as Map<String, dynamic>),
        'is_demo': true,
      };
      final undecided = FakePushMessaging(
        status: PushPermissionStatus.undecided,
      );
      await start(tester, undecided, membership: demo);
      await rsvp(tester, 'present');
      expect(_key('push-prompt-sheet'), findsNothing);
      expect(undecided.permissionRequests, 0);
    });
  });
}
