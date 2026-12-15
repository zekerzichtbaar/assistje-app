import 'package:assistje/core/api/api_client.dart';
import 'package:assistje/core/push/device_repository.dart';
import 'package:assistje/core/push/local_notifier.dart';
import 'package:assistje/core/push/push_messaging.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_b4.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/push/fake_push.dart';
import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/shell.dart';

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
  // Na het delen van de teamlink (trainer): zie onboarding_steps_test.dart.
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
