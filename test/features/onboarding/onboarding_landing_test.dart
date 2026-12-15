import 'dart:async';

import 'package:assistje/core/deep_links/deep_link_handler.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/features/onboarding/application/onboarding_landing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../player_management/pm_fixtures.dart';
import 'onboarding_fixtures.dart';

/// Een nieuwe trainer landt na het inloggen één keer op "Aan de slag"; de
/// oude intro-carrousel (`/welkom`) bestaat niet meer en stuurt door.

final _landedKey = OnboardingLandingStore.key(7, 3);

class _FakeLinks implements DeepLinkSource {
  _FakeLinks(this.controller);

  final StreamController<Uri> controller;

  @override
  Stream<Uri> get links => controller.stream;
}

Map<String, dynamic> _trainer({bool demo = false, bool open = true}) {
  final membership = ApiFixtures.membership(
    role: 'trainer',
    onboardingOpen: open,
  );
  if (demo) {
    membership['team'] = {
      ...(membership['team'] as Map<String, dynamic>),
      'is_demo': true,
    };
  }
  return membership;
}

Finder _key(String key) => find.byKey(ValueKey(key));

/// Een nieuwe checklist: nog niets gedaan.
Map<String, dynamic> _fresh() => OnboardingFixtures.checklist(
  teamDone: false,
  scheduleDone: false,
  scheduleRequest: 'available',
  withMatch: false,
);

/// Start ingelogd zonder dat "Aan de slag" al eens geopend is.
Future<(ProviderContainer, FakeHttpAdapter)> _start(
  WidgetTester tester, {
  Map<String, dynamic>? membership,
  List<Map<String, dynamic>>? teams,
  Map<String, Object>? prefs,
  StreamController<Uri>? links,
  void Function(FakeHttpAdapter http)? setup,
  Finder? until,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: teams ?? [membership ?? _trainer()],
    introSeen: false,
    prefs: prefs,
    overrides: [
      if (links != null)
        deepLinkSourceProvider.overrideWithValue(_FakeLinks(links)),
    ],
    setup: (http) {
      http
        ..on('GET /teams/3/onboarding', 200, _fresh())
        ..on('GET /teams/3/teamlink', 200, PmFixtures.teamLink());
      setup?.call(http);
    },
    waitFor: until ?? _key('onboarding-screen'),
  );
  await tester.pumpAndSettle();
  return (container, backend.http);
}

String _location(ProviderContainer container) =>
    container.read(routerProvider).state.uri.path;

void main() {
  group('landen na het inloggen', () {
    testWidgets('nieuwe trainer: meteen "Aan de slag", geen carrousel', (
      tester,
    ) async {
      final (container, _) = await _start(tester);

      expect(_location(container), AppRoutes.onboarding);
      expect(_key('intro-screen'), findsNothing);
      expect(_key('onboarding-step-team'), findsOneWidget);
      // Daan zegt wat nu de bedoeling is.
      expect(find.textContaining('Hoi, ik ben Daan.'), findsOneWidget);
      expect(
        container.read(onboardingLandingStoreProvider).isLanded(7, 3),
        isTrue,
      );
    });

    testWidgets('daarna (ook na een herstart) gewoon de agenda; de '
        'checklist blijft open', (tester) async {
      final (container, http) = await _start(tester);

      container.read(routerProvider).go(AppRoutes.home);
      await tester.pumpAndSettle();
      expect(_location(container), AppRoutes.agenda);
      expect(http.requestsTo('POST /teams/3/onboarding/complete'), isEmpty);

      final saved = container.read(sharedPreferencesProvider);
      expect(saved.getBool(_landedKey), isTrue);
      final prefs = {for (final k in saved.getKeys()) k: saved.get(k)!};
      await tester.pumpWidget(const SizedBox());
      final (restarted, _) = await _start(
        tester,
        prefs: prefs,
        until: find.byKey(const Key('glass-tab-bar')),
      );
      expect(_location(restarted), AppRoutes.agenda);
    });

    testWidgets('al eerder geland (of de oude intro gezien): de agenda', (
      tester,
    ) async {
      final (container, _) = await _start(
        tester,
        prefs: {_landedKey: true},
        until: find.byKey(const Key('glass-tab-bar')),
      );
      expect(_location(container), AppRoutes.agenda);
    });

    testWidgets('demo-team: de agenda', (tester) async {
      final (container, _) = await _start(
        tester,
        membership: _trainer(demo: true),
        until: find.byKey(const Key('glass-tab-bar')),
      );
      expect(_location(container), AppRoutes.agenda);
    });

    testWidgets('onboarding al klaar: de agenda', (tester) async {
      final (container, _) = await _start(
        tester,
        membership: _trainer(open: false),
        until: find.byKey(const Key('glass-tab-bar')),
      );
      expect(_location(container), AppRoutes.agenda);
    });

    testWidgets('speler van een nieuw team: de agenda', (tester) async {
      final (container, _) = await _start(
        tester,
        membership: ApiFixtures.membership(onboardingOpen: true),
        until: find.byKey(const Key('glass-tab-bar')),
      );
      expect(_location(container), AppRoutes.agenda);
    });

    testWidgets('per team: wisselen naar een ander nieuw team landt daar', (
      tester,
    ) async {
      final zwaluwen = ApiFixtures.zwaluwenMembership();
      final (container, http) = await _start(
        tester,
        teams: [_trainer(), zwaluwen],
        prefs: {_landedKey: true},
        setup: (http) => http
          ..on('GET /teams/9/onboarding', 200, _fresh())
          ..on('GET /teams/9/teamlink', 200, PmFixtures.teamLink()),
        until: find.byKey(const Key('glass-tab-bar')),
      );
      expect(_location(container), AppRoutes.agenda);
      expect(zwaluwen['role'], 'trainer');
      expect(zwaluwen['onboarding_open'], isTrue);

      await container.read(currentTeamIdProvider.notifier).select(9);
      container.read(routerProvider).go(AppRoutes.home);
      await pumpUntilFound(tester, _key('onboarding-screen'));

      expect(_location(container), AppRoutes.onboarding);
      expect(http.requestsTo('GET /teams/9/onboarding'), isNotEmpty);
    });
  });

  group('/welkom bestaat niet meer', () {
    testWidgets('de oude route stuurt door naar "Aan de slag"', (tester) async {
      final (container, _) = await _start(
        tester,
        prefs: {_landedKey: true},
        until: find.byKey(const Key('glass-tab-bar')),
      );

      container.read(routerProvider).go(AppRoutes.intro);
      await pumpUntilFound(tester, _key('onboarding-screen'));

      expect(_location(container), AppRoutes.onboarding);
      expect(_key('intro-screen'), findsNothing);
      expect(_key('intro-pages'), findsNothing);
    });

    testWidgets('als link (push, mail) ook', (tester) async {
      final links = StreamController<Uri>.broadcast();
      addTearDown(links.close);
      final (container, _) = await _start(
        tester,
        prefs: {_landedKey: true},
        links: links,
        until: find.byKey(const Key('glass-tab-bar')),
      );

      links.add(Uri.parse('https://vogels-3.assistje.nl/welkom'));
      await pumpUntilFound(tester, _key('onboarding-screen'));

      expect(_location(container), AppRoutes.onboarding);
    });

    testWidgets('wie er niet mag komen (speler, demo) staat op de agenda, '
        'nooit op een foutscherm', (tester) async {
      for (final membership in [
        ApiFixtures.membership(),
        _trainer(demo: true),
      ]) {
        final (container, _) = await _start(
          tester,
          membership: membership,
          until: find.byKey(const Key('glass-tab-bar')),
        );
        container.read(routerProvider).go(AppRoutes.intro);
        await tester.pumpAndSettle();
        expect(_location(container), AppRoutes.agenda);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}
