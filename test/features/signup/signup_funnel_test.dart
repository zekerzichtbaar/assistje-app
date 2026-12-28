import 'package:assistje/app.dart';
import 'package:assistje/core/attribution/install_referrer.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/test_app.dart';
import 'signup_fixtures.dart';

const _steps = 'POST /flow-steps';

/// Uitgelogd, meteen naar [location]; [setup] zet de nep-API klaar.
Future<FakeHttpAdapter> _open(
  WidgetTester tester,
  String location, {
  required Finder until,
  required void Function(FakeHttpAdapter http) setup,
  List<Override> overrides = const [],
}) async {
  tester.view
    ..physicalSize = const Size(1800, 4200)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final backend = TestBackend();
  await backend.init();
  backend.http.on('GET /me', 200, ApiFixtures.meResponse());
  setup(backend.http);
  final container = ProviderContainer(
    overrides: [...backend.overrides, ...overrides],
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  await pumpUntilFound(tester, find.byKey(const Key('login-email')));
  container.read(routerProvider).go(location);
  await pumpUntilFound(tester, until);
  return backend.http;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, Key key, String text) async {
  await tester.enterText(find.byKey(key), text);
  await tester.pump();
}

List<Map<String, dynamic>> _reported(FakeHttpAdapter http) => [
  for (final request in http.requestsTo(_steps))
    request.body! as Map<String, dynamic>,
];

class _Referrer implements InstallReferrerSource {
  const _Referrer(this.raw);

  final String raw;

  @override
  Future<String?> read() async => raw;
}

void main() {
  testWidgets('aanmelden meldt elke stap één keer, en een kapotte telling '
      'houdt de aanmelding niet op', (tester) async {
    final http = await _open(
      tester,
      AppRoutes.signup,
      until: find.text('Voor welk team ben jij trainer?'),
      setup: (http) => http
        ..on('GET /signup', 200, SignupFixtures.options())
        ..on('GET /signup/clubs', 200, SignupFixtures.clubs())
        ..on('GET /signup/existing', 200, SignupFixtures.existing(found: false))
        ..on('POST /signup', 202, SignupFixtures.sent())
        // De telling faalt steeds: niemand merkt het.
        ..on(_steps, 500, {'message': 'Server Error'}),
    );
    expect([for (final b in _reported(http)) b['step']], ['visit']);

    await _tap(tester, find.byKey(const ValueKey('signup-sport-football')));
    // Nog een keer tikken telt niet nog een keer.
    await _tap(tester, find.byKey(const ValueKey('signup-sport-football')));
    await _type(tester, const Key('signup-club-search'), 'vogel');
    await tester.pump(const Duration(milliseconds: 300));
    await pumpUntilFound(tester, find.byKey(const ValueKey('signup-club-412')));
    await _tap(tester, find.byKey(const ValueKey('signup-club-412')));
    await _type(tester, const Key('signup-designation'), '3');
    await _tap(tester, find.byKey(const Key('signup-next')));

    await _type(tester, const Key('signup-name'), 'Sanne de Vries');
    await _type(tester, const Key('signup-email'), 'sanne@example.com');
    await _tap(tester, find.byKey(const Key('signup-consent')));
    await _tap(tester, find.byKey(const Key('signup-terms')));
    await _tap(tester, find.byKey(const Key('signup-next')));

    // Terug en weer verder: "team" en "jij" tellen niet opnieuw.
    await _tap(tester, find.byKey(const Key('signup-back')));
    await _tap(tester, find.byKey(const Key('signup-next')));

    await _tap(tester, find.byKey(const ValueKey('signup-day-2')));
    await _tap(tester, find.byKey(const Key('signup-trainings-continue')));
    await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));

    final reported = _reported(http);
    expect(
      [for (final b in reported) b['step']],
      ['visit', 'sport', 'club', 'team', 'you', 'done'],
    );
    final visit = reported.first['visit']! as String;
    expect(visit, matches(RegExp(r'^[A-Za-z0-9-]{16,64}$')));
    for (final body in reported) {
      expect(body['flow'], 'signup');
      expect(body['visit'], visit);
      expect(body['platform'], 'android');
      // Geen naam, adres of club: alleen de stap.
      expect(
        body.keys.toSet().difference({
          'flow',
          'step',
          'visit',
          'platform',
          'sport',
        }),
        isEmpty,
      );
      expect(http.requestsTo(_steps).first.authorization, isNull);
    }
    expect(reported.first.containsKey('sport'), isFalse);
    expect(reported[1]['sport'], 'football');
    expect(reported.last['sport'], 'football');
  });

  testWidgets('sport uit de link telt meteen als gekozen, met de herkomst '
      'uit de winkellink', (tester) async {
    final http = await _open(
      tester,
      AppRoutes.signupLink(sport: 'hockey'),
      until: find.byKey(const Key('signup-club-search')),
      overrides: [
        installReferrerSourceProvider.overrideWithValue(
          const _Referrer('utm_source=instagram&utm_campaign=daan-promo'),
        ),
      ],
      setup: (http) => http
        ..on('GET /signup', 200, SignupFixtures.options(sport: 'hockey'))
        ..on(_steps, 204),
    );
    await _tap(tester, find.byKey(const Key('signup-club-not-listed')));
    await _type(tester, const Key('signup-club-name'), 'HC Proef');
    await _tap(tester, find.byKey(const Key('signup-club-done')));

    final reported = _reported(http);
    expect([for (final b in reported) b['step']], ['visit', 'sport', 'club']);
    for (final body in reported) {
      expect(body['sport'], 'hockey');
      expect(body['attribution'], {
        'utm_source': 'instagram',
        'utm_campaign': 'daan-promo',
      });
    }
  });

  testWidgets('andere sport: de aanvraag telt als uitgang, zonder de sport '
      'die hij intikte', (tester) async {
    final http = await _open(
      tester,
      AppRoutes.signup,
      until: find.text('Voor welk team ben jij trainer?'),
      setup: (http) => http
        ..on('GET /signup', 200, SignupFixtures.options())
        ..on('POST /signup/other-sport', 202, SignupFixtures.requested())
        ..on(_steps, 204),
    );
    await _tap(tester, find.byKey(const ValueKey('signup-sport-other')));
    await _type(tester, const Key('signup-other-sport'), 'Handbal');
    await _type(tester, const Key('signup-other-club'), 'HV De Proefclub');
    await _type(tester, const Key('signup-other-name'), 'Sanne de Vries');
    await _type(tester, const Key('signup-other-email'), 'sanne@example.com');
    await _tap(tester, find.byKey(const Key('signup-other-submit')));
    await pumpUntilFound(
      tester,
      find.byKey(const ValueKey('signup-requested')),
    );

    final reported = _reported(http);
    expect([for (final b in reported) b['step']], ['visit', 'other_sport']);
    expect(reported.last.containsKey('sport'), isFalse);
    expect(reported.last['visit'], reported.first['visit']);
  });
}
