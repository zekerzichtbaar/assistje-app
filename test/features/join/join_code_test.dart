import 'package:assistje/app.dart';
import 'package:assistje/core/auth/auth_controller.dart';
import 'package:assistje/core/auth/mail_app_launcher.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:assistje/features/join/application/pending_join.dart';
import 'package:assistje/features/join/data/models/join_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/field_names.dart';
import '../../helpers/pump.dart';
import '../../helpers/test_app.dart';
import 'join_fixtures.dart';

/// Meedoen met een adres dat al een account heeft: na de `202` het
/// codescherm in de app (stap `sent` van `JoinScreen`), terugkomen na een
/// uitstapje naar Mail of een herstart, en de link uit de mail als reserve.

final _now = DateTime.utc(2026, 9, 1, 19, 30);

final _show = 'GET ${JoinFixtures.joinPath}';
final _join = 'POST ${JoinFixtures.joinPath}';
final _code = 'POST ${JoinFixtures.joinPath}/code';
final _confirmShow = 'GET ${JoinFixtures.confirmPath}';
final _confirm = 'POST ${JoinFixtures.confirmPath}';

final _tip = find.byKey(const ValueKey('agenda-rsvp-tip'));
final _codeCard = find.byKey(const ValueKey('join-step-sent'));

/// Een lopende join zoals [PendingJoinNotifier] hem opslaat: Jeroen (12)
/// koos zijn naam en tikte een bekend adres in.
String _stored({Duration age = const Duration(minutes: 10)}) => PendingJoin(
  token: JoinFixtures.token,
  email: 'jeroen@example.com',
  teamId: 3,
  teamName: 'Vogels 3',
  role: JoinRole.player,
  playerId: 12,
  name: null,
  savedAt: _now.subtract(age),
).encode();

class _FakeMailApp extends MailAppLauncher {
  _FakeMailApp();

  int opened = 0;

  @override
  bool get isSupported => true;

  @override
  Future<bool> open() async {
    opened++;
    return true;
  }
}

class _Harness {
  _Harness(this.backend, this.container, this.mail);

  final TestBackend backend;
  final ProviderContainer container;
  final _FakeMailApp mail;

  String get location => container.read(routerProvider).state.uri.toString();

  PendingJoin? get pending => container.read(pendingJoinProvider);

  bool get stored => backend.prefs.containsKey(PendingJoinNotifier.storageKey);
}

/// Start de app koud, uitgelogd (of ingelogd met [token]), met [pending] als
/// opgeslagen lopende join. Na het inloggen is hij lid van Vogels 3, met
/// een activiteit waarop hij nog niet reageerde.
Future<_Harness> _launch(
  WidgetTester tester, {
  String? pending,
  String? token,
}) async {
  tester.view
    ..physicalSize = const Size(1170, 2532)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final backend = TestBackend(
    token: token,
    prefs: {'current_team_id': 3, PendingJoinNotifier.storageKey: ?pending},
  );
  await backend.init();
  backend.http
    ..on(_show, 200, JoinFixtures.link())
    ..on(
      'GET /me',
      200,
      ApiFixtures.meResponse(teams: [ApiFixtures.vogelsMembership()]),
    )
    ..on(
      'GET /teams/3/agenda',
      200,
      ApiFixtures.agendaResponse(upcoming: [ApiFixtures.agendaEvent()]),
    );
  final mail = _FakeMailApp();
  final container = ProviderContainer(
    overrides: [
      ...backend.overrides,
      mailAppLauncherProvider.overrideWithValue(mail),
      pendingJoinClockProvider.overrideWithValue(() => _now),
    ],
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  return _Harness(backend, container, mail);
}

TextField _codeField(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(const Key('login-code')));

/// Klapt "Geen mail gekregen?" open: daar zitten nieuwe code en ander adres.
Future<void> _openHelp(WidgetTester tester) async {
  final help = find.byKey(const Key('login-code-help'));
  if (help.evaluate().isEmpty) return;
  await _tap(tester, help);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// De code is goed: binnen in Vogels 3, op de agenda met de Daan-tip.
Future<void> _expectAgendaWithTip(WidgetTester tester, _Harness app) async {
  await pumpUntilFound(tester, _tip);
  await tester.pumpAndSettle();
  expect(app.container.read(authControllerProvider), AuthStatus.signedIn);
  expect(app.location, AppRoutes.home);
  expect(app.container.read(currentMembershipProvider)?.team.id, 3);
  expect(app.pending, isNull);
  expect(app.stored, isFalse);
}

void main() {
  testWidgets('202: het codescherm met het adres; de goede code zet je met de '
      'gekozen naam in het team, op de agenda met de tip', (tester) async {
    final app = await _launch(tester);
    app.backend.http
      ..on(_join, 202, JoinFixtures.confirmationSent())
      ..on(_code, 200, JoinFixtures.tokenResponse());
    await pumpUntilFound(tester, find.byKey(const Key('login-email')));
    await expectNamedFields(tester);
    app.container
        .read(routerProvider)
        .go(AppRoutes.joinLink(JoinFixtures.token));
    await pumpUntilFound(tester, find.byKey(const ValueKey('join-player-12')));

    await _tap(tester, find.byKey(const ValueKey('join-player-12')));
    await _tap(tester, find.byKey(const Key('join-claim-yes')));
    await tester.enterText(
      find.byKey(const Key('join-email')),
      'jeroen@example.com',
    );
    await _tap(tester, find.byKey(const Key('join-submit')));

    // Het codescherm: de vraag als kop, Daan zegt wat er gebeurde, het adres.
    expect(_codeCard, findsOneWidget);
    expect(find.text('Wat is de code uit je mail?'), findsOneWidget);
    expect(
      find.textContaining('Met dit adres heb je al een account'),
      findsOneWidget,
    );
    expect(find.textContaining('dan sta je in Vogels 3.'), findsOneWidget);
    expect(find.text('jeroen@example.com'), findsOneWidget);
    expect(find.byKey(const Key('join-code-login')), findsNothing);
    expect(app.container.read(authControllerProvider), AuthStatus.signedOut);

    // Native: cijfertoetsenbord, autofill uit Mail, Gereed verstuurt, focus.
    final field = _codeField(tester);
    expect(field.keyboardType, TextInputType.number);
    expect(field.autofillHints, [AutofillHints.oneTimeCode]);
    expect(field.textInputAction, TextInputAction.done);
    expect(field.focusNode!.hasFocus, isTrue);

    // De keuze staat klaar voor na een herstart.
    expect(app.pending?.email, 'jeroen@example.com');
    expect(app.pending?.playerId, 12);
    expect(app.stored, isTrue);

    // Plakken met tekst eromheen: alleen de cijfers, en meteen verder.
    await tester.enterText(
      find.byKey(const Key('login-code')),
      'Code: 042 917',
    );
    await _expectAgendaWithTip(tester, app);

    expect(app.backend.http.requestsTo(_code).single.body, {
      'email': 'jeroen@example.com',
      'code': '042917',
      'role': 'player',
      'player_id': 12,
      'name': null,
      'device_name': 'iPhone',
    });
    expect(app.backend.http.requestsTo('POST /auth/request'), isEmpty);
  });

  testWidgets('herstart met een lopende join: het codescherm komt terug met '
      'hetzelfde adres, het veld heeft focus', (tester) async {
    final app = await _launch(tester, pending: _stored());
    await pumpUntilFound(tester, _codeCard);
    await tester.pumpAndSettle();

    expect(app.location, AppRoutes.joinLink(JoinFixtures.token));
    expect(find.text('jeroen@example.com'), findsOneWidget);
    expect(_codeField(tester).focusNode!.hasFocus, isTrue);
  });

  testWidgets('herstart ingelogd (tweede team met je eigen adres): ook dan '
      'het codescherm', (tester) async {
    final app = await _launch(tester, pending: _stored(), token: '1|abc');
    await pumpUntilFound(tester, _codeCard);
    await tester.pumpAndSettle();

    expect(app.location, AppRoutes.joinLink(JoinFixtures.token));
    expect(app.container.read(authControllerProvider), AuthStatus.signedIn);
    expect(find.text('jeroen@example.com'), findsOneWidget);
  });

  testWidgets('even naar Mail en terug: scherm en half ingevulde code blijven '
      'staan', (tester) async {
    final app = await _launch(tester, pending: _stored());
    await pumpUntilFound(tester, _codeCard);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('login-code-open-mail')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('login-code-open-mail')));
    await tester.pump();
    expect(app.mail.opened, 1);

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

    expect(app.location, AppRoutes.joinLink(JoinFixtures.token));
    expect(_codeField(tester).controller!.text, '042');
    expect(find.text('jeroen@example.com'), findsOneWidget);
  });

  testWidgets('een verlopen lopende join wordt opgeruimd: gewoon het '
      'loginscherm', (tester) async {
    final app = await _launch(
      tester,
      pending: _stored(age: pendingJoinTtl + const Duration(minutes: 1)),
    );
    await pumpUntilFound(tester, find.byKey(const Key('login-email')));

    expect(app.location, AppRoutes.login);
    expect(app.pending, isNull);
    expect(app.stored, isFalse);
  });

  /// B-028: the address belongs to Bas, who is already in this team.
  Future<_Harness> codeOfBas(WidgetTester tester, {String? token}) async {
    final app = await _launch(tester, pending: _stored(), token: token);
    app.backend.http
      ..on(
        _code,
        200,
        JoinFixtures.tokenResponse(name: 'Bas', alreadyMember: true),
      )
      ..on('POST /auth/logout', 200, const <String, dynamic>{});
    await pumpUntilFound(tester, _codeCard);
    await tester.enterText(find.byKey(const Key('login-code')), '042917');
    await pumpUntilFound(tester, find.byKey(const Key('join-member-yes')));
    await tester.pumpAndSettle();
    expect(find.text('Bas, klopt dat?'), findsOneWidget);
    expect(
      find.textContaining('Met dit adres zit Bas al in dit team.'),
      findsOneWidget,
    );
    // Nobody else is logged in yet.
    expect(app.backend.tokens.token, token);
    return app;
  }

  testWidgets('adres van iemand die al in het team zit: "Ja" opent het team', (
    tester,
  ) async {
    final app = await codeOfBas(tester);
    await _tap(tester, find.byKey(const Key('join-member-yes')));
    await _expectAgendaWithTip(tester, app);
    expect(app.backend.tokens.token, '41|Zk2pQ');
    expect(app.backend.http.requestsTo('POST /auth/logout'), isEmpty);
  });

  for (final token in [null, '12|abc']) {
    testWidgets('"Nee, iemand anders": terug naar een leeg adres, er is niets '
        'veranderd (${token == null ? 'uitgelogd' : 'ingelogd'})', (
      tester,
    ) async {
      final app = await codeOfBas(tester, token: token);
      await _tap(tester, find.byKey(const Key('join-member-no')));

      final email = find.byKey(const Key('join-email'));
      expect(tester.widget<TextField>(email).controller!.text, isEmpty);
      expect(
        app.container.read(authControllerProvider),
        token == null ? AuthStatus.signedOut : AuthStatus.signedIn,
      );
      expect(app.backend.tokens.token, token);
      expect(app.stored, isFalse);
      // The token of Bas is revoked, not the one of this device.
      expect(
        app.backend.http.requestsTo('POST /auth/logout').single.authorization,
        'Bearer 41|Zk2pQ',
      );

      // The picked name is kept.
      app.backend.http.on(_join, 202, JoinFixtures.confirmationSent());
      await tester.enterText(email, 'rik@example.com');
      await _tap(tester, find.byKey(const Key('join-submit')));
      expect(
        app.backend.http.requestsTo(_join).single.body,
        allOf(
          containsPair('player_id', 12),
          containsPair('email', 'rik@example.com'),
        ),
      );
    });
  }

  testWidgets('foute code: veld leeg met focus en Daan legt het uit; daarna '
      'werkt de goede code', (tester) async {
    final app = await _launch(tester, pending: _stored());
    app.backend.http.on(
      _code,
      422,
      JoinFixtures.validation('code', 'De code is ongeldig of verlopen.'),
    );
    await pumpUntilFound(tester, _codeCard);
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('login-code')), '000000');
    await pumpUntilFound(tester, find.byKey(const Key('login-code-error')));

    expect(
      find.textContaining('Deze code klopt niet of is verlopen.'),
      findsOneWidget,
    );
    expect(_codeField(tester).controller!.text, isEmpty);
    expect(_codeField(tester).focusNode!.hasFocus, isTrue);
    expect(app.container.read(authControllerProvider), AuthStatus.signedOut);
    // Geen technische tekst van de server in beeld.
    expect(find.text('De code is ongeldig of verlopen.'), findsNothing);
    // De lopende join blijft: opnieuw proberen kan.
    expect(app.pending, isNotNull);

    app.backend.http.on(_code, 200, JoinFixtures.tokenResponse());
    await tester.enterText(find.byKey(const Key('login-code')), '042917');
    await _expectAgendaWithTip(tester, app);
  });

  testWidgets('te veel pogingen (429): Daan zegt dat je een kwartier wacht', (
    tester,
  ) async {
    final app = await _launch(tester, pending: _stored());
    app.backend.http.on(
      _code,
      429,
      JoinFixtures.validation(
        'code',
        'Te veel pogingen. Probeer het over een kwartier opnieuw.',
      ),
    );
    await pumpUntilFound(tester, _codeCard);
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('login-code')), '000000');
    await pumpUntilFound(tester, find.byKey(const Key('login-code-error')));
    expect(
      find.text(
        'Te veel pogingen. Wacht een kwartier en vraag dan een nieuwe code aan.',
      ),
      findsOneWidget,
    );
    expect(_codeField(tester).controller!.text, isEmpty);
  });

  testWidgets('opnieuw sturen terwijl je naam net gekozen is: terug naar een '
      'verse lijst (B-031)', (tester) async {
    final app = await _launch(tester, pending: _stored());
    await pumpUntilFound(tester, _codeCard);
    await tester.pumpAndSettle();
    app.backend.http
      ..on(
        'POST ${JoinFixtures.joinPath}',
        422,
        JoinFixtures.validation(
          'player_id',
          'De gekozen speler bestaat niet (meer).',
        ),
      )
      ..on(
        'GET ${JoinFixtures.joinPath}',
        200,
        JoinFixtures.link(
          players: [
            {'id': 14, 'name': 'Linda de Lange', 'shirt_number': null},
          ],
        ),
      );

    await tester.pump(const Duration(seconds: 30));
    await tester.ensureVisible(find.byKey(const Key('login-code-help')));
    await tester.tap(find.byKey(const Key('login-code-help')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('login-code-resend')));
    await tester.tap(find.byKey(const Key('login-code-resend')));
    await pumpUntilFound(tester, find.byKey(const Key('join-error')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Iemand anders koos deze naam'), findsOneWidget);
    expect(find.byKey(const ValueKey('join-player-14')), findsOneWidget);
    expect(find.byKey(const ValueKey('join-player-12')), findsNothing);
    expect(app.pending, isNull);
  });

  testWidgets('opnieuw sturen: eerst een zichtbare wachttijd, dan dezelfde '
      'aanmelding nog eens met de keuze van toen', (tester) async {
    // Net verstuurd: de wachttijd loopt nog.
    final app = await _launch(tester, pending: _stored(age: Duration.zero));
    app.backend.http.on(_join, 202, JoinFixtures.confirmationSent());
    await pumpUntilFound(tester, _codeCard);
    await tester.pumpAndSettle();

    await _openHelp(tester);
    expect(find.textContaining('Nieuwe code over'), findsOneWidget);
    final resend = find.byKey(const Key('login-code-resend'));
    await tester.ensureVisible(resend);
    await tester.pump();
    await tester.tap(resend, warnIfMissed: false);
    await tester.pump();
    expect(app.backend.http.requestsTo(_join), isEmpty);

    await tester.pump(const Duration(seconds: 10));
    expect(find.textContaining('Nieuwe code over'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('Stuur een nieuwe code'), findsOneWidget);

    await tester.ensureVisible(resend);
    await tester.pump();
    await tester.tap(resend);
    await pumpUntilFound(
      tester,
      find.text('Nieuwe code verstuurd. Kijk in je mail.'),
    );
    expect(app.backend.http.requestsTo(_join).single.body, {
      'role': 'player',
      'player_id': 12,
      'claim_confirmed': true,
      'name': null,
      'email': 'jeroen@example.com',
      'device_name': 'iPhone',
    });
    // De wachttijd begint opnieuw; het veld is klaar voor de nieuwe code.
    await _openHelp(tester);
    expect(find.textContaining('Nieuwe code over'), findsOneWidget);
    expect(_codeField(tester).focusNode!.hasFocus, isTrue);
    expect(app.pending, isNotNull);
  });

  testWidgets('de link uit de mail werkt nog: zelfde plek, lopende join '
      'opgeruimd', (tester) async {
    final app = await _launch(tester, pending: _stored());
    app.backend.http
      ..on(_confirmShow, 200, JoinFixtures.confirmation())
      ..on(_confirm, 200, JoinFixtures.tokenResponse(token: '42|conf'));
    await pumpUntilFound(tester, _codeCard);
    await tester.pumpAndSettle();

    app.container
        .read(routerProvider)
        .go(
          AppRoutes.joinConfirmLink(
            JoinFixtures.token,
            JoinFixtures.login,
            query: {'role': 'player', 'player': '12'},
          ),
        );
    await pumpUntilFound(tester, find.byKey(const Key('join-confirm-submit')));
    await _tap(tester, find.byKey(const Key('join-confirm-submit')));

    await _expectAgendaWithTip(tester, app);
    expect(app.backend.http.requestsTo(_code), isEmpty);
  });

  testWidgets('"Ander e-mailadres": terug naar de adresstap met alles erin; '
      'de lopende join vervalt', (tester) async {
    final app = await _launch(tester, pending: _stored());
    await pumpUntilFound(tester, _codeCard);
    await tester.pumpAndSettle();

    await _openHelp(tester);
    await _tap(tester, find.byKey(const Key('login-code-other-email')));

    expect(find.text('Hoe kom je er straks weer in?'), findsOneWidget);
    final email = tester.widget<TextField>(find.byKey(const Key('join-email')));
    expect(email.controller!.text, 'jeroen@example.com');
    expect(app.pending, isNull);
    expect(app.stored, isFalse);
    // De gekozen naam staat er nog: Daan noemt hem.
    expect(find.textContaining('Top, Jeroen!'), findsOneWidget);
  });

  testWidgets('sluiten: de lopende join vervalt en je staat in de app', (
    tester,
  ) async {
    final app = await _launch(tester, pending: _stored());
    await pumpUntilFound(tester, _codeCard);
    await tester.pumpAndSettle();

    // Na de eerste stap staat linksboven een pijl terug, geen kruis: stap
    // voor stap terug tot het kruis van de eerste stap.
    expect(find.byKey(const Key('join-close')), findsNothing);
    for (var i = 0; i < 5; i++) {
      if (find.byKey(const Key('join-close')).evaluate().isNotEmpty) break;
      await _tap(tester, find.byKey(const Key('join-back')));
    }
    await _tap(tester, find.byKey(const Key('join-close')));
    await pumpUntilFound(tester, find.byKey(const Key('login-email')));

    expect(app.location, AppRoutes.login);
    expect(app.pending, isNull);
    expect(app.stored, isFalse);
  });

  testWidgets('de link van de lopende join is ingetrokken: "Naar inloggen" '
      'laat hem vallen, en je komt niet steeds terug', (tester) async {
    final app = await _launch(tester, pending: _stored());
    app.backend.http.on(_show, 410, JoinFixtures.expired());
    await pumpUntilFound(tester, find.byKey(const ValueKey('join-invalid')));
    await tester.pumpAndSettle();

    await _tap(tester, find.text('Naar inloggen'));
    await pumpUntilFound(tester, find.byKey(const Key('login-email')));
    await tester.pumpAndSettle();

    expect(app.location, AppRoutes.login);
    expect(app.pending, isNull);
    expect(app.stored, isFalse);
  });

  testWidgets('ingelogd en intussen al lid (bijvoorbeeld via de maillink op '
      'de laptop): de lopende join vervalt, een herstart blijft op de agenda', (
    tester,
  ) async {
    final app = await _launch(tester, pending: _stored(), token: '1|abc');
    app.backend.http.on(_show, 200, JoinFixtures.link(alreadyMember: true));
    await pumpUntil(tester, () => app.location == AppRoutes.home);
    await tester.pumpAndSettle();

    expect(app.pending, isNull);
    expect(app.stored, isFalse);
  });

  testWidgets('opnieuw sturen terwijl het account intussen weg is: je bent '
      'meteen binnen en gaat de app in, zonder "nieuwe code verstuurd"', (
    tester,
  ) async {
    final app = await _launch(tester, pending: _stored(age: Duration.zero));
    app.backend.http.on(_join, 201, JoinFixtures.tokenResponse());
    await pumpUntilFound(tester, _codeCard);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 31));

    await _openHelp(tester);
    await _tap(tester, find.byKey(const Key('login-code-resend')));

    await _expectAgendaWithTip(tester, app);
    expect(find.text('Nieuwe code verstuurd. Kijk in je mail.'), findsNothing);
  });
}
