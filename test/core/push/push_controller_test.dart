import 'package:assistje/core/api/api_client.dart';
import 'package:assistje/core/auth/auth_controller.dart';
import 'package:assistje/core/deep_links/deep_link_handler.dart';
import 'package:assistje/core/push/device_repository.dart';
import 'package:assistje/core/push/local_notifier.dart';
import 'package:assistje/core/push/push_controller.dart';
import 'package:assistje/core/push/push_messaging.dart';
import 'package:assistje/core/push/push_prompt.dart';
import 'package:assistje/core/session/models/team_membership.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/test_app.dart';
import 'fake_push.dart';

/// Auth-status die de test zelf zet.
class _FakeAuth extends AuthController {
  _FakeAuth(this.initial);

  final AuthStatus initial;

  @override
  AuthStatus build() => initial;

  // ignore: use_setters_to_change_properties
  void set(AuthStatus status) => state = status;
}

/// Legt push-data vast in plaats van te navigeren.
class _RecordingHandler extends DeepLinkHandler {
  _RecordingHandler(super.ref, this.opened);

  final List<Map<String, String>> opened;

  @override
  Future<void> handlePushData(Map<String, String> data) async =>
      opened.add(data);
}

const _eventData = {
  'url': '/events/12',
  'team_id': '3',
  'team_slug': 'vogels-3',
};
const _eventMessage = PushMessage(
  id: 'm1',
  data: _eventData,
  title: 'Nieuwe wedstrijd',
  body: 'Za 12 okt tegen De Zwaluwen',
);

void main() {
  late TestBackend backend;
  late FakePushMessaging messaging;
  late FakeLocalNotifier notifier;
  late List<Map<String, String>> opened;

  Future<ProviderContainer> start({
    AuthStatus auth = AuthStatus.signedIn,
    bool configured = true,
    FakePushMessaging? push,
    FakeLocalNotifier? local,
    TestBackend? reuseBackend,
    Map<String, Object>? prefs,
    bool demo = false,
  }) async {
    if (reuseBackend == null) {
      backend = TestBackend(token: '12|abc', prefs: prefs);
      await backend.init();
      backend.http.on('POST /devices', 201, {
        'data': {'id': 42, 'platform': 'ios', 'app_version': '1.0.0+1'},
      });
    }
    messaging = push ?? FakePushMessaging();
    notifier = local ?? FakeLocalNotifier();
    opened = [];
    final container = ProviderContainer(
      overrides: [
        ...backend.overrides,
        authControllerProvider.overrideWith(() => _FakeAuth(auth)),
        if (configured) pushMessagingProvider.overrideWithValue(messaging),
        localNotifierProvider.overrideWithValue(notifier),
        deepLinkHandlerProvider.overrideWith(
          (ref) => _RecordingHandler(ref, opened),
        ),
        currentMembershipProvider.overrideWithValue(_membership(demo: demo)),
        deviceRepositoryProvider.overrideWith(
          (ref) => DeviceRepository(
            ref.watch(apiClientProvider),
            platform: TargetPlatform.iOS,
          ),
        ),
      ],
      retry: (_, _) => null,
    );
    addTearDown(container.dispose);
    // Zoals `AssistjeApp`.
    container.listen(pushControllerProvider, (_, _) {});
    await settle();
    return container;
  }

  void setAuth(ProviderContainer container, AuthStatus status) =>
      (container.read(authControllerProvider.notifier) as _FakeAuth).set(
        status,
      );

  List<RecordedRequest> registrations() =>
      backend.http.requestsTo('POST /devices');

  test('niet geconfigureerd: inert, geen Firebase- of API-aanroep', () async {
    final container = await start(configured: false);

    expect(container.read(pushControllerProvider), isNull);
    expect(messaging.permissionRequests, 0);
    expect(notifier.initialized, isFalse);
    expect(backend.http.requests, isEmpty);
  });

  test('ingelogd bij opstart met toestemming: aanmelden met '
      'token/platform/app_version, zonder vraag', () async {
    await start();

    expect(messaging.permissionRequests, 0);
    expect(registrations(), hasLength(1));
    expect(registrations().single.body, {
      'token': 'fcm-token-1',
      'platform': 'ios',
      'app_version': '1.0.0+1',
    });
    expect(registrations().single.authorization, 'Bearer 12|abc');
  });

  test('uitgelogd bij opstart: aanmelden pas na inloggen, nooit een '
      'vraag', () async {
    final container = await start(auth: AuthStatus.signedOut);
    expect(messaging.permissionRequests, 0);
    expect(registrations(), isEmpty);

    setAuth(container, AuthStatus.signedIn);
    await settle();

    expect(messaging.permissionRequests, 0);
    expect(registrations(), hasLength(1));
  });

  test('nieuwe gebruiker zonder pushbeslissing: na inloggen geen '
      'systeemvraag en geen aanmelding', () async {
    final container = await start(
      auth: AuthStatus.signedOut,
      push: FakePushMessaging(status: PushPermissionStatus.undecided),
    );
    setAuth(container, AuthStatus.signedIn);
    await settle();
    messaging.foreground.add(_eventMessage);
    await settle();

    expect(messaging.permissionRequests, 0);
    expect(registrations(), isEmpty);
    expect(notifier.shown, isEmpty);
    expect(container.read(pushControllerProvider)!.isActive, isTrue);
  });

  test('requestPermission: vraagt pas dan, en meldt bij ja meteen aan '
      '(ook voorgrond en refresh)', () async {
    final container = await start(
      push: FakePushMessaging(status: PushPermissionStatus.undecided),
    );
    expect(registrations(), isEmpty);

    final result = await container
        .read(pushControllerProvider)!
        .requestPermission();
    await settle();

    expect(result, PushPermission.granted);
    expect(messaging.permissionRequests, 1);
    expect(registrations(), hasLength(1));

    messaging.tokenRefresh.add('fcm-token-2');
    messaging.foreground.add(_eventMessage);
    await settle();
    expect(registrations(), hasLength(2));
    expect(notifier.shown, [_eventMessage]);
  });

  test('requestPermission geweigerd: geen aanmelding', () async {
    final container = await start(
      push: FakePushMessaging(
        status: PushPermissionStatus.undecided,
        permission: PushPermission.denied,
      ),
    );
    final result = await container
        .read(pushControllerProvider)!
        .requestPermission();
    await settle();

    expect(result, PushPermission.denied);
    expect(messaging.permissionRequests, 1);
    expect(registrations(), isEmpty);
  });

  test('requestPermission uitgelogd: geen vraag', () async {
    final container = await start(
      auth: AuthStatus.signedOut,
      push: FakePushMessaging(status: PushPermissionStatus.undecided),
    );
    final result = await container
        .read(pushControllerProvider)!
        .requestPermission();

    expect(result, PushPermission.denied);
    expect(messaging.permissionRequests, 0);
  });

  test('requestPermission terwijl er al toestemming is: niet dubbel '
      'aanmelden', () async {
    final container = await start();
    await container.read(pushControllerProvider)!.requestPermission();
    await settle();

    expect(registrations(), hasLength(1));
  });

  test(
    'elke nieuwe login meldt opnieuw aan; uitloggen stopt luisteren',
    () async {
      final container = await start();
      expect(registrations(), hasLength(1));

      setAuth(container, AuthStatus.signedOut);
      await settle();
      messaging.tokenRefresh.add('fcm-token-2');
      messaging.foreground.add(_eventMessage);
      await settle();
      expect(registrations(), hasLength(1));
      expect(notifier.shown, isEmpty);

      setAuth(container, AuthStatus.signedIn);
      await settle();
      expect(registrations(), hasLength(2));
    },
  );

  test('token-refresh meldt het nieuwe token aan', () async {
    await start();
    messaging.tokenRefresh.add('fcm-token-2');
    await settle();

    expect(registrations().map((r) => (r.body! as Map)['token']), [
      'fcm-token-1',
      'fcm-token-2',
    ]);
  });

  test('toestemming eerder geweigerd: geen vraag, geen aanmelding, geen '
      'voorgrondmeldingen', () async {
    await start(push: FakePushMessaging(status: PushPermissionStatus.denied));
    expect(messaging.permissionRequests, 0);
    messaging.tokenRefresh.add('fcm-token-2');
    messaging.foreground.add(_eventMessage);
    await settle();

    expect(registrations(), isEmpty);
    expect(notifier.shown, isEmpty);
  });

  test(
    'geen token (nog geen APNs-token): niets aanmelden, wel bij refresh',
    () async {
      await start(push: FakePushMessaging(token: null));
      expect(registrations(), isEmpty);

      messaging.tokenRefresh.add('fcm-token-late');
      await settle();
      expect(registrations(), hasLength(1));
    },
  );

  test(
    'API-fout wordt geslikt en bij de volgende start opnieuw geprobeerd',
    () async {
      backend = TestBackend(token: '12|abc');
      await backend.init();
      backend.http.on('POST /devices', 500, {'message': 'Server Error'});
      final first = await start(reuseBackend: backend);
      expect(registrations(), hasLength(1));
      expect(first.read(pushControllerProvider)!.isActive, isTrue);
      first.dispose();

      backend.http.on('POST /devices', 201, {
        'data': {'id': 42},
      });
      await start(reuseBackend: backend);
      expect(registrations(), hasLength(2));
    },
  );

  test('toestemmingscheck bij inloggen mislukt: bij hervatten opnieuw '
      'kijken en dan aanmelden, nooit vragen', () async {
    final container = await start(
      push: FakePushMessaging()..statusFailures = 1,
    );
    expect(registrations(), isEmpty);

    await container.read(pushControllerProvider)!.resume();
    await settle();

    expect(registrations(), hasLength(1));
    expect(messaging.permissionRequests, 0);

    // Al aangemeld: hervatten doet niets meer.
    await container.read(pushControllerProvider)!.resume();
    await settle();
    expect(registrations(), hasLength(1));
  });

  test('toestemming later in de instellingen aangezet: bij hervatten '
      'aangemeld', () async {
    final container = await start(
      push: FakePushMessaging(status: PushPermissionStatus.denied),
    );
    expect(registrations(), isEmpty);

    messaging.status = PushPermissionStatus.granted;
    await container.read(pushControllerProvider)!.resume();
    await settle();

    expect(registrations(), hasLength(1));
  });

  test('hervatten uitgelogd: niets', () async {
    final container = await start(auth: AuthStatus.signedOut);
    await container.read(pushControllerProvider)!.resume();
    await settle();

    expect(registrations(), isEmpty);
  });

  test('tik op melding (achtergrond) → handlePushData', () async {
    await start();
    messaging.opened.add(_eventMessage);
    await settle();

    expect(opened, [_eventData]);
  });

  test(
    'koude start vanaf een melding → handlePushData, ook uitgelogd',
    () async {
      await start(
        auth: AuthStatus.signedOut,
        push: FakePushMessaging(initialMessage: _eventMessage),
      );

      expect(opened, [_eventData]);
    },
  );

  test(
    'voorgrondbericht → lokale melding; tik daarop → handlePushData',
    () async {
      await start();
      messaging.foreground.add(_eventMessage);
      await settle();

      expect(notifier.shown, [_eventMessage]);
      expect(opened, isEmpty);

      notifier.tap(_eventMessage);
      await settle();
      expect(opened, [_eventData]);
    },
  );

  test('data-only voorgrondbericht wordt niet getoond', () async {
    await start();
    messaging.foreground.add(const PushMessage(data: _eventData));
    await settle();

    expect(notifier.shown, isEmpty);
  });

  test('app gestart door tik op een lokale melding → handlePushData', () async {
    await start(local: FakeLocalNotifier(launchData: _eventData));

    expect(opened, [_eventData]);
  });

  group('PushPrompt', () {
    FakePushMessaging undecided() =>
        FakePushMessaging(status: PushPermissionStatus.undecided);

    test('nog niets besloten: aanbieden; claimOffer maar één keer', () async {
      final container = await start(push: undecided());
      final prompt = container.read(pushPromptProvider);

      expect(await prompt.shouldOffer(), isTrue);
      expect(await prompt.claimOffer(), isTrue);
      expect(await prompt.claimOffer(), isFalse);
      expect(await prompt.shouldOffer(), isFalse);
      expect(messaging.permissionRequests, 0);
    });

    test('twee claimOffers tegelijk: maar één komt door', () async {
      final container = await start(push: undecided());
      final prompt = container.read(pushPromptProvider);

      final results = await Future.wait([
        prompt.claimOffer(),
        prompt.claimOffer(),
      ]);

      expect(results.where((r) => r), hasLength(1));
    });

    test(
      'claimOffer zonder aanbod houdt een latere poging niet tegen',
      () async {
        final container = await start(
          push: FakePushMessaging(status: PushPermissionStatus.denied),
        );
        final prompt = container.read(pushPromptProvider);

        expect(await prompt.claimOffer(), isFalse);
        messaging.status = PushPermissionStatus.undecided;
        expect(await prompt.claimOffer(), isTrue);
      },
    );

    test('ask: systeemvraag en daarna aangemeld; daarna niet meer '
        'aanbieden', () async {
      final container = await start(push: undecided());
      final prompt = container.read(pushPromptProvider);

      expect(await prompt.ask(), PushPermission.granted);
      await settle();

      expect(messaging.permissionRequests, 1);
      expect(registrations(), hasLength(1));
      expect(await prompt.shouldOffer(), isFalse);
    });

    test('niet aanbieden: al toestemming, geweigerd, demo, al gevraagd, '
        'uitgelogd of geen push', () async {
      Future<bool> offer(ProviderContainer c) =>
          c.read(pushPromptProvider).shouldOffer();

      expect(await offer(await start()), isFalse);
      expect(
        await offer(
          await start(
            push: FakePushMessaging(status: PushPermissionStatus.denied),
          ),
        ),
        isFalse,
      );
      expect(await offer(await start(push: undecided(), demo: true)), isFalse);
      expect(
        await offer(
          await start(push: undecided(), prefs: {PushPrompt.askedKey: true}),
        ),
        isFalse,
      );
      expect(
        await offer(await start(push: undecided(), auth: AuthStatus.signedOut)),
        isFalse,
      );
      expect(await offer(await start(configured: false)), isFalse);
    });
  });
}

TeamMembership _membership({bool demo = false}) {
  final json = ApiFixtures.membership();
  if (demo) {
    json['team'] = {...(json['team'] as Map<String, dynamic>), 'is_demo': true};
  }
  return TeamMembership.fromJson(json);
}

/// Laat microtasks en nep-HTTP-antwoorden doorlopen.
Future<void> settle() => pumpEventQueue(times: 50);
