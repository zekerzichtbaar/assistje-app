import 'dart:convert';

import 'package:assistje/app.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/pump.dart';
import '../../helpers/test_app.dart';
import '../join/join_fixtures.dart';
import '../signup/signup_fixtures.dart';

// De deur met het toetsenbord open, op een iPhone SE: wat je moet lezen en
// waar je typt blijft in beeld (B-009, B-010), en na inloggen staat de cursor
// in het codeveld (B-011).

const double _keyboardHeight = 260;

/// Wat er tussen de sluitknop en het toetsenbord overblijft.
const Rect _visible = Rect.fromLTRB(0, 72, 375, 667 - _keyboardHeight);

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

Future<TestBackend> _open(WidgetTester tester, {String? location}) async {
  tester.view
    ..physicalSize = const Size(375, 667) * 3
    ..devicePixelRatio = 3
    ..padding = const FakeViewPadding(top: 20 * 3)
    ..viewPadding = const FakeViewPadding(top: 20 * 3);
  addTearDown(tester.view.reset);
  final backend = TestBackend();
  await backend.init();
  backend.http
    ..on('POST /auth/request', 202, ApiFixtures.requestResponse())
    ..on('GET /signup', 200, SignupFixtures.options())
    ..on('GET /signup/clubs', 200, SignupFixtures.clubs(more: 2))
    ..on('GET /signup/existing', 200, SignupFixtures.existing(found: false))
    ..on('GET ${JoinFixtures.joinPath}', 200, JoinFixtures.link())
    ..on('POST ${JoinFixtures.joinPath}', 202, JoinFixtures.confirmationSent());
  final container = backend.container();
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  await pumpUntilFound(tester, find.byKey(const Key('login-email')));
  if (location != null) {
    container.read(routerProvider).go(location);
    await tester.pumpAndSettle();
  }
  return backend;
}

/// Het toetsenbord schuift open of dicht, zoals op een toestel in stapjes.
Future<void> _keyboard(WidgetTester tester, {required bool open}) async {
  for (var i = 1; i <= 4; i++) {
    final part = open ? i / 4 : 1 - i / 4;
    tester.view.viewInsets = FakeViewPadding(
      bottom: _keyboardHeight * part * 3,
    );
    await tester.pump(const Duration(milliseconds: 60));
  }
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(Key(key)), text);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

void _expectVisible(WidgetTester tester, List<Finder> finders) {
  for (final finder in finders) {
    final rect = tester.getRect(finder);
    expect(rect.top, greaterThanOrEqualTo(_visible.top), reason: '$finder');
    expect(rect.bottom, lessThanOrEqualTo(_visible.bottom), reason: '$finder');
  }
}

Finder _key(String key) => find.byKey(ValueKey(key));

void main() {
  setUpAll(_loadFonts);

  testWidgets('club niet gevonden: veld, melding en link boven het '
      'toetsenbord', (tester) async {
    final backend = await _open(tester, location: AppRoutes.signup);
    await _tap(tester, 'signup-sport-football');
    await _keyboard(tester, open: true);
    // Eerst nog wel clubs, daarna niet meer: de kaart wordt korter.
    await _type(tester, 'signup-club-search', 'vog');
    _expectVisible(tester, [_key('signup-club-search')]);
    backend.http.on('GET /signup/clubs', 200, SignupFixtures.noClubs());
    await _type(tester, 'signup-club-search', 'vogelbestaatniet');
    _expectVisible(tester, [
      find.text('ZOEK JE CLUB'),
      _key('signup-club-search'),
      _key('signup-club-none'),
      _key('signup-club-not-listed'),
    ]);

    // Zoeken mislukt (B-013): ook die melding en "Opnieuw".
    backend.http.on('GET /signup/clubs', 429, SignupFixtures.throttled());
    await _type(tester, 'signup-club-search', 'vogelbestaat');
    _expectVisible(tester, [
      _key('signup-club-search'),
      _key('signup-club-failed'),
      _key('signup-club-retry'),
    ]);
  });

  testWidgets('elftal: Daans vraag en het label staan bij het veld', (
    tester,
  ) async {
    await _open(tester, location: AppRoutes.signup);
    await _tap(tester, 'signup-sport-football');
    await _keyboard(tester, open: true);
    await _type(tester, 'signup-club-search', 'vogel');
    await _tap(tester, 'signup-club-412');
    _expectVisible(tester, [
      _key('signup-daan'),
      find.text('ELFTAL'),
      _key('signup-designation'),
    ]);
  });

  testWidgets('stap 2: kop, uitleg en label in beeld; na het typen blijft de '
      'pagina staan', (tester) async {
    await _open(tester, location: AppRoutes.signup);
    await _tap(tester, 'signup-sport-football');
    await _keyboard(tester, open: true);
    await _type(tester, 'signup-club-search', 'vogel');
    await _tap(tester, 'signup-club-412');
    await _type(tester, 'signup-designation', '3');
    await _tap(tester, 'signup-next');
    _expectVisible(tester, [
      find.text('Wie ben jij?'),
      _key('signup-daan'),
      find.text('JE NAAM'),
      _key('signup-name'),
    ]);

    // Vegen naar de knop sluit het toetsenbord. De pagina springt niet
    // naar boven: één veeg is genoeg.
    await _type(tester, 'signup-name', 'Sanne Proef');
    await _type(tester, 'signup-email', 'sanne@example.com');
    final before = tester.getTopLeft(_key('signup-email')).dy;
    await tester.drag(_key('signup-email'), const Offset(0, -150));
    await tester.pump();
    expect(tester.getTopLeft(_key('signup-email')).dy, lessThan(before));
    await _keyboard(tester, open: false);
    expect(find.byKey(const Key('door-logo')), findsOneWidget);
    expect(tester.getRect(_key('signup-next')).bottom, lessThanOrEqualTo(667));
  });

  testWidgets('andere sport: de vraag en het label in beeld', (tester) async {
    await _open(tester, location: AppRoutes.signup);
    await _tap(tester, 'signup-sport-other');
    await _keyboard(tester, open: true);
    _expectVisible(tester, [
      find.text('Welke sport doen jullie?'),
      _key('signup-other-sport'),
    ]);

    // Vegen sluit het toetsenbord en het logo komt terug, maar wat je ziet
    // blijft staan waar je het heen veegde.
    await tester.drag(_key('signup-other-sport'), const Offset(0, -120));
    await tester.pumpAndSettle();
    final dragged = tester.getTopLeft(_key('signup-other-club')).dy;
    await _keyboard(tester, open: false);
    expect(find.byKey(const Key('door-logo')), findsOneWidget);
    expect(
      tester.getTopLeft(_key('signup-other-club')).dy,
      moreOrLessEquals(dragged, epsilon: 1),
    );
  });

  testWidgets('meedoen: kop, uitleg en label bij naam, adres en code', (
    tester,
  ) async {
    final backend = await _open(
      tester,
      location: AppRoutes.joinLink(JoinFixtures.token),
    );
    await _tap(tester, 'join-role-spectator');
    await _keyboard(tester, open: true);
    _expectVisible(tester, [
      find.text('Hoe heet je?'),
      _key('signup-daan'),
      _key('join-name'),
    ]);
    await _type(tester, 'join-name', 'Oma');
    await _tap(tester, 'join-next');
    _expectVisible(tester, [
      find.text('Hoe kom je er straks weer in?'),
      find.textContaining('zonder adres werkt alleen dit toestel'),
      find.text('E-MAILADRES'),
      _key('join-email'),
    ]);
    // Zodra je typt schuift de knop erbij.
    await _type(tester, 'join-email', 'oma@example.com');
    _expectVisible(tester, [_key('join-email'), _key('join-submit')]);
    await _tap(tester, 'join-submit');
    _expectVisible(tester, [
      _key('signup-daan'),
      find.text('INLOGCODE'),
      _key('login-code'),
    ]);

    // Een foute code: ook wat er mis is staat boven het toetsenbord.
    backend.http.on('POST ${JoinFixtures.joinPath}/code', 422, {
      'message': 'Fout.',
      'errors': {
        'code': ['Fout.'],
      },
    });
    await _type(tester, 'login-code', '123456');
    _expectVisible(tester, [_key('login-code'), _key('login-code-error')]);

    // Te veel pogingen (B-012).
    backend.http.on('POST ${JoinFixtures.joinPath}/code', 429, {
      'message': 'Too Many Attempts.',
    });
    await _type(tester, 'login-code', '654321');
    expect(find.textContaining('Wacht een kwartier'), findsOneWidget);
    _expectVisible(tester, [_key('login-code'), _key('login-code-error')]);
  });

  testWidgets('teamlink plakken: uitleg, veld, knop en melding boven het '
      'toetsenbord', (tester) async {
    await _open(tester);
    await _tap(tester, 'login-teamlink');
    await _keyboard(tester, open: true);
    _expectVisible(tester, [
      find.text('Plak hier je teamlink'),
      _key('signup-daan'),
      _key('paste-link'),
    ]);
    await _type(tester, 'paste-link', 'Zaterdag om tien uur');
    _expectVisible(tester, [_key('paste-link'), _key('paste-link-submit')]);
    await _tap(tester, 'paste-link-submit');
    _expectVisible(tester, [
      _key('paste-link'),
      find.textContaining('Hier zit geen teamlink in.'),
    ]);
  });

  testWidgets('lange lijst namen: "Kijk je alleen mee?" staat er zonder vegen '
      '(B-034)', (tester) async {
    final backend = await _open(tester);
    backend.http.on(
      'GET ${JoinFixtures.joinPath}',
      200,
      JoinFixtures.link(
        players: [
          for (var i = 1; i <= 18; i++)
            {'id': i, 'name': 'Speler $i', 'shirt_number': i},
        ],
      ),
    );
    final app = tester.element(find.byType(AssistjeApp));
    ProviderScope.containerOf(
      app,
    ).read(routerProvider).go(AppRoutes.joinLink(JoinFixtures.token));
    await pumpUntilFound(tester, _key('join-player-1'));
    final spectator = tester.getRect(_key('join-role-spectator'));
    expect(spectator.bottom, lessThanOrEqualTo(667));
    expect(
      spectator.bottom,
      lessThanOrEqualTo(tester.getRect(_key('join-player-1')).top),
    );
  });

  testWidgets(
    'inloggen: niets sluit het toetsenbord van het codeveld',
    (tester) async {
      await _open(tester);
      await _type(tester, 'login-email', 'sam@example.com');
      tester.testTextInput.log.clear();
      await tester.tap(find.text('Stuur mij een code'));
      await pumpUntilFound(tester, _key('login-code'));
      final calls = [for (final c in tester.testTextInput.log) c.method];
      final shown = calls.lastIndexOf('TextInput.show');
      expect(shown, isNonNegative);
      // iOS haalt de cursor weg bij elk van deze aanroepen.
      expect(
        calls.skip(shown),
        isNot(
          contains(
            anyOf(
              'TextInput.finishAutofillContext',
              'TextInput.clearClient',
              'TextInput.hide',
            ),
          ),
        ),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
