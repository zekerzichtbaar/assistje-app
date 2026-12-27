import 'package:assistje/core/api/api_client.dart';
import 'package:assistje/core/api/cache_for.dart';
import 'package:assistje/core/push/device_repository.dart';
import 'package:assistje/core/push/local_notifier.dart';
import 'package:assistje/core/push/push_messaging.dart';
import 'package:assistje/core/push/push_prompt.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/app_buttons.dart';
import 'package:assistje/core/widgets/daan_bubble.dart';
import 'package:assistje/features/onboarding/application/onboarding_controller.dart';
import 'package:assistje/features/player_management/application/share_service.dart';
import 'package:assistje/features/schedule/application/schedule_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/push/fake_push.dart';
import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../player_management/pm_fixtures.dart';
import '../schedule/schedule_import_fixtures.dart';
import 'onboarding_fixtures.dart';

/// "Aan de slag": stap 1 deelt de teamlink zelf (WhatsApp, kopiëren, QR) en
/// vraagt daarna eenmalig om meldingen; stap 2 koppelt het programma of laat
/// het ons invoeren.

const _show = 'GET /teams/3/onboarding';
const _link = 'GET /teams/3/teamlink';
const _create = 'POST /teams/3/teamlink';
const _request = 'POST /teams/3/schedule/request';
const _devices = 'POST /devices';
const _url = 'https://vogels3.assistje.nl/meedoen/Xk3abc';

/// Neemt op wat er gedeeld en gekopieerd wordt.
class _FakeShare extends ShareService {
  final shared = <({String text, String? subject})>[];
  final copied = <String>[];

  /// `false`: the share menu was closed without choosing anything.
  bool chosen = true;

  @override
  Future<bool> share(String text, {String? subject, Rect? origin}) async {
    shared.add((text: text, subject: subject));
    return chosen;
  }

  @override
  Future<void> copy(String text) async => copied.add(text);
}

Finder _key(String key) => find.byKey(ValueKey(key));

class _App {
  _App(this.container, this.http, this.share, this.push);

  final ProviderContainer container;
  final FakeHttpAdapter http;
  final _FakeShare share;
  final FakePushMessaging push;

  String get location => container.read(routerProvider).state.uri.path;
}

/// Opent "Aan de slag" van een trainer met [checklist]. Push werkt hier;
/// [push] bepaalt wat dit toestel al besloot (standaard: nog niets).
Future<_App> _open(
  WidgetTester tester, {
  required Map<String, dynamic> checklist,
  Map<String, dynamic>? teamLink,
  FakePushMessaging? push,
  Map<String, dynamic>? membership,
  Map<String, Object> prefs = const {},
  void Function(FakeHttpAdapter http)? setup,
  Finder? until,
}) async {
  final share = _FakeShare();
  final messaging =
      push ?? FakePushMessaging(status: PushPermissionStatus.undecided);
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [
      membership ??
          ApiFixtures.membership(role: 'trainer', onboardingOpen: true),
    ],
    prefs: prefs,
    overrides: [
      shareServiceProvider.overrideWithValue(share),
      pushMessagingProvider.overrideWithValue(messaging),
      localNotifierProvider.overrideWithValue(FakeLocalNotifier()),
      deviceRepositoryProvider.overrideWith(
        (ref) => DeviceRepository(
          ref.watch(apiClientProvider),
          platform: TargetPlatform.iOS,
        ),
      ),
    ],
    setup: (http) {
      http
        ..on(_show, 200, checklist)
        ..on(_link, 200, teamLink ?? PmFixtures.teamLink())
        ..on(_devices, 201, {
          'data': {'id': 42, 'platform': 'ios', 'app_version': '1.0.0+1'},
        });
      setup?.call(http);
    },
  );
  container.read(routerProvider).go(AppRoutes.onboarding);
  await pumpUntilFound(tester, until ?? _key('onboarding-screen'));
  await tester.pumpAndSettle();
  return _App(container, backend.http, share, messaging);
}

/// Stap 1 is aan de beurt.
Map<String, dynamic> _teamStep() => OnboardingFixtures.checklist(
  teamDone: false,
  scheduleDone: false,
  withMatch: false,
);

/// Stap 2 is aan de beurt.
Map<String, dynamic> _scheduleStep({String? request = 'available'}) =>
    OnboardingFixtures.checklist(
      scheduleDone: false,
      scheduleRequest: request,
      withMatch: false,
    );

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _settleToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

/// Ligt er een toast over de sheet? Eerst laten verdwijnen.
Future<void> _tapInSheet(WidgetTester tester, String key) async {
  await _settleToast(tester);
  await _tap(tester, _key(key));
}

void main() {
  testWidgets('een wedstrijd erbij: de stap is meteen af', (tester) async {
    final app = await _open(tester, checklist: _scheduleStep());
    app.http
      ..on('DELETE /teams/3/schedule/412', 204)
      ..on(_show, 200, OnboardingFixtures.checklist());
    expect(find.text('EERSTE STAPPEN · 1 VAN 3'), findsOneWidget);

    // Any write to the schedule counts; deleting is the shortest one.
    final done = app.container.read(scheduleWriterProvider).delete(3, 412);
    await tester.pumpAndSettle();
    expect(await done, isNull);
    await tester.pumpAndSettle();
    expect(find.text('EERSTE STAPPEN · 2 VAN 3'), findsOneWidget);
  });

  group('stap 1: team uitnodigen', () {
    testWidgets('Daan zegt wat de bedoeling is; Deel de link, Kopieer en '
        'QR staan in de stap, zonder knop naar een ander scherm', (
      tester,
    ) async {
      await _open(
        tester,
        checklist: _teamStep(),
        until: _key('onboarding-invite-active'),
      );

      final daan = tester.widget<DaanBubble>(_key('onboarding-summary'));
      expect(daan.text, startsWith('Hoi, ik ben Daan.'));
      final step = _key('onboarding-step-team');
      for (final (key, label) in [
        ('onboarding-invite-share', 'Link delen'),
        ('onboarding-invite-copy', 'Kopiëren'),
        ('onboarding-invite-qr', 'QR-code'),
      ]) {
        expect(find.descendant(of: step, matching: _key(key)), findsOneWidget);
        expect(
          find.descendant(of: _key(key), matching: find.text(label)),
          findsOneWidget,
        );
      }
      expect(_key('onboarding-step-team-cta'), findsNothing);
    });

    testWidgets('"Link delen" deelt het teamlinkbericht met de link', (
      tester,
    ) async {
      final app = await _open(
        tester,
        checklist: _teamStep(),
        push: FakePushMessaging(),
        until: _key('onboarding-invite-active'),
      );

      await _tap(tester, _key('onboarding-invite-share'));

      expect(app.share.shared, hasLength(1));
      expect(app.share.shared.single.text, contains('Vogels 3'));
      expect(app.share.shared.single.text, endsWith(_url));
      expect(app.share.shared.single.subject, 'Doe mee met Vogels 3');
    });

    testWidgets('kopiëren zet hetzelfde bericht klaar', (tester) async {
      final app = await _open(
        tester,
        checklist: _teamStep(),
        push: FakePushMessaging(),
        until: _key('onboarding-invite-active'),
      );

      await _tap(tester, _key('onboarding-invite-copy'));

      expect(app.share.copied.single, endsWith(_url));
      expect(find.text('Gekopieerd'), findsOneWidget);
      await _settleToast(tester);
    });

    testWidgets('QR-code in een sheet', (tester) async {
      await _open(
        tester,
        checklist: _teamStep(),
        until: _key('onboarding-invite-active'),
      );

      await _tap(tester, _key('onboarding-invite-qr'));

      final qr = tester.widget<QrImageView>(_key('tl-qr'));
      expect(qr.semanticsLabel, 'QR-code naar de teamlink van Vogels 3');
      // Alleen een QR laten zien is nog geen delen: geen meldingenvraag.
      expect(_key('push-prompt-sheet'), findsNothing);
    });

    for (final state in ['expired', 'none']) {
      testWidgets('geen werkende link ($state): aanmaken en dan delen', (
        tester,
      ) async {
        final app = await _open(
          tester,
          checklist: _teamStep(),
          push: FakePushMessaging(),
          teamLink: PmFixtures.teamLink(state: state),
          setup: (http) => http.on(_create, 201, PmFixtures.teamLink()),
          until: _key('onboarding-invite-no-link'),
        );
        expect(_key('onboarding-invite-share'), findsNothing);

        await _tap(tester, _key('onboarding-invite-create'));

        expect(app.http.requestsTo(_create), hasLength(1));
        expect(_key('onboarding-invite-active'), findsOneWidget);
        await _tap(tester, _key('onboarding-invite-share'));
        expect(app.share.shared.single.text, endsWith(_url));
      });
    }

    testWidgets('ingetrokken link: eigen uitleg en aanmaken', (tester) async {
      await _open(
        tester,
        checklist: _teamStep(),
        teamLink: PmFixtures.teamLink(state: 'revoked'),
        until: _key('onboarding-invite-revoked'),
      );
      expect(find.textContaining('ingetrokken'), findsOneWidget);
      expect(_key('onboarding-invite-create'), findsOneWidget);
    });

    testWidgets('laden mislukt: gewone taal met opnieuw proberen', (
      tester,
    ) async {
      final app = await _open(
        tester,
        checklist: _teamStep(),
        setup: (http) => http.on(_link, 500, const {'message': 'Kapot'}),
        until: _key('onboarding-invite-error'),
      );
      expect(find.textContaining('De teamlink kwam niet binnen.'), findsOne);

      app.http.on(_link, 200, PmFixtures.teamLink());
      await _tap(tester, _key('onboarding-invite-retry'));

      expect(_key('onboarding-invite-active'), findsOneWidget);
    });
  });

  group('after sharing (B-014)', () {
    String daan(WidgetTester tester) =>
        tester.widget<DaanBubble>(_key('onboarding-summary')).text!;

    testWidgets('every open step has a button, also before sharing', (
      tester,
    ) async {
      final app = await _open(
        tester,
        checklist: _teamStep(),
        until: _key('onboarding-invite-active'),
      );

      for (final (step, button) in [
        ('team', 'onboarding-invite-share'),
        ('schedule', 'onboarding-schedule-link'),
        ('attendance', 'onboarding-step-attendance-cta'),
      ]) {
        expect(
          find.descendant(
            of: _key('onboarding-step-$step'),
            matching: _key(button),
          ),
          findsOneWidget,
          reason: step,
        );
      }
      // One button stands out: the step to do first.
      expect(find.byType(PrimaryButton), findsOneWidget);

      await _tap(tester, _key('onboarding-step-attendance-cta'));
      expect(app.location, AppRoutes.agenda);
    });

    testWidgets('sharing worked: the step says so and the matches are next', (
      tester,
    ) async {
      final app = await _open(
        tester,
        checklist: _teamStep(),
        push: FakePushMessaging(),
        until: _key('onboarding-invite-active'),
      );
      expect(_key('onboarding-step-team-waiting'), findsNothing);

      await _tap(tester, _key('onboarding-invite-share'));

      expect(
        find.descendant(
          of: _key('onboarding-step-team'),
          matching: find.text('Gedeeld. Nu wachten op je spelers.'),
        ),
        findsOneWidget,
      );
      expect(daan(tester), startsWith('Nu de wedstrijden.'));
      expect(
        tester.widget(_key('onboarding-schedule-link')),
        isA<PrimaryButton>(),
      );
      // Sharing again stays possible.
      expect(
        tester.widget(_key('onboarding-invite-share')),
        isA<SecondaryButton>(),
      );
      expect(
        app.container
            .read(sharedPreferencesProvider)
            .getBool(TeamLinkShared.key(7, 3)),
        isTrue,
      );
    });

    testWidgets('closing the share menu is not sharing', (tester) async {
      final app = await _open(
        tester,
        checklist: _teamStep(),
        until: _key('onboarding-invite-active'),
      );
      app.share.chosen = false;

      await _tap(tester, _key('onboarding-invite-share'));

      expect(find.text('Gedeeld. Nu wachten op je spelers.'), findsNothing);
      expect(_key('push-prompt-sheet'), findsNothing);
    });

    testWidgets(
      'still known after a restart; only waiting left: Daan says it',
      (tester) async {
        await _open(
          tester,
          checklist: OnboardingFixtures.checklist(
            teamDone: false,
            scheduleRequest: 'pending',
            withMatch: false,
          ),
          prefs: {TeamLinkShared.key(7, 3): true},
          until: _key('onboarding-invite-active'),
        );
        expect(daan(tester), 'Gedeeld. Nu wachten op je spelers.');
      },
    );

    testWidgets('a new link still has to be shared', (tester) async {
      await _open(
        tester,
        checklist: _teamStep(),
        teamLink: PmFixtures.teamLink(state: 'revoked'),
        prefs: {TeamLinkShared.key(7, 3): true},
        setup: (http) => http.on(_create, 201, PmFixtures.teamLink()),
        until: _key('onboarding-invite-revoked'),
      );

      await _tap(tester, _key('onboarding-invite-create'));

      expect(find.text('Gedeeld. Nu wachten op je spelers.'), findsNothing);
      expect(daan(tester), startsWith('Hoi, ik ben Daan.'));
    });

    testWidgets('back in the app after a while: the steps are up to date', (
      tester,
    ) async {
      addTearDown(() => cacheClock = DateTime.now);
      final app = await _open(
        tester,
        checklist: _teamStep(),
        until: _key('onboarding-invite-active'),
      );
      app.http.on(_show, 200, _scheduleStep());

      cacheClock = () => DateTime.now().add(const Duration(minutes: 5));
      notifyAppResumed();
      await tester.pumpAndSettle();

      expect(_key('onboarding-step-team-done'), findsOneWidget);
    });
  });

  group('meldingen na het delen', () {
    testWidgets('nog niets besloten: na het delen eerst Daans uitleg, de '
        'systeemvraag pas na "Meldingen aanzetten"', (tester) async {
      final app = await _open(
        tester,
        checklist: _teamStep(),
        until: _key('onboarding-invite-active'),
      );
      // Openen alleen vraagt niets.
      expect(_key('push-prompt-sheet'), findsNothing);
      expect(app.push.permissionRequests, 0);

      await _tap(tester, _key('onboarding-invite-share'));

      expect(_key('push-prompt-sheet'), findsOneWidget);
      final daan = tester.widget<DaanBubble>(_key('push-prompt-daan'));
      expect(daan.title, startsWith('Gedeeld!'));
      expect(app.push.permissionRequests, 0);

      await _tap(tester, _key('push-prompt-enable'));

      expect(_key('push-prompt-sheet'), findsNothing);
      expect(app.push.permissionRequests, 1);
      expect(app.http.requestsTo(_devices), hasLength(1));

      // Nog een keer delen: niet nog eens vragen.
      await _tap(tester, _key('onboarding-invite-share'));
      expect(_key('push-prompt-sheet'), findsNothing);
      expect(app.share.shared, hasLength(2));
    });

    testWidgets('ook na kopiëren; "Niet nu" = op dit toestel nooit meer', (
      tester,
    ) async {
      final app = await _open(
        tester,
        checklist: _teamStep(),
        until: _key('onboarding-invite-active'),
      );

      await _tap(tester, _key('onboarding-invite-copy'));
      expect(_key('push-prompt-sheet'), findsOneWidget);

      await _tapInSheet(tester, 'push-prompt-later');

      expect(_key('push-prompt-sheet'), findsNothing);
      expect(app.push.permissionRequests, 0);
      expect(
        app.container
            .read(sharedPreferencesProvider)
            .getBool(PushPrompt.askedKey),
        isTrue,
      );
      expect(
        await app.container.read(pushPromptProvider).shouldOffer(),
        isFalse,
      );

      await _tap(tester, _key('onboarding-invite-share'));
      expect(_key('push-prompt-sheet'), findsNothing);
    });

    for (final (name, status) in [
      ('al toestemming', PushPermissionStatus.granted),
      ('al geweigerd', PushPermissionStatus.denied),
    ]) {
      testWidgets('$name: na het delen geen vraag', (tester) async {
        final app = await _open(
          tester,
          checklist: _teamStep(),
          push: FakePushMessaging(status: status),
          until: _key('onboarding-invite-active'),
        );

        await _tap(tester, _key('onboarding-invite-share'));

        expect(app.share.shared, hasLength(1));
        expect(_key('push-prompt-sheet'), findsNothing);
        expect(app.push.permissionRequests, 0);
      });
    }

    testWidgets('al eens gevraagd op dit toestel: geen vraag', (tester) async {
      final app = await _open(
        tester,
        checklist: _teamStep(),
        until: _key('onboarding-invite-active'),
      );
      await app.container
          .read(sharedPreferencesProvider)
          .setBool(PushPrompt.askedKey, true);

      await _tap(tester, _key('onboarding-invite-share'));

      expect(_key('push-prompt-sheet'), findsNothing);
      expect(app.push.permissionRequests, 0);
    });
  });

  group('stap 2: wedstrijden', () {
    testWidgets('Daan legt het uit; programma koppelen of laten invoeren', (
      tester,
    ) async {
      await _open(tester, checklist: _scheduleStep());

      final daan = tester.widget<DaanBubble>(_key('onboarding-summary'));
      expect(daan.text, startsWith('Nu de wedstrijden.'));
      final step = _key('onboarding-step-schedule');
      expect(
        find.descendant(of: step, matching: _key('onboarding-schedule-link')),
        findsOneWidget,
      );
      expect(find.text('Programma koppelen'), findsOneWidget);
      expect(
        find.descendant(
          of: step,
          matching: _key('onboarding-schedule-request'),
        ),
        findsOneWidget,
      );
      expect(find.text('Laat ons het invoeren'), findsOneWidget);
      expect(_key('onboarding-step-schedule-cta'), findsNothing);
    });

    testWidgets('"Programma koppelen" opent Wedstrijdprogramma', (
      tester,
    ) async {
      await _open(tester, checklist: _scheduleStep());

      await _tap(tester, _key('onboarding-schedule-link'));

      expect(_key('schedule-import-sheet'), findsOneWidget);
    });

    testWidgets('"Laat ons het invoeren": verzoek, melding, en de stap staat '
        'op aangevraagd', (tester) async {
      final app = await _open(
        tester,
        checklist: _scheduleStep(),
        setup: (http) =>
            http.on(_request, 201, ScheduleImportFixtures.requestResponse()),
      );
      app.http.on(
        _show,
        200,
        OnboardingFixtures.checklist(
          scheduleRequest: 'pending',
          withMatch: false,
        ),
      );

      await _tap(tester, _key('onboarding-schedule-request'));
      expect(find.text('Wij zetten het programma erin'), findsOneWidget);
      await _tap(tester, _key('schedule-confirm-back'));
      expect(app.http.requestsTo(_request), isEmpty);

      await _tap(tester, _key('onboarding-schedule-request'));
      await _tap(tester, _key('schedule-confirm-ok'));

      expect(app.http.requestsTo(_request), hasLength(1));
      expect(find.text(ScheduleImportFixtures.requestMessage), findsOneWidget);
      expect(
        find.text('Aangevraagd. Je krijgt bericht zodra het erin staat.'),
        findsOneWidget,
      );
      expect(_key('onboarding-schedule-request'), findsNothing);
      await _settleToast(tester);
    });

    testWidgets('laten invoeren mislukt: toast in gewone taal, knop blijft', (
      tester,
    ) async {
      final app = await _open(
        tester,
        checklist: _scheduleStep(),
        setup: (http) => http.on(_request, 409, const {
          'message': 'Je hebt het programma al aangevraagd.',
        }),
      );

      await _tap(tester, _key('onboarding-schedule-request'));
      await _tap(tester, _key('schedule-confirm-ok'));

      expect(app.http.requestsTo(_request), hasLength(1));
      expect(
        find.text('Je hebt het programma al aangevraagd.'),
        findsOneWidget,
      );
      expect(_key('onboarding-schedule-request'), findsOneWidget);
      await _settleToast(tester);
    });

    testWidgets('geen aanbod om in te voeren: alleen koppelen', (tester) async {
      await _open(tester, checklist: _scheduleStep(request: null));

      expect(_key('onboarding-schedule-link'), findsOneWidget);
      expect(_key('onboarding-schedule-request'), findsNothing);
    });
  });
}
