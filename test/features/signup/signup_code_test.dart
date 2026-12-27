import 'dart:async';

import 'package:assistje/app.dart';
import 'package:assistje/core/auth/auth_controller.dart';
import 'package:assistje/core/auth/mail_app_launcher.dart';
import 'package:assistje/core/deep_links/deep_link_handler.dart';
import 'package:assistje/core/deep_links/deep_link_mapper.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:assistje/features/signup/application/pending_signup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/pump.dart';
import '../../helpers/test_app.dart';
import '../onboarding/onboarding_fixtures.dart';
import '../player_management/pm_fixtures.dart';

/// Het codescherm na aanmelden ([AppRoutes.signupCode]): terugkomen na een
/// uitstapje naar Mail of een herstart, de code invullen zoals in een
/// native app, en de link uit de mail als reserve.

final _now = DateTime.utc(2026, 9, 1, 19, 30);

/// Een lopende aanmelding zoals [PendingSignupNotifier] hem opslaat.
String _stored({
  Duration age = const Duration(minutes: 10),
  bool already = false,
}) => PendingSignup(
  email: 'trainer@example.com',
  teamName: 'Valleivogels 3',
  teamSlug: 'valleivogels-3',
  already: already,
  savedAt: _now.subtract(age),
).encode();

/// Het team dat de aanmelding opleverde, zoals `/me` het na inloggen kent:
/// jij bent de trainer en de onboarding staat open.
Map<String, dynamic> _newTeamMembership() {
  final membership = ApiFixtures.vogelsMembership();
  return {
    ...membership,
    'role': 'trainer',
    'onboarding_open': true,
    'team': {
      ...(membership['team'] as Map<String, dynamic>),
      'id': 31,
      'name': 'Valleivogels 3',
      'slug': 'valleivogels-3',
    },
  };
}

class _FakeLinks implements DeepLinkSource {
  _FakeLinks(this.controller);

  final StreamController<Uri> controller;

  @override
  Stream<Uri> get links => controller.stream;
}

class _FakeMailApp extends MailAppLauncher {
  _FakeMailApp();

  bool result = true;
  int opened = 0;

  @override
  bool get isSupported => true;

  @override
  Future<bool> open() async {
    opened++;
    return result;
  }
}

class _Harness {
  _Harness(this.backend, this.container, this.links, this.mail);

  final TestBackend backend;
  final ProviderContainer container;
  final _FakeLinks links;
  final _FakeMailApp mail;

  String get location => container.read(routerProvider).state.uri.toString();

  /// `/me` na het inloggen, plus wat "Aan de slag" van het nieuwe team laadt.
  void serveMe() => backend.http
    ..on(
      'GET /me',
      200,
      ApiFixtures.meResponse(
        teams: [ApiFixtures.vogelsMembership(), _newTeamMembership()],
      ),
    )
    ..on('GET /teams/31/agenda', 200, ApiFixtures.emptyAgendaResponse())
    ..on(
      'GET /teams/31/onboarding',
      200,
      OnboardingFixtures.checklist(
        teamDone: false,
        scheduleDone: false,
        withMatch: false,
      ),
    )
    ..on('GET /teams/31/teamlink', 200, PmFixtures.teamLink());
}

/// Start de app koud (uitgelogd), met [pending] als opgeslagen aanmelding.
Future<_Harness> _launch(WidgetTester tester, {String? pending}) async {
  tester.view
    ..physicalSize = const Size(1170, 2532)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final backend = TestBackend(
    prefs: {PendingSignupNotifier.storageKey: ?pending},
  );
  await backend.init();
  final controller = StreamController<Uri>.broadcast();
  final links = _FakeLinks(controller);
  final mail = _FakeMailApp();
  final container = ProviderContainer(
    overrides: [
      ...backend.overrides,
      deepLinkSourceProvider.overrideWithValue(links),
      mailAppLauncherProvider.overrideWithValue(mail),
      pendingSignupClockProvider.overrideWithValue(() => _now),
    ],
    retry: (_, _) => null,
  );
  addTearDown(() async {
    container.dispose();
    await controller.close();
  });
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  return _Harness(backend, container, links, mail);
}

TextField _codeField(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(const Key('login-code')));

void main() {
  testWidgets('herstart met een lopende aanmelding: het codescherm komt terug '
      'met hetzelfde adres, het veld heeft focus', (tester) async {
    final app = await _launch(tester, pending: _stored());
    await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));

    expect(app.location, AppRoutes.signupCode);
    expect(find.text('Valleivogels 3 staat klaar'), findsOneWidget);
    expect(find.text('trainer@example.com'), findsOneWidget);

    // Native: cijfertoetsenbord, autofill uit Mail, Gereed verstuurt.
    final field = _codeField(tester);
    expect(field.keyboardType, TextInputType.number);
    expect(field.autofillHints, [AutofillHints.oneTimeCode]);
    expect(field.textInputAction, TextInputAction.done);
    expect(field.focusNode!.hasFocus, isTrue);
  });

  testWidgets('even naar Mail en terug: scherm en half ingevulde code blijven '
      'staan', (tester) async {
    final app = await _launch(tester, pending: _stored());
    await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));
    await tester.enterText(find.byKey(const Key('login-code')), '042');
    await tester.pump();

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(app.location, AppRoutes.signupCode);
    expect(_codeField(tester).controller!.text, '042');
    expect(find.text('trainer@example.com'), findsOneWidget);
  });

  testWidgets('een verlopen aanmelding wordt opgeruimd: gewoon het '
      'loginscherm', (tester) async {
    final app = await _launch(
      tester,
      pending: _stored(age: pendingSignupTtl + const Duration(minutes: 1)),
    );
    await pumpUntilFound(tester, find.byKey(const Key('login-email')));

    expect(app.location, AppRoutes.login);
    expect(app.container.read(pendingSignupProvider), isNull);
    expect(
      app.backend.prefs.containsKey(PendingSignupNotifier.storageKey),
      isFalse,
    );
  });

  testWidgets('foute code: veld leeg met focus en Daan legt het uit; daarna '
      'logt de goede code in op het nieuwe team', (tester) async {
    final app = await _launch(tester, pending: _stored());
    app.backend.http.on('POST /auth/exchange', 422, {
      'message': 'De code is ongeldig of verlopen.',
      'errors': {
        'code': ['De code is ongeldig of verlopen.'],
      },
    });
    await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));

    await tester.enterText(find.byKey(const Key('login-code')), '000000');
    await pumpUntilFound(tester, find.byKey(const Key('login-code-error')));

    expect(
      find.textContaining('Deze code klopt niet of is verlopen.'),
      findsOneWidget,
    );
    expect(_codeField(tester).controller!.text, isEmpty);
    expect(_codeField(tester).focusNode!.hasFocus, isTrue);
    expect(app.container.read(authControllerProvider), AuthStatus.signedOut);
    // De aanmelding blijft staan: opnieuw proberen kan.
    expect(app.container.read(pendingSignupProvider), isNotNull);

    app.backend.http.on(
      'POST /auth/exchange',
      200,
      ApiFixtures.exchangeResponse(),
    );
    app.serveMe();
    // Plakken met tekst eromheen: alleen de cijfers, en meteen verder.
    await tester.enterText(
      find.byKey(const Key('login-code')),
      'Code: 042 917',
    );
    // Op "Aan de slag" van het nieuwe team.
    await pumpUntilFound(
      tester,
      find.byKey(const ValueKey('onboarding-screen')),
    );

    expect(app.backend.http.requestsTo('POST /auth/exchange').last.body, {
      'email': 'trainer@example.com',
      'code': '042917',
      'device_name': 'iPhone',
    });
    await pumpUntil(
      tester,
      () =>
          app.container.read(currentMembershipProvider)?.team.slug ==
          'valleivogels-3',
    );
    await tester.pumpAndSettle();
    expect(app.location, AppRoutes.onboarding);
    expect(app.backend.http.requestsTo('GET /teams/31/onboarding'), isNotEmpty);
    expect(app.container.read(pendingSignupProvider), isNull);
    expect(
      app.backend.prefs.containsKey(PendingSignupNotifier.storageKey),
      isFalse,
    );
  });

  testWidgets('de link uit de mail werkt nog: zelfde team, aanmelding '
      'opgeruimd', (tester) async {
    final app = await _launch(tester, pending: _stored());
    app.backend.http.on(
      'POST /auth/exchange',
      200,
      ApiFixtures.exchangeResponse(),
    );
    app.serveMe();
    await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));

    final token = 'k' * 64;
    app.links.controller.add(
      Uri.parse('https://valleivogels-3.assistje.nl/magic/$token'),
    );
    // Dezelfde plek als met de code: "Aan de slag" van het nieuwe team.
    await pumpUntilFound(
      tester,
      find.byKey(const ValueKey('onboarding-screen')),
    );

    expect(app.backend.http.requestsTo('POST /auth/exchange').single.body, {
      'token': token,
      'device_name': 'iPhone',
    });
    await pumpUntil(
      tester,
      () =>
          app.container.read(currentMembershipProvider)?.team.slug ==
          'valleivogels-3',
    );
    await tester.pumpAndSettle();
    expect(app.location, AppRoutes.onboarding);
    expect(app.backend.http.requestsTo('GET /teams/31/onboarding'), isNotEmpty);
    expect(app.container.read(pendingSignupProvider), isNull);
  });

  testWidgets('opnieuw sturen: eerst een zichtbare wachttijd, dan een nieuwe '
      'code voor het adres en het team', (tester) async {
    // Net aangemeld: de wachttijd loopt nog.
    final app = await _launch(tester, pending: _stored(age: Duration.zero));
    app.backend.http.on(
      'POST /auth/request',
      202,
      ApiFixtures.requestResponse(),
    );
    await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));

    // De nieuwe code zit achter "Geen mail gekregen?".
    await tester.ensureVisible(find.byKey(const Key('login-code-help')));
    await tester.tap(find.byKey(const Key('login-code-help')));
    await tester.pumpAndSettle();
    // The help scrolls into view first, meanwhile the clock may tick once.
    expect(find.textContaining(RegExp('over (29|30) s')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('login-code-resend')));
    await tester.tap(find.byKey(const Key('login-code-resend')));
    await tester.pump();
    expect(app.backend.http.requestsTo('POST /auth/request'), isEmpty);

    await tester.pump(const Duration(seconds: 10));
    expect(find.textContaining(RegExp('over (19|20) s')), findsOneWidget);
    await tester.pump(const Duration(seconds: 20));
    expect(find.text('Stuur een nieuwe code'), findsOneWidget);

    await tester.tap(find.byKey(const Key('login-code-resend')));
    await pumpUntilFound(
      tester,
      find.text('Nieuwe code verstuurd. Kijk in je mail.'),
    );
    expect(app.backend.http.requestsTo('POST /auth/request').single.body, {
      'email': 'trainer@example.com',
      'team': 'valleivogels-3',
    });
    // En de wachttijd begint opnieuw; het veld is klaar voor de nieuwe code.
    expect(find.text('Nieuwe code over 30 s'), findsOneWidget);
    expect(_codeField(tester).focusNode!.hasFocus, isTrue);
  });

  testWidgets('"Open je mail" opent de mail-app; lukt dat niet, dan zegt '
      'Daan het', (tester) async {
    final app = await _launch(tester, pending: _stored());
    await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));

    await tester.tap(find.byKey(const Key('login-code-open-mail')));
    await tester.pump();
    expect(app.mail.opened, 1);
    expect(
      find.text('Je mail-app ging niet open. Open hem even zelf.'),
      findsNothing,
    );

    app.mail.result = false;
    await tester.tap(find.byKey(const Key('login-code-open-mail')));
    await pumpUntilFound(
      tester,
      find.text('Je mail-app ging niet open. Open hem even zelf.'),
    );
    expect(app.mail.opened, 2);
  });

  testWidgets('terug: de aanmelding vervalt en je staat op het loginscherm', (
    tester,
  ) async {
    final app = await _launch(tester, pending: _stored(already: true));
    await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));
    expect(find.text('Je hebt Valleivogels 3 al'), findsOneWidget);

    await tester.tap(find.byKey(const Key('signup-code-back')));
    await pumpUntilFound(tester, find.byKey(const Key('login-email')));

    expect(app.location, startsWith('${AppRoutes.login}?email='));
    expect(app.container.read(pendingSignupProvider), isNull);
    expect(
      app.backend.prefs.containsKey(PendingSignupNotifier.storageKey),
      isFalse,
    );
  });

  testWidgets('foute code en dan terug: een latere login komt niet op "Aan '
      'de slag" van dit team uit', (tester) async {
    final app = await _launch(tester, pending: _stored());
    app.backend.http.on('POST /auth/exchange', 422, {
      'message': 'De code is ongeldig of verlopen.',
      'errors': {
        'code': ['De code is ongeldig of verlopen.'],
      },
    });
    await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));
    final handler = app.container.read(deepLinkHandlerProvider);

    await tester.enterText(find.byKey(const Key('login-code')), '000000');
    await pumpUntilFound(tester, find.byKey(const Key('login-code-error')));
    // De route voor na het inloggen is weer vergeten.
    expect(handler.pending, isNull);

    await tester.tap(find.byKey(const Key('signup-code-back')));
    await pumpUntilFound(tester, find.byKey(const Key('login-email')));
    expect(handler.pending, isNull);
  });

  testWidgets('terug zonder code: geen onthouden route', (tester) async {
    final app = await _launch(tester, pending: _stored());
    await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));
    final handler = app.container.read(deepLinkHandlerProvider);
    // Een route van elders (bijvoorbeeld een push) blijft gewoon staan.
    const elsewhere = OpenRoute('/agenda', teamSlug: 'vogels');
    handler.openAfterSignIn(elsewhere);

    await tester.tap(find.byKey(const Key('signup-code-back')));
    await pumpUntilFound(tester, find.byKey(const Key('login-email')));
    expect(handler.pending, same(elsewhere));
  });
}
