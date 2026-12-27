import 'dart:async';
import 'dart:convert';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/session/models/team_membership.dart';
import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/onboarding/application/screen_tips.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../fines/fines_fixtures.dart';
import '../lineup/lineup_fixtures.dart';
import '../player_management/pm_fixtures.dart';
import 'onboarding_fixtures.dart';

/// De eenmalige Daan-tip bij het eerste bezoek aan boetes en opstelling
/// (de uitleg uit de oude trainer-intro). Alleen voor een trainer die net
/// voor het eerst op "Aan de slag" landde.

/// Gebruiker 7 (die van `ApiFixtures.meResponse`), team Vogels 3.
String _pending(ScreenTip tip) => ScreenTipStore.pendingKey(tip, 7, 3);
String _seen(ScreenTip tip) => ScreenTipStore.seenKey(tip, 7, 3);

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

Map<String, dynamic> _demo(Map<String, dynamic> membership) => {
  ...membership,
  'team': {...(membership['team'] as Map<String, dynamic>), 'is_demo': true},
};

final Map<String, dynamic> _finesTrainer = ApiFixtures.membership(
  role: 'trainer',
  abilities: ['fines'],
  features: {'fines': true},
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Alles wat er in SharedPreferences staat (voor een herstart).
Map<String, Object> _saved(ProviderContainer container) {
  final prefs = container.read(sharedPreferencesProvider);
  return {for (final k in prefs.getKeys()) k: prefs.get(k)!};
}

void _expectSeen(ProviderContainer container, ScreenTip tip) {
  final prefs = container.read(sharedPreferencesProvider);
  expect(prefs.getBool(_seen(tip)), isTrue);
  expect(prefs.getBool(_pending(tip)), isNull);
}

/// Opent de Boetepot ingelogd als [membership]; met [pending] is de tip nog
/// niet gezien.
Future<ProviderContainer> _openFines(
  WidgetTester tester, {
  Map<String, dynamic>? membership,
  bool pending = true,
  Map<String, Object>? prefs,
}) async {
  final (container, _) = await pumpSignedIn(
    tester,
    teams: [membership ?? _finesTrainer],
    prefs: {if (pending) _pending(ScreenTip.fines): true, ...?prefs},
    setup: (http) =>
        http.on('GET /teams/3/fines', 200, FinesFixtures.overview()),
  );
  unawaited(container.read(routerProvider).push(AppRoutes.fines));
  await pumpUntilFound(tester, _key('fines-screen'));
  await tester.pumpAndSettle();
  return container;
}

/// Opent de opstelling van wedstrijd 412 (als [editor] mag je bewerken).
Future<ProviderContainer> _openLineup(
  WidgetTester tester, {
  bool editor = true,
  bool pending = true,
  bool demo = false,
  Map<String, Object>? prefs,
}) async {
  final membership = LineupFixtures.membership(editor: editor);
  final (container, _) = await pumpSignedIn(
    tester,
    teams: [if (demo) _demo(membership) else membership],
    prefs: {if (pending) _pending(ScreenTip.lineup): true, ...?prefs},
    setup: (http) => http.on(
      LineupFixtures.get,
      200,
      LineupFixtures.response(canEdit: editor),
    ),
  );
  unawaited(container.read(routerProvider).push('/events/412/lineup'));
  await pumpUntilFound(tester, _key('lineup-screen'));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  // Echte fonts voor de maattests; in een test zelf hangt het laden.
  setUpAll(_loadFonts);

  group('ScreenTipStore', () {
    Future<ScreenTipStore> store([
      Map<String, Object> values = const {},
    ]) async {
      SharedPreferences.setMockInitialValues(values);
      return ScreenTipStore(await SharedPreferences.getInstance());
    }

    TeamMembership member(Map<String, dynamic> json) =>
        TeamMembership.fromJson(json);

    test(
      'een nieuwe trainer krijgt beide tips; gezien blijft gezien',
      () async {
        final tips = await store({_seen(ScreenTip.lineup): true});
        final trainer = member(ApiFixtures.membership(role: 'trainer'));

        await tips.markNewTrainer(7, trainer);

        expect(tips.shouldShow(ScreenTip.fines, 7, trainer), isTrue);
        expect(tips.isPending(ScreenTip.lineup, 7, 3), isFalse);
        expect(tips.shouldShow(ScreenTip.lineup, 7, trainer), isFalse);

        await tips.markSeen(ScreenTip.fines, 7, 3);
        expect(tips.shouldShow(ScreenTip.fines, 7, trainer), isFalse);
        await tips.markNewTrainer(7, trainer);
        expect(tips.shouldShow(ScreenTip.fines, 7, trainer), isFalse);
      },
    );

    test('speler, toeschouwer en demo-team: geen tips', () async {
      final tips = await store();
      for (final json in [
        ApiFixtures.membership(),
        ApiFixtures.membership(role: 'spectator'),
        _demo(ApiFixtures.membership(role: 'trainer')),
      ]) {
        await tips.markNewTrainer(7, member(json));
      }
      for (final tip in ScreenTip.values) {
        expect(tips.isPending(tip, 7, 3), isFalse);
      }
    });

    test(
      'een demo-team toont hem nooit, ook niet als hij klaarstaat',
      () async {
        final tips = await store({_pending(ScreenTip.fines): true});
        final demo = member(_demo(ApiFixtures.membership(role: 'trainer')));
        expect(tips.shouldShow(ScreenTip.fines, 7, demo), isFalse);
      },
    );
  });

  group('landen op "Aan de slag"', () {
    Future<ProviderContainer> land(
      WidgetTester tester, {
      required bool landedBefore,
    }) async {
      final teams = [
        ApiFixtures.membership(role: 'trainer', onboardingOpen: true),
      ];
      final (container, _) = await pumpSignedIn(
        tester,
        teams: teams,
        introSeen: landedBefore,
        setup: (http) => http
          ..on(
            'GET /teams/3/onboarding',
            200,
            OnboardingFixtures.checklist(
              teamDone: false,
              scheduleDone: false,
              scheduleRequest: 'available',
              withMatch: false,
            ),
          )
          ..on('GET /teams/3/teamlink', 200, PmFixtures.teamLink()),
        waitFor: landedBefore ? null : _key('onboarding-screen'),
      );
      if (landedBefore) {
        container.read(routerProvider).go(AppRoutes.onboarding);
        await pumpUntilFound(tester, _key('onboarding-screen'));
      }
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('de eerste keer: de tips staan klaar', (tester) async {
      final container = await land(tester, landedBefore: false);
      final prefs = container.read(sharedPreferencesProvider);
      for (final tip in ScreenTip.values) {
        expect(prefs.getBool(_pending(tip)), isTrue, reason: tip.name);
      }
    });

    testWidgets('al eerder geland (of de oude intro gezien): geen tips', (
      tester,
    ) async {
      final container = await land(tester, landedBefore: true);
      final prefs = container.read(sharedPreferencesProvider);
      for (final tip in ScreenTip.values) {
        expect(prefs.getBool(_pending(tip)), isNull, reason: tip.name);
      }
    });
  });

  group('Boetepot', () {
    testWidgets('eerste bezoek: Daan bovenaan; "Begrepen" sluit hem, ook na '
        'een herstart', (tester) async {
      final container = await _openFines(tester);

      expect(_key('fines-tip'), findsOneWidget);
      expect(find.text('Wie heeft er nog een boete open?'), findsOneWidget);
      expect(find.textContaining('ik houd de boetepot'), findsOneWidget);
      // Bovenaan: boven de pot.
      expect(
        tester.getRect(_key('fines-tip')).bottom,
        lessThanOrEqualTo(tester.getRect(_key('fines-summary')).top),
      );

      await _tap(tester, _key('fines-tip-dismiss'));
      expect(_key('fines-tip'), findsNothing);
      _expectSeen(container, ScreenTip.fines);

      final prefs = _saved(container);
      await tester.pumpWidget(const SizedBox());
      await _openFines(tester, pending: false, prefs: prefs);
      expect(_key('fines-tip'), findsNothing);
    });

    testWidgets('een tik op Daan zelf sluit hem ook', (tester) async {
      final container = await _openFines(tester);

      await _tap(tester, _key('fines-tip-daan'));
      expect(_key('fines-tip'), findsNothing);
      _expectSeen(container, ScreenTip.fines);
    });

    testWidgets('bestaande gebruiker of speler (niet net geland): geen tip', (
      tester,
    ) async {
      await _openFines(tester, pending: false);
      expect(_key('fines-tip'), findsNothing);
      await tester.pumpWidget(const SizedBox());

      await _openFines(
        tester,
        membership: ApiFixtures.membership(features: {'fines': true}),
        pending: false,
      );
      expect(_key('fines-tip'), findsNothing);
    });

    testWidgets('demo-team: geen tip', (tester) async {
      await _openFines(tester, membership: _demo(_finesTrainer));
      expect(_key('fines-tip'), findsNothing);
    });
  });

  group('Opstelling', () {
    testWidgets('eerste bezoek: Daan boven het veld; "Begrepen" sluit hem, '
        'ook na een herstart', (tester) async {
      final container = await _openLineup(tester);

      expect(_key('lineup-tip'), findsOneWidget);
      expect(find.text('Hier zet je je opstelling neer.'), findsOneWidget);
      // Live is off for this team: no promise, but where to turn it on (B-077).
      expect(
        find.textContaining('Zet het aan bij Instellingen.'),
        findsOneWidget,
      );
      expect(
        tester.getRect(_key('lineup-tip')).bottom,
        lessThanOrEqualTo(tester.getRect(_key('lineup-field-sticker')).top),
      );

      await _tap(tester, _key('lineup-tip-dismiss'));
      expect(_key('lineup-tip'), findsNothing);
      _expectSeen(container, ScreenTip.lineup);

      final prefs = _saved(container);
      await tester.pumpWidget(const SizedBox());
      await _openLineup(tester, pending: false, prefs: prefs);
      expect(_key('lineup-tip'), findsNothing);
    });

    testWidgets('een tik op Daan zelf sluit hem ook', (tester) async {
      final container = await _openLineup(tester);

      await _tap(tester, _key('lineup-tip-daan'));
      expect(_key('lineup-tip'), findsNothing);
      _expectSeen(container, ScreenTip.lineup);
    });

    testWidgets('niet net geland, alleen kijken of demo: geen tip', (
      tester,
    ) async {
      for (final (editor, pending, demo) in [
        (true, false, false),
        (false, true, false),
        (true, true, true),
      ]) {
        await _openLineup(tester, editor: editor, pending: pending, demo: demo);
        expect(_key('lineup-field-sticker'), findsOneWidget);
        expect(
          _key('lineup-tip'),
          findsNothing,
          reason: 'editor $editor, pending $pending, demo $demo',
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('320 breed en 568 hoog op 3.12× (echte fonts): niets loopt '
        'over, de tip is weg te tikken', (tester) async {
      final container = await _openLineup(tester);
      tester.view
        ..physicalSize = const Size(320, 568) * 3
        ..devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 3.12;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await _tap(tester, _key('lineup-tip-dismiss'));
      _expectSeen(container, ScreenTip.lineup);
    });
  });

  group('de tip zelf', () {
    testWidgets('HIG: tikvlakken, labels en contrast', (tester) async {
      await _pumpTips(tester, onDismiss: () {});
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
        var dismissed = 0;
        await _pumpTips(tester, onDismiss: () => dismissed++);

        expect(tester.takeException(), isNull);
        for (final key in ['fines', 'lineup']) {
          final button = _key(key);
          expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
          await tester.ensureVisible(button);
          await tester.tap(button);
        }
        expect(dismissed, 2);
      });
    }
  });
}

/// Beide tips los onder elkaar, 18 opzij zoals boetes en opstelling.
Future<void> _pumpTips(
  WidgetTester tester, {
  required VoidCallback onDismiss,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light('#006837'),
      locale: const Locale('nl'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Builder(
        builder: (context) {
          final l10n = AppLocalizations.of(context);
          return Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(
                children: [
                  DaanTip(
                    title: l10n.finesTipTitle,
                    text: l10n.finesTipBody,
                    dismissLabel: l10n.screenTipDismiss,
                    onDismiss: onDismiss,
                    dismissKey: const ValueKey('fines'),
                  ),
                  DaanTip(
                    title: l10n.lineupTipTitle,
                    text: l10n.lineupTipBody,
                    dismissLabel: l10n.screenTipDismiss,
                    onDismiss: onDismiss,
                    dismissKey: const ValueKey('lineup'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
}
