import 'dart:async';
import 'dart:convert';

import 'package:assistje/app.dart';
import 'package:assistje/core/api/api_client.dart';
import 'package:assistje/core/deep_links/deep_link_handler.dart';
import 'package:assistje/core/push/device_repository.dart';
import 'package:assistje/core/push/local_notifier.dart';
import 'package:assistje/core/push/push_messaging.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/features/agenda/application/rsvp_tip.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_b4.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_rsvp_tip.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../profile/profile_fixtures.dart';

/// De eenmalige Daan-tip in de agenda (vervangt de speler-intro): bij de
/// eerste activiteit waarop een nieuwe speler nog niet reageerde.

/// Gebruiker 7 (die van `ApiFixtures.meResponse`), team Vogels 3.
final _pendingKey = RsvpTipStore.pendingKey(7, 3);
final _seenKey = RsvpTipStore.seenKey(7, 3);

const _devices = 'POST /devices';
final _confirmShow = 'GET ${JoinFixtures.confirmPath}';
final _confirm = 'POST ${JoinFixtures.confirmPath}';
final _invite = 'GET ${JoinFixtures.invitePath}';
final _accept = 'POST ${JoinFixtures.invitePath}/accept';

Finder _key(String key) => find.byKey(ValueKey(key));

/// De echte fonts (Figtree, Archivo), zodat de maten kloppen met het bord.
Future<void> _loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

final _tip = _key('agenda-rsvp-tip');

class _FakeLinks implements DeepLinkSource {
  _FakeLinks(this.controller);

  final StreamController<Uri> controller;

  @override
  Stream<Uri> get links => controller.stream;
}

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

/// Twee wedstrijden: 412 en 413 (een week later), allebei nog open.
Map<String, dynamic> _agenda({String? firstStatus = 'pending'}) =>
    ApiFixtures.agendaResponse(
      upcoming: [
        ApiFixtures.agendaEvent(myStatus: firstStatus),
        ApiFixtures.agendaEvent(
          id: 413,
          title: 'Vogels 3 - Zwaluwen 1',
          startsAt: '2099-10-18T14:30:00+02:00',
        ),
      ],
    );

/// Ingelogd als speler van Vogels 3 (of [membership]); met [pending] werd
/// hij net lid, dus de tip moet nog.
Future<(ProviderContainer, FakeHttpAdapter)> _start(
  WidgetTester tester, {
  Map<String, dynamic>? membership,
  bool pending = true,
  Map<String, Object>? prefs,
  Map<String, dynamic>? agenda,
  FakePushMessaging? push,
  StreamController<Uri>? links,
  bool withoutNumber = false,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [membership ?? ApiFixtures.vogelsMembership()],
    agenda: agenda ?? _agenda(),
    prefs: {if (pending) _pendingKey: true, ...?prefs},
    overrides: [
      ..._pushOverrides(push ?? FakePushMessaging()),
      if (links != null)
        deepLinkSourceProvider.overrideWithValue(_FakeLinks(links)),
    ],
    setup: (http) {
      _devicesRoute(http);
      if (withoutNumber) {
        http.on(
          'GET /teams/3/profile',
          200,
          ProfileFixtures.profile(
            player: ProfileFixtures.player()..['shirt_number'] = null,
          ),
        );
      }
      for (final id in [412, 413]) {
        http.on(
          'PATCH /teams/3/events/$id/attendance',
          200,
          ApiFixtures.attendanceResponse(status: 'present', reason: null),
        );
      }
    },
  );
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Finder _row(int eventId) =>
    find.byWidgetPredicate((w) => w is B4EventRow && w.event.id == eventId);

/// Staat de tip direct boven de rij van [eventId]?
void _expectTipAbove(WidgetTester tester, int eventId) {
  expect(_tip, findsOneWidget);
  final tip = tester.getRect(_tip);
  final row = tester.getRect(_row(eventId));
  expect(tip.bottom, lessThanOrEqualTo(row.top));
  expect(row.top - tip.bottom, lessThan(24));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _rsvp(WidgetTester tester, int eventId) async {
  final dot = find.descendant(
    of: _row(eventId),
    matching: _key('b4-rsvp-present'),
  );
  await tester.ensureVisible(dot);
  await tester.pumpAndSettle();
  await tester.tap(dot);
  await tester.pumpAndSettle();
  // Daan zegt kort iets over de aanmelding; wegtikken.
  final note = find.byKey(const Key('presenter-note'));
  if (note.evaluate().isNotEmpty) {
    await tester.tap(note);
    await tester.pumpAndSettle();
  }
}

String _location(ProviderContainer container) =>
    container.read(routerProvider).state.uri.path;

/// Gezien opgeslagen, "moet nog" weg.
void _expectSeen(ProviderContainer container) {
  final prefs = container.read(sharedPreferencesProvider);
  expect(prefs.getBool(_seenKey), isTrue);
  expect(prefs.getBool(_pendingKey), isNull);
}

/// Herstart: een verse, ingelogde app met wat er in SharedPreferences
/// staat. Geen tip meer.
Future<void> _expectNoTipAfterRestart(
  WidgetTester tester,
  ProviderContainer container,
) async {
  final saved = container.read(sharedPreferencesProvider);
  final prefs = {for (final k in saved.getKeys()) k: saved.get(k)!};
  await tester.pumpWidget(const SizedBox());
  await _start(tester, pending: false, prefs: prefs);
  expect(_row(412), findsOneWidget);
  expect(_tip, findsNothing);
}

void main() {
  // Echte fonts voor de maattests; in een test zelf hangt het laden.
  setUpAll(_loadFonts);

  group('Daan-tip in de agenda', () {
    testWidgets('eerst de tip, het rugnummer pas bij een volgend bezoek', (
      tester,
    ) async {
      final card = _key('shirt-ask-card');
      await _start(tester, withoutNumber: true);
      _expectTipAbove(tester, 412);
      expect(card, findsNothing);
      await _tap(tester, _key('agenda-rsvp-tip-dismiss'));
      expect(card, findsNothing);
      await tester.pumpWidget(const SizedBox());

      final (_, http) = await _start(
        tester,
        withoutNumber: true,
        pending: false,
      );
      expect(card, findsOneWidget);
      // Together with the agenda, so the list does not jump down later.
      final paths = [for (final r in http.requests) r.path];
      expect(
        paths.indexWhere((p) => p.endsWith('/teams/3/profile')),
        lessThanOrEqualTo(paths.indexWhere((p) => p.endsWith('/agenda')) + 1),
      );
    });

    testWidgets('tijdens het opslaan van je reactie springt de tip niet naar '
        'de volgende activiteit', (tester) async {
      final (_, http) = await _start(tester);
      http.delay = const Duration(seconds: 1);
      _expectTipAbove(tester, 412);
      final dot = find.descendant(
        of: _row(412),
        matching: _key('b4-rsvp-present'),
      );
      await tester.ensureVisible(dot);
      await tester.pumpAndSettle();
      await tester.tap(dot);
      await tester.pump(const Duration(milliseconds: 500));
      expect(_tip, findsNothing);
      await tester.pumpAndSettle();
      expect(_tip, findsNothing);
      await tester.pump(const Duration(seconds: 10)); // the presenter note
    });

    testWidgets('nieuwe speler: Daan legt het uit bij de eerste wedstrijd '
        'zonder reactie; "Begrepen" sluit hem, ook na een herstart', (
      tester,
    ) async {
      final (container, _) = await _start(tester);

      _expectTipAbove(tester, 412);
      expect(find.text('Welkom bij Vogels 3!'), findsOneWidget);
      expect(find.textContaining('Tik op het vinkje.'), findsOneWidget);
      // For a screen reader the tip is not part of the card underneath.
      final read = find.semantics.byLabel(RegExp('Welkom bij Vogels 3!'));
      expect(read, findsOne);
      expect(
        read.evaluate().single.getSemanticsData().flagsCollection.isButton,
        isFalse,
      );

      await _tap(tester, _key('agenda-rsvp-tip-dismiss'));
      expect(_tip, findsNothing);
      _expectSeen(container);

      await _expectNoTipAfterRestart(tester, container);
    });

    testWidgets('een tik op Daan zelf sluit hem ook', (tester) async {
      final (container, _) = await _start(tester);

      await _tap(tester, _key('agenda-rsvp-tip-daan'));
      expect(_tip, findsNothing);
      _expectSeen(container);
    });

    testWidgets('al gereageerd op de eerste: de tip staat bij de volgende', (
      tester,
    ) async {
      await _start(tester, agenda: _agenda(firstStatus: 'present'));

      _expectTipAbove(tester, 413);
    });

    testWidgets('na de eerste aanmelding weg (niet naar de volgende), en '
        'Daan vraagt om meldingen als dat nog kan', (tester) async {
      final push = FakePushMessaging(status: PushPermissionStatus.undecided);
      final (container, _) = await _start(tester, push: push);
      _expectTipAbove(tester, 412);

      await _rsvp(tester, 412);

      expect(_tip, findsNothing);
      _expectSeen(container);
      expect(_key('push-prompt-sheet'), findsOneWidget);
      await _tap(tester, _key('push-prompt-later'));
      expect(_tip, findsNothing);

      await _expectNoTipAfterRestart(tester, container);
    });

    testWidgets('meldingen al besloten: na de aanmelding geen vraag', (
      tester,
    ) async {
      final (container, _) = await _start(tester);

      await _rsvp(tester, 412);

      expect(_tip, findsNothing);
      _expectSeen(container);
      expect(_key('push-prompt-sheet'), findsNothing);
    });

    testWidgets('bestaande speler (gewone login): geen tip', (tester) async {
      await _start(tester, pending: false);

      expect(_row(412), findsOneWidget);
      expect(_tip, findsNothing);
    });

    testWidgets('trainer, toeschouwer en demo: geen tip', (tester) async {
      for (final membership in [
        ApiFixtures.membership(role: 'trainer'),
        ApiFixtures.membership(role: 'spectator'),
        {
          ...ApiFixtures.membership(),
          'team': {
            ...(ApiFixtures.membership()['team'] as Map<String, dynamic>),
            'is_demo': true,
          },
        },
      ]) {
        await _start(tester, membership: membership);
        expect(_row(412), findsOneWidget);
        expect(_tip, findsNothing, reason: '${membership['role']}');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('niets om op te reageren: geen tip, hij wacht', (tester) async {
      final (container, _) = await _start(
        tester,
        agenda: ApiFixtures.agendaResponse(
          upcoming: [
            ApiFixtures.agendaEvent(cancelledAt: '2099-10-01T10:00:00+02:00'),
            ApiFixtures.agendaEvent(id: 413, canRsvp: false),
          ],
        ),
      );

      expect(_tip, findsNothing);
      final prefs = container.read(sharedPreferencesProvider);
      expect(prefs.getBool(_pendingKey), isTrue);
    });

    testWidgets('HIG: tikvlakken, labels en contrast', (tester) async {
      await _start(tester);
      final handle = tester.ensureSemantics();
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    }, tags: 'a11y');

    for (final (width, scale) in [
      (320.0, 3.12),
      (440.0, 3.12),
      (320.0, 1.0),
      (440.0, 1.0),
    ]) {
      testWidgets('${width.toInt()} breed op $scale× (echte fonts): niets '
          'loopt over', (tester) async {
        tester.view
          ..physicalSize = Size(width, 900) * 3
          ..devicePixelRatio = 3;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(() {
          tester.view.reset();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });
        var dismissed = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light('#006837'),
            locale: const Locale('nl'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(
              body: SingleChildScrollView(
                // 18 opzij, zoals de agenda.
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: AgendaRsvpTip(
                  teamName: 'Valleivogels 3',
                  onDismiss: () => dismissed = true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final button = _key('agenda-rsvp-tip-dismiss');
        expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
        await tester.ensureVisible(button);
        await tester.tap(button);
        expect(dismissed, isTrue);
      });
    }
  });

  group('na het meedoen', () {
    /// Start uitgelogd met alleen Vogels 3 en opent [location].
    Future<ProviderContainer> open(
      WidgetTester tester,
      String location, {
      required Finder until,
      required void Function(FakeHttpAdapter http) setup,
    }) async {
      tester.view
        ..physicalSize = const Size(1800, 4200)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final members = [ApiFixtures.vogelsMembership()];
      final backend = TestBackend(prefs: {'current_team_id': 3});
      await backend.init();
      backend.http
        ..on('GET /me', 200, ApiFixtures.meResponse(teams: members))
        ..on('GET /teams/3/agenda', 200, _agenda());
      _devicesRoute(backend.http);
      setup(backend.http);
      final container = ProviderContainer(
        overrides: [
          ...backend.overrides,
          ..._pushOverrides(FakePushMessaging()),
        ],
        retry: (_, _) => null,
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const AssistjeApp(),
        ),
      );
      await pumpUntilFound(tester, find.byKey(const Key('login-email')));
      container.read(routerProvider).go(location);
      await pumpUntilFound(tester, until);
      return container;
    }

    testWidgets('uitnodiging: meteen de agenda, met de tip', (tester) async {
      final container = await open(
        tester,
        AppRoutes.inviteLink(JoinFixtures.invite),
        until: _key('invite-accept'),
        setup: (http) => http
          ..on(_invite, 200, JoinFixtures.inviteInfo())
          ..on(_accept, 200, JoinFixtures.tokenResponse(token: '43|inv')),
      );

      await _tap(tester, _key('invite-accept'));
      await pumpUntilFound(tester, _tip);
      await tester.pumpAndSettle();

      expect(_location(container), AppRoutes.agenda);
      expect(_key('player-intro-screen'), findsNothing);
      _expectTipAbove(tester, 412);
    });

    testWidgets('bevestiglink uit de mail: ook de tip', (tester) async {
      final container = await open(
        tester,
        AppRoutes.joinConfirmLink(
          JoinFixtures.token,
          JoinFixtures.login,
          query: {'role': 'player', 'player': '12'},
        ),
        until: _key('join-confirm-submit'),
        setup: (http) => http
          ..on(_confirmShow, 200, JoinFixtures.confirmation())
          ..on(_confirm, 200, JoinFixtures.tokenResponse(token: '42|conf')),
      );

      await _tap(tester, _key('join-confirm-submit'));
      await pumpUntilFound(tester, _tip);

      expect(_location(container), AppRoutes.agenda);
    });
  });

  group('/welkom-speler bestaat niet meer', () {
    testWidgets('de oude route komt op de agenda uit', (tester) async {
      final (container, _) = await _start(tester, pending: false);

      container.read(routerProvider).go(AppRoutes.playerIntro);
      await tester.pumpAndSettle();

      expect(_location(container), AppRoutes.agenda);
      expect(find.byKey(const Key('glass-tab-bar')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('als link (push, mail) ook, ook voor een trainer', (
      tester,
    ) async {
      for (final membership in [
        ApiFixtures.vogelsMembership(),
        ApiFixtures.membership(role: 'trainer'),
      ]) {
        final links = StreamController<Uri>.broadcast();
        addTearDown(links.close);
        final (container, _) = await _start(
          tester,
          membership: membership,
          pending: false,
          links: links,
        );
        container.read(routerProvider).go(AppRoutes.profile);
        await tester.pumpAndSettle();

        links.add(Uri.parse('https://vogels-3.assistje.nl/welkom-speler'));
        await tester.pumpAndSettle();

        expect(_location(container), AppRoutes.agenda);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}
