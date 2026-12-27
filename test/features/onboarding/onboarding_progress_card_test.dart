import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/features/onboarding/application/onboarding_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'onboarding_fixtures.dart';

const _show = 'GET /teams/3/onboarding';
const _complete = 'POST /teams/3/onboarding/complete';

Finder _key(String key) => find.byKey(ValueKey(key));

Map<String, dynamic> _membership({
  String role = 'trainer',
  bool open = true,
  bool demo = false,
}) {
  final membership = ApiFixtures.membership(role: role, onboardingOpen: open);
  if (demo) {
    membership['team'] = {
      ...(membership['team'] as Map<String, dynamic>),
      'is_demo': true,
    };
  }
  return membership;
}

/// Start ingelogd op de agenda (intro al gezien) met [checklist] als
/// antwoord op de onboarding-call.
Future<(ProviderContainer, FakeHttpAdapter)> _start(
  WidgetTester tester, {
  Map<String, dynamic>? membership,
  Map<String, dynamic>? checklist,
  int status = 200,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [membership ?? _membership()],
    setup: (http) =>
        http.on(_show, status, checklist ?? OnboardingFixtures.checklist()),
  );
  await tester.pumpAndSettle();
  return (container, backend.http);
}

String _location(ProviderContainer container) =>
    container.read(routerProvider).state.uri.path;

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(_key(key)).data!;

void main() {
  group('trainer met open onboarding', () {
    testWidgets('kaart bovenaan met "Nog 3 stappen" en team uitnodigen', (
      tester,
    ) async {
      final (container, http) = await _start(
        tester,
        checklist: OnboardingFixtures.checklist(
          teamDone: false,
          scheduleDone: false,
        ),
      );

      expect(_location(container), AppRoutes.agenda);
      expect(_key('onboarding-progress-card'), findsOneWidget);
      expect(_text(tester, 'onboarding-progress-title'), 'Nog 3 stappen');
      expect(
        _text(tester, 'onboarding-progress-next'),
        'Volgende: nodig je team uit via de teamlink',
      );
      // Bovenaan: boven de tabpills van de agenda.
      expect(
        tester.getTopLeft(_key('onboarding-progress-card')).dy,
        lessThan(tester.getTopLeft(_key('agenda-tabs')).dy),
      );
      expect(http.requestsTo(_show), hasLength(1));
      // The label sits on the button itself, not on a node beside it.
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    });

    testWidgets('volgende actie volgt de checklist: programma laten invoeren', (
      tester,
    ) async {
      await _start(
        tester,
        checklist: OnboardingFixtures.checklist(
          scheduleDone: false,
          scheduleRequest: 'available',
        ),
      );

      expect(_text(tester, 'onboarding-progress-title'), 'Nog 2 stappen');
      expect(
        _text(tester, 'onboarding-progress-next'),
        'Volgende: laat ons het programma invoeren',
      );
    });

    testWidgets('alleen de opkomst nog: "Nog 1 stap"', (tester) async {
      await _start(tester, checklist: OnboardingFixtures.checklist());

      expect(_text(tester, 'onboarding-progress-title'), 'Nog 1 stap');
      expect(
        _text(tester, 'onboarding-progress-next'),
        'Volgende: kijk wie er komen bij de eerste wedstrijd',
      );
    });

    testWidgets('tik op de kaart opent "Aan de slag"', (tester) async {
      final (container, _) = await _start(tester);

      await tester.tap(_key('onboarding-progress-title'));
      await pumpUntilFound(tester, _key('onboarding-screen'));
      await tester.pumpAndSettle();

      expect(_location(container), AppRoutes.onboarding);
      expect(_key('onboarding-steps'), findsOneWidget);
    });

    testWidgets('the cross asks first, then the steps are gone (B-014)', (
      tester,
    ) async {
      final (container, http) = await _start(tester);
      final handle = tester.ensureSemantics();
      expect(
        find.semantics.byPredicate((n) => n.tooltip == 'Stappen weghalen'),
        findsOne,
      );
      expect(find.semantics.byLabel(RegExp('^Nog 1 stap. Volgende')), findsOne);
      handle.dispose();
      http.on(_complete, 200, OnboardingFixtures.completed());
      // Na afronden meldt `/me` de onboarding niet meer open.
      http.on(
        'GET /me',
        200,
        ApiFixtures.meResponse(teams: [_membership(open: false)]),
      );

      // "Annuleren" changes nothing.
      await tester.tap(_key('onboarding-progress-dismiss'));
      await tester.pumpAndSettle();
      expect(_location(container), AppRoutes.agenda);
      expect(find.textContaining('De teamlink vind je'), findsOneWidget);
      await tester.tap(_key('onboarding-dismiss-cancel'));
      await tester.pumpAndSettle();
      expect(http.requestsTo(_complete), isEmpty);
      expect(_key('onboarding-progress-card'), findsOneWidget);

      await tester.tap(_key('onboarding-progress-dismiss'));
      await tester.pumpAndSettle();
      await tester.tap(_key('onboarding-dismiss-confirm'));
      await tester.pumpAndSettle();

      expect(http.requestsTo(_complete), hasLength(1));
      expect(_location(container), AppRoutes.agenda);
      expect(_key('onboarding-progress-card'), findsNothing);
    });

    testWidgets('clearing the steps fails: a message, and the card stays', (
      tester,
    ) async {
      final (_, http) = await _start(tester);
      http.on(_complete, 500, const {});

      await tester.tap(_key('onboarding-progress-dismiss'));
      await tester.pumpAndSettle();
      await tester.tap(_key('onboarding-dismiss-confirm'));
      await tester.pumpAndSettle();

      expect(find.text('Weghalen mislukt'), findsOneWidget);
      expect(_key('onboarding-progress-card'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    testWidgets('link shared: the card names what is next, not sharing again', (
      tester,
    ) async {
      final (container, http) = await _start(
        tester,
        checklist: OnboardingFixtures.checklist(
          teamDone: false,
          scheduleDone: false,
        ),
      );
      await container.read(teamLinkSharedProvider(3).notifier).set(true);
      await tester.pumpAndSettle();
      expect(
        _text(tester, 'onboarding-progress-next'),
        'Volgende: zet de wedstrijden in de agenda',
      );

      http.on(_show, 200, OnboardingFixtures.checklist(teamDone: false));
      unawaited(
        container.read(onboardingControllerProvider(3).notifier).refresh(),
      );
      await tester.pumpAndSettle();
      expect(
        _text(tester, 'onboarding-progress-next'),
        'Link gedeeld. Nu wachten op je spelers.',
      );
    });

    testWidgets('alle stappen gedaan: geen kaart', (tester) async {
      await _start(
        tester,
        checklist: OnboardingFixtures.checklist(attendanceDone: true),
      );

      expect(_key('agenda-tabs'), findsOneWidget);
      expect(_key('onboarding-progress-card'), findsNothing);
    });

    testWidgets('verversen werkt de kaart bij', (tester) async {
      final (container, http) = await _start(
        tester,
        checklist: OnboardingFixtures.checklist(teamDone: false),
      );
      expect(_text(tester, 'onboarding-progress-title'), 'Nog 2 stappen');

      http.on(_show, 200, OnboardingFixtures.checklist());
      unawaited(
        container.read(onboardingControllerProvider(3).notifier).refresh(),
      );
      await pumpUntilFound(tester, find.text('Nog 1 stap'));
      await tester.pumpAndSettle();

      expect(_text(tester, 'onboarding-progress-title'), 'Nog 1 stap');
    });

    testWidgets('laadfout: geen kaart, de agenda staat gewoon', (tester) async {
      await _start(tester, status: 500, checklist: const {'message': 'Oeps'});

      expect(_key('agenda-tabs'), findsOneWidget);
      expect(_key('agenda-error'), findsNothing);
      expect(_key('onboarding-progress-card'), findsNothing);
    });
  });

  group('geen kaart', () {
    testWidgets('speler (ook met open onboarding)', (tester) async {
      final (_, http) = await _start(
        tester,
        membership: _membership(role: 'player'),
      );

      expect(_key('agenda-tabs'), findsOneWidget);
      expect(_key('onboarding-progress-card'), findsNothing);
      expect(http.requestsTo(_show), isEmpty);
    });

    testWidgets('demo-team', (tester) async {
      final (_, http) = await _start(
        tester,
        membership: _membership(demo: true),
      );

      expect(_key('agenda-tabs'), findsOneWidget);
      expect(_key('onboarding-progress-card'), findsNothing);
      expect(http.requestsTo(_show), isEmpty);
    });

    testWidgets('onboarding niet open', (tester) async {
      final (_, http) = await _start(
        tester,
        membership: _membership(open: false),
      );

      expect(_key('agenda-tabs'), findsOneWidget);
      expect(_key('onboarding-progress-card'), findsNothing);
      expect(http.requestsTo(_show), isEmpty);
    });
  });
}
