import 'dart:async';

import 'package:assistje/app.dart';
import 'package:assistje/core/attribution/install_referrer.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:assistje/core/widgets/sticker_progress_bar.dart';
import 'package:assistje/features/auth/presentation/widgets/door_board.dart';
import 'package:assistje/features/signup/application/pending_signup.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/test_app.dart';
import 'signup_fixtures.dart';

const _options = 'GET /signup';
const _clubs = 'GET /signup/clubs';
const _existing = 'GET /signup/existing';
const _submit = 'POST /signup';
const _other = 'POST /signup/other-sport';

/// Start de app (uitgelogd, of ingelogd met [token] en [teams]) en wacht
/// op [ready]; [setup] zet de nep-API klaar.
Future<(ProviderContainer, FakeHttpAdapter)> _start(
  WidgetTester tester, {
  String? token,
  List<Map<String, dynamic>> teams = const [],
  required Finder ready,
  void Function(FakeHttpAdapter http)? setup,
  List<Override> overrides = const [],
}) async {
  tester.view
    ..physicalSize = const Size(1800, 4200)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final backend = TestBackend(token: token);
  await backend.init();
  backend.http.on('GET /me', 200, ApiFixtures.meResponse(teams: teams));
  setup?.call(backend.http);
  final container = ProviderContainer(
    overrides: [...backend.overrides, ...overrides],
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  await pumpUntilFound(tester, ready);
  return (container, backend.http);
}

/// Uitgelogd, meteen naar [location].
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester,
  String location, {
  required Finder until,
  void Function(FakeHttpAdapter http)? setup,
  List<Override> overrides = const [],
}) async {
  final (container, http) = await _start(
    tester,
    ready: find.byKey(const Key('login-email')),
    setup: setup,
    overrides: overrides,
  );
  container.read(routerProvider).go(location);
  await pumpUntilFound(tester, until);
  return (container, http);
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

String _location(ProviderContainer container) =>
    container.read(routerProvider).state.uri.toString();

/// De twee vinkjes in de stap "jij": toestemming van de spelers en de
/// voorwaarden. Zonder allebei blijft Volgende uit.
Future<void> _agree(WidgetTester tester) async {
  await _tap(tester, find.byKey(const Key('signup-consent')));
  await _tap(tester, find.byKey(const Key('signup-terms')));
}

/// Heeft het veld met [key] de focus?
bool _focused(WidgetTester tester, Key key) => tester
    .widget<EditableText>(
      find.descendant(of: find.byKey(key), matching: find.byType(EditableText)),
    )
    .focusNode
    .hasFocus;

TextField _field(WidgetTester tester, Key key) =>
    tester.widget<TextField>(find.byKey(key));

/// Stap 1 met de sport al gekozen: club 412 zoeken en kiezen, elftal 3
/// (nog niet bezet); dan naam en adres en door naar de trainingen.
Future<void> _clubTeamYou(WidgetTester tester) async {
  await _type(tester, const Key('signup-club-search'), 'vogel');
  await tester.pump(const Duration(milliseconds: 300));
  await pumpUntilFound(tester, find.byKey(const ValueKey('signup-club-412')));
  expect(find.text('Scherpenzeel'), findsOneWidget);
  await _tap(tester, find.byKey(const ValueKey('signup-club-412')));

  // De club staat als vlak in dezelfde kaart, het elftal eronder.
  expect(find.byKey(const Key('signup-club-chosen-panel')), findsOneWidget);
  expect(find.text('STAP 1 VAN 3'), findsOneWidget);
  await _type(tester, const Key('signup-designation'), '3');
  await _tap(tester, find.byKey(const Key('signup-next')));

  expect(find.text('Wie ben jij?'), findsOneWidget);
  expect(find.text('STAP 2 VAN 3'), findsOneWidget);
  await _type(tester, const Key('signup-name'), 'Sanne de Vries');
  await _type(tester, const Key('signup-email'), 'sanne@example.com');
  await _agree(tester);
  // "Hoe ken je Assistje?" vraagt Daan later op "Aan de slag".
  expect(find.byKey(const ValueKey('signup-source-daan')), findsNothing);
  await _tap(tester, find.byKey(const Key('signup-next')));
  expect(find.text('Wanneer trainen jullie?'), findsOneWidget);
  expect(find.text('STAP 3 VAN 3'), findsOneWidget);
}

/// Hockey uit de link: club zelf intikken (subscherm), team, en tot op de
/// stap "jij".
Future<void> _hockeyToYou(WidgetTester tester) async {
  // Still step 1: the bar stays where it was, it does not start again at zero.
  await tester.tap(find.byKey(const Key('signup-club-not-listed')));
  await tester.pump();
  expect(tester.widgetList<StickerBar>(find.byType(StickerBar)).last.from, 1);
  await tester.pumpAndSettle();
  await _type(tester, const Key('signup-club-name'), 'HC Proef');
  await _tap(tester, find.byKey(const Key('signup-club-done')));
  await _type(tester, const Key('signup-designation'), 'Heren 3');
  await _tap(tester, find.byKey(const Key('signup-next')));
  expect(find.text('Wie ben jij?'), findsOneWidget);
}

Future<void> _hockeyToTrainings(WidgetTester tester) async {
  await _hockeyToYou(tester);
  await _type(tester, const Key('signup-name'), 'Sanne');
  await _type(tester, const Key('signup-email'), 'sanne@example.com');
  await _agree(tester);
  await _tap(tester, find.byKey(const Key('signup-next')));
  expect(find.text('Wanneer trainen jullie?'), findsOneWidget);
  // Er staat geen dag vooraf aan: de trainer kiest dinsdag.
  await _tap(tester, find.byKey(const ValueKey('signup-day-2')));
}

/// Het team dat de aanmelding opleverde, zoals `/me` het na inloggen kent.
Map<String, dynamic> _newTeamMembership() {
  final membership = ApiFixtures.vogelsMembership();
  return {
    ...membership,
    'team': {
      ...(membership['team'] as Map<String, dynamic>),
      'id': 31,
      'name': 'Valleivogels 3',
      'slug': 'valleivogels-3',
    },
  };
}

/// Een winkellink die pas gelezen is als de aanmelding al verstuurd wordt.
class _SlowReferrer implements InstallReferrerSource {
  final completer = Completer<String?>();

  @override
  Future<String?> read() => completer.future;
}

void main() {
  testWidgets('de bron uit de winkellink gaat mee, ook als die bij het '
      'versturen nog gelezen werd', (tester) async {
    final slow = _SlowReferrer();
    final (_, http) = await _open(
      tester,
      AppRoutes.signupLink(sport: 'hockey'),
      until: find.byKey(const Key('signup-club-search')),
      overrides: [installReferrerSourceProvider.overrideWithValue(slow)],
      setup: (http) => http
        ..on(_options, 200, SignupFixtures.options(sport: 'hockey'))
        ..on(_submit, 202, SignupFixtures.sent()),
    );
    await _hockeyToTrainings(tester);
    await tester.tap(find.byKey(const Key('signup-trainings-continue')));
    await tester.pump();
    slow.completer.complete('utm_source=instagram&utm_campaign=daan-promo');
    await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));

    expect((http.requestsTo(_submit).single.body! as Map)['attribution'], {
      'utm_source': 'instagram',
      'utm_campaign': 'daan-promo',
    });
  });

  testWidgets(
    'uitgelogd vanaf het loginscherm: sport/club/team, jij, trainingen '
    '→ codescherm → ingelogd op het nieuwe team',
    (tester) async {
      final (container, http) = await _start(
        tester,
        ready: find.byKey(const Key('login-email')),
        setup: (http) => http
          ..on(_options, 200, SignupFixtures.options())
          ..on(_clubs, 200, SignupFixtures.clubs(more: 2))
          ..on(_existing, 200, SignupFixtures.existing(found: false))
          ..on(_submit, 202, SignupFixtures.sent())
          ..on('POST /auth/exchange', 200, ApiFixtures.exchangeResponse()),
      );

      expect(find.text('Nieuw team aanmelden'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('login-signup')));
      await pumpUntilFound(
        tester,
        find.text('Voor welk team ben jij trainer?'),
      );
      expect(_location(container), AppRoutes.signup);
      expect(find.text('STAP 1 VAN 3'), findsOneWidget);
      expect(find.text('VOLLEYBAL'), findsOneWidget);
      // Eerst de sport: nog geen zoekveld.
      expect(find.byKey(const Key('signup-club-search')), findsNothing);

      await _tap(tester, find.byKey(const ValueKey('signup-sport-football')));
      // Zelfde kaart, zelfde stap: nu met het zoekveld.
      expect(find.byKey(const ValueKey('signup-step-team')), findsOneWidget);
      expect(find.text('STAP 1 VAN 3'), findsOneWidget);

      await _clubTeamYou(tester);
      expect(http.requestsTo(_clubs).last.options.uri.queryParameters, {
        'q': 'vogel',
        'sport': 'football',
      });
      expect(http.requestsTo(_existing).single.options.uri.queryParameters, {
        'club_id': '412',
        'sport': 'football',
        'designation': '3',
      });

      // Geen dag vooraf: dinsdag kiezen, en donderdag erbij.
      await _tap(tester, find.byKey(const ValueKey('signup-day-2')));
      await _tap(tester, find.byKey(const ValueKey('signup-day-4')));
      expect(find.byKey(const ValueKey('signup-slot-4')), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('signup-venue-2')),
        'Sportpark De Breehoek',
      );
      await tester.pump();
      expect(find.text('Maak mijn team aan'), findsOneWidget);
      await _tap(tester, find.byKey(const Key('signup-trainings-continue')));

      // Meteen het codescherm, in de app, met het adres erbij.
      await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));
      expect(_location(container), AppRoutes.signupCode);
      expect(find.text('Valleivogels 3 staat klaar'), findsOneWidget);
      expect(find.text('patrick@example.com'), findsOneWidget);
      // Geen tweede mail: de code staat al in de welkomstmail.
      expect(http.requestsTo('POST /auth/request'), isEmpty);
      // Geen programma en geen zelfgekozen bron meer in de aanmelding.
      expect(http.requestsTo(_submit).single.body, {
        'sport': 'football',
        'club_id': 412,
        'club_name': null,
        'designation': '3',
        'name': 'Sanne de Vries',
        'email': 'sanne@example.com',
        'trainings': [
          {
            'weekday': 2,
            'starts_at': '19:30',
            'ends_at': '21:00',
            'venue': 'Sportpark De Breehoek',
          },
          {
            'weekday': 4,
            'starts_at': '19:30',
            'ends_at': '21:00',
            'venue': null,
          },
        ],
        'schedule_feed_url': null,
        'duplicate_ok': false,
        'terms_accepted': true,
        'players_consent': true,
      });

      // De code uit de mail: ingelogd, en het nieuwe team is actief.
      http.on(
        'GET /me',
        200,
        ApiFixtures.meResponse(
          teams: [ApiFixtures.vogelsMembership(), _newTeamMembership()],
        ),
      );
      await tester.enterText(find.byKey(const Key('login-code')), '042917');
      await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));
      expect(http.requestsTo('POST /auth/exchange').single.body, {
        'email': 'patrick@example.com',
        'code': '042917',
        'device_name': 'iPhone',
      });
      await pumpUntil(
        tester,
        () =>
            container.read(currentMembershipProvider)?.team.slug ==
            'valleivogels-3',
      );
      expect(container.read(pendingSignupProvider), isNull);
    },
  );

  testWidgets('native velden: focus bij binnenkomen, Volgende en Gereed, '
      'het juiste toetsenbord en autofill', (tester) async {
    final (_, http) = await _open(
      tester,
      AppRoutes.signup,
      until: find.text('Voor welk team ben jij trainer?'),
      setup: (http) => http
        ..on(_options, 200, SignupFixtures.options())
        ..on(_clubs, 200, SignupFixtures.clubs())
        ..on(_existing, 200, SignupFixtures.existing(found: false)),
    );
    await tester.pumpAndSettle();
    // Eerst de sportchips: geen veld, dus geen toetsenbord.
    expect(
      FocusManager.instance.primaryFocus?.context?.widget,
      isNot(isA<EditableText>()),
    );

    // Sport gekozen: het zoekveld krijgt focus.
    await _tap(tester, find.byKey(const ValueKey('signup-sport-football')));
    expect(_focused(tester, const Key('signup-club-search')), isTrue);
    final search = _field(tester, const Key('signup-club-search'));
    expect(search.textInputAction, TextInputAction.search);
    expect(search.autocorrect, isFalse);
    expect(search.textCapitalization, TextCapitalization.words);

    // Club gekozen: het elftal krijgt focus; Gereed = Verder.
    await _type(tester, const Key('signup-club-search'), 'vogel');
    await tester.pump(const Duration(milliseconds: 300));
    await pumpUntilFound(tester, find.byKey(const ValueKey('signup-club-412')));
    await _tap(tester, find.byKey(const ValueKey('signup-club-412')));
    expect(_focused(tester, const Key('signup-designation')), isTrue);
    final designation = _field(tester, const Key('signup-designation'));
    expect(designation.textInputAction, TextInputAction.done);
    expect(designation.autocorrect, isFalse);
    expect(designation.textCapitalization, TextCapitalization.sentences);
    await tester.enterText(find.byKey(const Key('signup-designation')), '3');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(http.requestsTo(_existing), hasLength(1));

    // Stap 2: de naam krijgt focus; Volgende gaat naar het adres.
    expect(find.text('Wie ben jij?'), findsOneWidget);
    expect(_focused(tester, const Key('signup-name')), isTrue);
    final name = _field(tester, const Key('signup-name'));
    expect(name.keyboardType, TextInputType.name);
    expect(name.autofillHints, [AutofillHints.name]);
    expect(name.textInputAction, TextInputAction.next);
    expect(name.textCapitalization, TextCapitalization.words);
    await tester.enterText(find.byKey(const Key('signup-name')), 'Sanne');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(_focused(tester, const Key('signup-email')), isTrue);
    final email = _field(tester, const Key('signup-email'));
    expect(email.keyboardType, TextInputType.emailAddress);
    expect(email.autofillHints, [AutofillHints.email]);
    expect(email.textInputAction, TextInputAction.done);
    expect(email.autocorrect, isFalse);
    expect(email.enableSuggestions, isFalse);
    expect(email.textCapitalization, TextCapitalization.none);

    // Gereed zonder de vinkjes: blijft op de stap.
    await tester.enterText(
      find.byKey(const Key('signup-email')),
      'sanne@example.com',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Wie ben jij?'), findsOneWidget);

    // Met de vinkjes: Gereed is de knop.
    await _agree(tester);
    await tester.showKeyboard(find.byKey(const Key('signup-email')));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Wanneer trainen jullie?'), findsOneWidget);
    // De trainingsdagen zijn geen veld: het toetsenbord is dicht.
    expect(tester.testTextInput.hasAnyClients, isFalse);
  });

  testWidgets('club zoeken mislukt: geen "niet gevonden" en geen nieuwe club, '
      'wel opnieuw (B-013)', (tester) async {
    final (_, http) = await _open(
      tester,
      AppRoutes.signup,
      until: find.byKey(const ValueKey('signup-sport-football')),
      setup: (http) => http
        ..on(_options, 200, SignupFixtures.options())
        ..routes[_clubs] = (request) => throw DioException.connectionError(
          requestOptions: request.options,
          reason: 'offline',
        ),
    );
    await _tap(tester, find.byKey(const ValueKey('signup-sport-football')));
    final search = find.byKey(const Key('signup-club-search'));
    await tester.enterText(search, 'vogel');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(
      find.text('Zoeken lukt nu niet. Controleer je internet.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('signup-club-none')), findsNothing);
    expect(find.byKey(const Key('signup-club-not-listed')), findsNothing);

    // Te veel verzoeken: niet de schuld van het internet.
    http.on(_clubs, 429, SignupFixtures.throttled());
    await _tap(tester, find.byKey(const Key('signup-club-retry')));
    expect(find.textContaining('Controleer je internet'), findsNothing);
    expect(find.textContaining('Wacht even'), findsOneWidget);

    // Weer verbinding: dezelfde zoekterm, zonder opnieuw te typen.
    http.on(_clubs, 200, SignupFixtures.clubs());
    await _tap(tester, find.byKey(const Key('signup-club-retry')));
    expect(find.byKey(const ValueKey('signup-club-412')), findsOneWidget);
    expect(find.byKey(const Key('signup-club-failed')), findsNothing);
    expect(find.byKey(const Key('signup-club-not-listed')), findsOneWidget);
    expect(tester.widget<TextField>(search).controller!.text, 'vogel');
    expect(
      http.requestsTo(_clubs).last.options.uri.queryParameters,
      containsPair('q', 'vogel'),
    );
  });

  testWidgets('sport uit de link: het zoekveld heeft focus na de overgang; '
      'naast een veld tikken sluit het toetsenbord', (tester) async {
    await _open(
      tester,
      AppRoutes.signupLink(sport: 'hockey'),
      until: find.byKey(const Key('signup-club-search')),
      setup: (http) =>
          http..on(_options, 200, SignupFixtures.options(sport: 'hockey')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('signup-sport-hockey')), findsNothing);
    expect(find.text('STAP 1 VAN 3'), findsOneWidget);
    expect(_focused(tester, const Key('signup-club-search')), isTrue);

    // Tik op de lege grond rechtsboven.
    await tester.tapAt(const Offset(590, 30));
    await tester.pumpAndSettle();
    expect(_focused(tester, const Key('signup-club-search')), isFalse);
  });

  testWidgets('deeplink ?sport=volleyball: geen sportchips, nieuwe club in het '
      'subscherm, geen programmastap; 422 springt naar het veld met focus', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      AppRoutes.signupLink(sport: 'volleyball'),
      until: find.byKey(const Key('signup-club-search')),
      setup: (http) => http
        ..on(_options, 200, SignupFixtures.options(sport: 'volleyball'))
        ..on(_clubs, 200, SignupFixtures.noClubs())
        ..on(
          _submit,
          422,
          SignupFixtures.validation({
            'email': ['Dit e-mailadres klopt niet.'],
          }),
        ),
    );

    expect(http.requestsTo(_options).single.options.uri.queryParameters, {
      'sport': 'volleyball',
    });
    expect(find.text('STAP 1 VAN 3'), findsOneWidget);
    expect(find.byKey(const Key('signup-close')), findsOneWidget);
    expect(find.byKey(const ValueKey('signup-sport-other')), findsNothing);

    await _type(tester, const Key('signup-club-search'), 'proef');
    await tester.pump(const Duration(milliseconds: 300));
    await pumpUntilFound(tester, find.byKey(const Key('signup-club-none')));
    expect(
      find.text(
        'Geen club gevonden voor “proef”. Tik op ‘Mijn club staat er '
        'niet tussen’, dan vul je hem zelf in.',
      ),
      findsOneWidget,
    );

    // Het subscherm neemt de zoekterm mee en geeft het veld focus.
    await _tap(tester, find.byKey(const Key('signup-club-not-listed')));
    expect(find.text('Hoe heet je club?'), findsOneWidget);
    expect(find.byKey(const Key('signup-back')), findsOneWidget);
    expect(_focused(tester, const Key('signup-club-name')), isTrue);
    expect(
      _field(tester, const Key('signup-club-name')).controller!.text,
      'proef',
    );
    await tester.enterText(
      find.byKey(const Key('signup-club-name')),
      'HV De Proefclub',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    // Terug op de kaart van stap 1, met de club als vlak.
    expect(find.text('Voor welk team ben jij trainer?'), findsOneWidget);
    expect(find.byKey(const Key('signup-club-manual-panel')), findsOneWidget);
    expect(find.text('HV De Proefclub'), findsOneWidget);
    expect(_focused(tester, const Key('signup-designation')), isTrue);
    await _type(tester, const Key('signup-designation'), 'DS1');
    await _tap(tester, find.byKey(const Key('signup-next')));
    // Ingetypte club: geen "staat er al"-vraag.
    expect(http.requestsTo(_existing), isEmpty);

    await _type(tester, const Key('signup-name'), 'Sanne');
    await _type(tester, const Key('signup-email'), 'sanne@example.com');
    await _agree(tester);
    await _tap(tester, find.byKey(const Key('signup-next')));
    expect(find.text('STAP 3 VAN 3'), findsOneWidget);
    expect(find.text('Maak mijn team aan'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('signup-day-2')));
    await _tap(tester, find.byKey(const Key('signup-trainings-continue')));

    final body = http.requestsTo(_submit).single.body! as Map;
    expect(body['sport'], 'volleyball');
    expect(body['club_id'], isNull);
    expect(body['club_name'], 'HV De Proefclub');
    expect(body['designation'], 'DS1');
    expect(body['schedule_feed_url'], isNull);

    // Terug op "Wie ben jij?" met de fout bij het adres, dat focus heeft.
    expect(find.text('Wie ben jij?'), findsOneWidget);
    expect(find.text('Dit e-mailadres klopt niet.'), findsOneWidget);
    expect(_focused(tester, const Key('signup-email')), isTrue);
    expect(find.text('Sanne'), findsOneWidget);
  });

  testWidgets('422 op het team: terug naar stap 1, het veld krijgt focus', (
    tester,
  ) async {
    await _open(
      tester,
      AppRoutes.signupLink(sport: 'hockey'),
      until: find.byKey(const Key('signup-club-search')),
      setup: (http) => http
        ..on(_options, 200, SignupFixtures.options(sport: 'hockey'))
        ..on(
          _submit,
          422,
          SignupFixtures.validation({
            'designation': ['Deze teamnaam kunnen we niet gebruiken.'],
            'email': ['Dit e-mailadres klopt niet.'],
          }),
        ),
    );
    await _hockeyToTrainings(tester);
    await _tap(tester, find.byKey(const Key('signup-trainings-continue')));

    // De eerste fout in de flow wint: het team, op stap 1.
    expect(find.text('STAP 1 VAN 3'), findsOneWidget);
    expect(
      find.text('Deze teamnaam kunnen we niet gebruiken.'),
      findsOneWidget,
    );
    expect(_focused(tester, const Key('signup-designation')), isTrue);
    expect(
      _field(tester, const Key('signup-designation')).controller!.text,
      'Heren 3',
    );
    // Aanpassen haalt de fout weg.
    await _type(tester, const Key('signup-designation'), 'Heren 4');
    expect(find.text('Deze teamnaam kunnen we niet gebruiken.'), findsNothing);
  });

  testWidgets('geen verbinding bij versturen: alles blijft staan, Daan zegt '
      'het, en opnieuw lukt', (tester) async {
    final (container, http) = await _open(
      tester,
      AppRoutes.signupLink(sport: 'hockey'),
      until: find.byKey(const Key('signup-club-search')),
      setup: (http) {
        http
          ..on(_options, 200, SignupFixtures.options(sport: 'hockey'))
          ..routes[_submit] = (request) => throw DioException.connectionError(
            requestOptions: request.options,
            reason: 'offline',
          );
      },
    );
    await _hockeyToTrainings(tester);
    await _tap(tester, find.byKey(const Key('signup-trainings-continue')));
    await tester.pumpAndSettle();

    expect(find.text('Wanneer trainen jullie?'), findsOneWidget);
    expect(
      find.text(
        'Geen verbinding. Controleer je internet en probeer het opnieuw.',
      ),
      findsOneWidget,
    );
    expect(find.text('Opnieuw'), findsOneWidget);
    // Geen technische tekst in beeld.
    expect(find.textContaining('offline'), findsNothing);
    expect(find.textContaining('Exception'), findsNothing);

    // Terug: wat je invulde staat er nog.
    await _tap(tester, find.byKey(const Key('signup-back')));
    expect(_field(tester, const Key('signup-name')).controller!.text, 'Sanne');
    expect(
      _field(tester, const Key('signup-email')).controller!.text,
      'sanne@example.com',
    );
    await _tap(tester, find.byKey(const Key('signup-next')));

    http.on(_submit, 202, SignupFixtures.sent());
    await _tap(tester, find.byKey(const Key('signup-trainings-continue')));
    await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));
    expect(_location(container), AppRoutes.signupCode);
  });

  testWidgets('Android-terug: vorige stap met de invoer erin, op de eerste '
      'stap sluiten', (tester) async {
    final (container, _) = await _open(
      tester,
      AppRoutes.signupLink(sport: 'hockey'),
      until: find.byKey(const Key('signup-club-search')),
      setup: (http) =>
          http..on(_options, 200, SignupFixtures.options(sport: 'hockey')),
    );
    await _hockeyToYou(tester);
    await _type(tester, const Key('signup-name'), 'Sanne');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Voor welk team ben jij trainer?'), findsOneWidget);
    expect(find.text('HC Proef'), findsOneWidget);
    expect(
      _field(tester, const Key('signup-designation')).controller!.text,
      'Heren 3',
    );
    expect(_focused(tester, const Key('signup-designation')), isTrue);

    // Weer vooruit: de naam staat er nog.
    await _tap(tester, find.byKey(const Key('signup-next')));
    expect(_field(tester, const Key('signup-name')).controller!.text, 'Sanne');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_location(container), AppRoutes.login);
  });

  testWidgets(
    'iOS: vegen vanaf de linkerrand is de vorige stap',
    (tester) async {
      await _open(
        tester,
        AppRoutes.signupLink(sport: 'hockey'),
        until: find.byKey(const Key('signup-club-search')),
        setup: (http) =>
            http..on(_options, 200, SignupFixtures.options(sport: 'hockey')),
      );
      // Op de eerste stap is er niets om naartoe terug te vegen.
      expect(find.byKey(const Key('signup-edge-swipe')), findsNothing);
      await _hockeyToYou(tester);

      await tester.dragFrom(const Offset(4, 600), const Offset(240, 0));
      await tester.pumpAndSettle();
      expect(find.text('Voor welk team ben jij trainer?'), findsOneWidget);
      expect(
        _field(tester, const Key('signup-designation')).controller!.text,
        'Heren 3',
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'elftal staat er al: melding, dan toch een nieuwe → duplicate_ok',
    (tester) async {
      final (container, http) = await _open(
        tester,
        AppRoutes.signupLink(sport: 'football'),
        until: find.byKey(const Key('signup-club-search')),
        setup: (http) => http
          ..on(_options, 200, SignupFixtures.options(sport: 'football'))
          ..on(_clubs, 200, SignupFixtures.clubs())
          ..on(_existing, 200, SignupFixtures.existing())
          ..on(_submit, 202, SignupFixtures.sent(already: true)),
      );

      await _type(tester, const Key('signup-club-search'), 'vogel');
      await tester.pump(const Duration(milliseconds: 300));
      await pumpUntilFound(
        tester,
        find.byKey(const ValueKey('signup-club-412')),
      );
      await _tap(tester, find.byKey(const ValueKey('signup-club-412')));
      await _type(tester, const Key('signup-designation'), '3');
      await _tap(tester, find.byKey(const Key('signup-next')));

      expect(find.byKey(const ValueKey('signup-taken')), findsOneWidget);
      expect(find.text('STAP 1 VAN 3'), findsOneWidget);
      expect(find.text('Valleivogels 3 staat er al'), findsOneWidget);
      expect(find.text('Inloggen op Valleivogels 3'), findsOneWidget);

      // Ander team kiezen: terug naar het veld, met focus.
      await _tap(tester, find.byKey(const Key('signup-taken-other')));
      expect(find.byKey(const Key('signup-designation')), findsOneWidget);
      expect(_focused(tester, const Key('signup-designation')), isTrue);
      await _tap(tester, find.byKey(const Key('signup-next')));
      await _tap(tester, find.byKey(const Key('signup-taken-create')));

      expect(find.text('Wie ben jij?'), findsOneWidget);
      await _type(tester, const Key('signup-name'), 'Sanne');
      await _type(tester, const Key('signup-email'), 'sanne@example.com');
      await _agree(tester);
      await _tap(tester, find.byKey(const Key('signup-next')));
      await _tap(tester, find.byKey(const ValueKey('signup-day-2')));
      await _tap(tester, find.byKey(const Key('signup-trainings-continue')));

      // `already`: hetzelfde codescherm, met Daans uitleg.
      await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));
      expect(
        (http.requestsTo(_submit).single.body! as Map)['duplicate_ok'],
        true,
      );
      expect(find.text('Je hebt Valleivogels 3 al'), findsOneWidget);
      expect(find.textContaining('dus ik maak er geen tweede'), findsOneWidget);

      // Terug → loginscherm (uitgelogd), en de aanmelding is opgeruimd.
      await _tap(tester, find.byKey(const Key('signup-code-back')));
      expect(_location(container), startsWith('${AppRoutes.login}?email='));
      expect(container.read(pendingSignupProvider), isNull);
    },
  );

  testWidgets('errors.duplicate van de server toont de melding op stap 1', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      AppRoutes.signupLink(sport: 'hockey'),
      until: find.byKey(const Key('signup-club-search')),
      setup: (http) => http
        ..on(_options, 200, SignupFixtures.options(sport: 'hockey'))
        ..on(
          _submit,
          422,
          SignupFixtures.validation({
            'duplicate': [SignupFixtures.duplicateMessage],
          }),
        ),
    );

    await _hockeyToTrainings(tester);
    await _tap(tester, find.byKey(const Key('signup-trainings-continue')));

    expect(find.text('STAP 1 VAN 3'), findsOneWidget);
    // The same message and button as for a club from the list, with the name
    // the trainer entered; the web address from the server is not shown.
    expect(find.text('HC Proef Heren 3 staat er al'), findsOneWidget);
    expect(find.textContaining('Heb je hem zelf aangemaakt?'), findsOneWidget);
    expect(find.text(SignupFixtures.duplicateMessage), findsNothing);
    expect(find.textContaining('assistje.nl'), findsNothing);
    expect(http.requestsTo(_submit), hasLength(1));

    await _tap(tester, find.byKey(const Key('signup-taken-login')));
    expect(find.byKey(const Key('login-email')), findsOneWidget);
  });

  testWidgets('trainingen: geen dag vooraf, de knop uit met "Kies minstens '
      'één dag."; een dag kiezen vult 19:30–21:00 in', (tester) async {
    final (_, http) = await _open(
      tester,
      AppRoutes.signupLink(sport: 'hockey'),
      until: find.byKey(const Key('signup-club-search')),
      setup: (http) => http
        ..on(_options, 200, SignupFixtures.options(sport: 'hockey'))
        ..on(_submit, 202, SignupFixtures.sent()),
    );
    await _hockeyToYou(tester);
    await _type(tester, const Key('signup-name'), 'Sanne');
    await _type(tester, const Key('signup-email'), 'sanne@example.com');
    await _agree(tester);
    await _tap(tester, find.byKey(const Key('signup-next')));
    expect(find.text('Wanneer trainen jullie?'), findsOneWidget);

    // Geen enkele dag staat aan, dus ook geen tijden.
    for (var day = 1; day <= 7; day++) {
      expect(find.byKey(ValueKey('signup-slot-$day')), findsNothing);
    }
    expect(find.text('19:30'), findsNothing);
    expect(find.text('Kies minstens één dag.'), findsOneWidget);
    DoorBoardButton button() => tester.widget<DoorBoardButton>(
      find.byKey(const Key('signup-trainings-continue')),
    );
    expect(button().onPressed, isNull);
    await tester.tap(
      find.byKey(const Key('signup-trainings-continue')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(http.requestsTo(_submit), isEmpty);

    // Woensdag kiezen: de tijd staat er meteen, de knop gaat aan.
    await _tap(tester, find.byKey(const ValueKey('signup-day-3')));
    expect(find.byKey(const ValueKey('signup-slot-3')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('signup-start-3')),
        matching: find.text('19:30'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('signup-end-3')),
        matching: find.text('21:00'),
      ),
      findsOneWidget,
    );
    expect(find.text('Kies minstens één dag.'), findsNothing);
    expect(button().onPressed, isNotNull);

    // Weer uit: de hint terug en de knop weer uit.
    await _tap(tester, find.byKey(const ValueKey('signup-day-3')));
    expect(find.text('Kies minstens één dag.'), findsOneWidget);
    expect(button().onPressed, isNull);

    await _tap(tester, find.byKey(const ValueKey('signup-day-3')));
    await _tap(tester, find.byKey(const Key('signup-trainings-continue')));
    await pumpUntilFound(tester, find.byKey(const ValueKey('signup-code')));
    expect((http.requestsTo(_submit).single.body! as Map)['trainings'], [
      {'weekday': 3, 'starts_at': '19:30', 'ends_at': '21:00', 'venue': null},
    ]);
  });

  testWidgets('429 bij versturen: eigen melding, blijft op de stap', (
    tester,
  ) async {
    await _open(
      tester,
      AppRoutes.signupLink(sport: 'hockey'),
      until: find.byKey(const Key('signup-club-search')),
      setup: (http) => http
        ..on(_options, 200, SignupFixtures.options(sport: 'hockey'))
        ..on(_submit, 429, SignupFixtures.throttled()),
    );

    await _hockeyToTrainings(tester);
    await _tap(tester, find.byKey(const Key('signup-trainings-continue')));

    expect(
      find.text(
        'Je hebt het al een paar keer geprobeerd. Wacht even en probeer het '
        'dan opnieuw.',
      ),
      findsOneWidget,
    );
    expect(find.text('Wanneer trainen jullie?'), findsOneWidget);
  });

  testWidgets('terug-knop: subscherm dicht, stappen terug, sluiten op de '
      'eerste', (tester) async {
    final (container, _) = await _open(
      tester,
      AppRoutes.signup,
      until: find.text('Voor welk team ben jij trainer?'),
      setup: (http) => http..on(_options, 200, SignupFixtures.options()),
    );

    await _tap(tester, find.byKey(const ValueKey('signup-sport-hockey')));
    await _tap(tester, find.byKey(const Key('signup-club-not-listed')));
    expect(find.text('Hoe heet je club?'), findsOneWidget);
    // Terug zonder naam: geen ingetikte club, weer het zoekveld.
    await _tap(tester, find.byKey(const Key('signup-back')));
    expect(find.byKey(const Key('signup-club-search')), findsOneWidget);
    expect(find.byKey(const Key('signup-club-manual-panel')), findsNothing);

    await _tap(tester, find.byKey(const Key('signup-club-not-listed')));
    await _type(tester, const Key('signup-club-name'), 'HC Proef');
    // Terug met een naam: de club blijft staan, tik erop om aan te passen.
    await _tap(tester, find.byKey(const Key('signup-back')));
    expect(find.byKey(const Key('signup-club-manual-panel')), findsOneWidget);
    await _tap(tester, find.byKey(const Key('signup-club-manual-panel')));
    expect(find.text('Hoe heet je club?'), findsOneWidget);
    expect(
      _field(tester, const Key('signup-club-name')).controller!.text,
      'HC Proef',
    );
    await _tap(tester, find.byKey(const Key('signup-club-done')));

    await _tap(tester, find.byKey(const Key('signup-close')));
    expect(_location(container), AppRoutes.login);
  });

  testWidgets('andere sport → aanvraag → "We hebben het"', (tester) async {
    final (_, http) = await _open(
      tester,
      AppRoutes.signup,
      until: find.text('Voor welk team ben jij trainer?'),
      setup: (http) => http
        ..on(_options, 200, SignupFixtures.options())
        ..on(_other, 202, SignupFixtures.requested()),
    );

    await _tap(tester, find.byKey(const ValueKey('signup-sport-other')));
    expect(find.text('Welke sport doen jullie?'), findsOneWidget);
    expect(
      find.text(
        'Assistje doet voetbal, volleybal en hockey. Laat weten wat jullie '
        'spelen, dan weten wij waar de vraag zit.',
      ),
      findsOneWidget,
    );
    await _type(tester, const Key('signup-other-sport'), 'Handbal');
    await _type(tester, const Key('signup-other-club'), 'HV De Proefclub');
    await _type(tester, const Key('signup-other-name'), 'Sanne de Vries');
    await _type(tester, const Key('signup-other-email'), 'sanne@example.com');
    await _tap(tester, find.byKey(const Key('signup-other-submit')));

    await pumpUntilFound(
      tester,
      find.byKey(const ValueKey('signup-requested')),
    );
    expect(find.text('We hebben het'), findsOneWidget);
    expect(
      find.textContaining('Handbal zit nog niet in Assistje'),
      findsOneWidget,
    );
    expect(http.requestsTo(_other).single.body, {
      'sport': 'Handbal',
      'club_name': 'HV De Proefclub',
      'name': 'Sanne de Vries',
      'email': 'sanne@example.com',
    });
  });

  testWidgets('andere sport: 422 per veld', (tester) async {
    await _open(
      tester,
      AppRoutes.signup,
      until: find.text('Voor welk team ben jij trainer?'),
      setup: (http) => http
        ..on(_options, 200, SignupFixtures.options())
        ..on(
          _other,
          422,
          SignupFixtures.validation({
            'club_name': ['Deze clubnaam kunnen we niet gebruiken.'],
          }),
        ),
    );

    await _tap(tester, find.byKey(const ValueKey('signup-sport-other')));
    await _type(tester, const Key('signup-other-sport'), 'Handbal');
    await _type(tester, const Key('signup-other-club'), '???');
    await _type(tester, const Key('signup-other-name'), 'Sanne');
    await _type(tester, const Key('signup-other-email'), 'sanne@example.com');
    await _tap(tester, find.byKey(const Key('signup-other-submit')));

    expect(
      find.text('Deze clubnaam kunnen we niet gebruiken.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('signup-requested')), findsNothing);
    // Het foute veld krijgt focus; typen haalt de fout weg.
    expect(_focused(tester, const Key('signup-other-club')), isTrue);
    await _type(tester, const Key('signup-other-club'), 'HV Proef');
    expect(find.text('Deze clubnaam kunnen we niet gebruiken.'), findsNothing);
  });

  testWidgets('andere sport: native velden (focus, Volgende/Gereed, '
      'toetsenbord en autofill)', (tester) async {
    final (_, http) = await _open(
      tester,
      AppRoutes.signup,
      until: find.text('Voor welk team ben jij trainer?'),
      setup: (http) => http
        ..on(_options, 200, SignupFixtures.options())
        ..on(_other, 202, SignupFixtures.requested()),
    );
    await _tap(tester, find.byKey(const ValueKey('signup-sport-other')));

    // Het eerste veld heeft focus.
    expect(_focused(tester, const Key('signup-other-sport')), isTrue);
    final sport = _field(tester, const Key('signup-other-sport'));
    expect(sport.textInputAction, TextInputAction.next);
    expect(sport.keyboardType, TextInputType.text);
    expect(sport.textCapitalization, TextCapitalization.sentences);
    expect(sport.autofocus, isFalse);

    final club = _field(tester, const Key('signup-other-club'));
    expect(club.textInputAction, TextInputAction.next);
    expect(club.textCapitalization, TextCapitalization.words);
    expect(club.autocorrect, isFalse);
    expect(club.autofillHints, isNull);

    final name = _field(tester, const Key('signup-other-name'));
    expect(name.keyboardType, TextInputType.name);
    expect(name.autofillHints, [AutofillHints.name]);
    expect(name.textInputAction, TextInputAction.next);
    expect(name.textCapitalization, TextCapitalization.words);

    final email = _field(tester, const Key('signup-other-email'));
    expect(email.keyboardType, TextInputType.emailAddress);
    expect(email.autofillHints, [AutofillHints.email]);
    expect(email.textInputAction, TextInputAction.done);
    expect(email.autocorrect, isFalse);
    expect(email.enableSuggestions, isFalse);
    expect(email.textCapitalization, TextCapitalization.none);
    // Naam en adres horen bij elkaar voor autofill.
    expect(
      find.ancestor(
        of: find.byKey(const Key('signup-other-email')),
        matching: find.byType(AutofillGroup),
      ),
      findsOneWidget,
    );

    // Volgende gaat het rijtje af.
    await tester.enterText(
      find.byKey(const Key('signup-other-sport')),
      'Handbal',
    );
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(_focused(tester, const Key('signup-other-club')), isTrue);
    await tester.enterText(
      find.byKey(const Key('signup-other-club')),
      'HV De Proefclub',
    );
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(_focused(tester, const Key('signup-other-name')), isTrue);
    await tester.enterText(find.byKey(const Key('signup-other-name')), 'Sanne');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(_focused(tester, const Key('signup-other-email')), isTrue);

    // Gereed met een half adres: niets verstuurd, focus blijft.
    await tester.enterText(
      find.byKey(const Key('signup-other-email')),
      'sanne',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(http.requestsTo(_other), isEmpty);
    expect(_focused(tester, const Key('signup-other-email')), isTrue);

    // Gereed met alles ingevuld: verstuurt de aanvraag.
    await tester.enterText(
      find.byKey(const Key('signup-other-email')),
      'sanne@example.com',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpUntilFound(
      tester,
      find.byKey(const ValueKey('signup-requested')),
    );
    expect(http.requestsTo(_other), hasLength(1));
  });

  testWidgets('andere sport: naast tikken sluit het toetsenbord, terug houdt '
      'de invoer', (tester) async {
    await _open(
      tester,
      AppRoutes.signup,
      until: find.text('Voor welk team ben jij trainer?'),
      setup: (http) => http..on(_options, 200, SignupFixtures.options()),
    );
    await _tap(tester, find.byKey(const ValueKey('signup-sport-other')));
    await _type(tester, const Key('signup-other-sport'), 'Handbal');
    await _type(tester, const Key('signup-other-club'), 'HV De Proefclub');
    expect(tester.testTextInput.hasAnyClients, isTrue);

    // Naast een veld tikken (op de kop): toetsenbord dicht.
    await tester.tap(find.text('Welke sport doen jullie?'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.hasAnyClients, isFalse);

    // Android-terug: weer stap 1.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('signup-other')), findsNothing);
    expect(find.text('Voor welk team ben jij trainer?'), findsOneWidget);

    // Weer "Andere sport": de invoer staat er nog, focus op het eerste
    // lege veld.
    await _tap(tester, find.byKey(const ValueKey('signup-sport-other')));
    expect(
      _field(tester, const Key('signup-other-sport')).controller!.text,
      'Handbal',
    );
    expect(
      _field(tester, const Key('signup-other-club')).controller!.text,
      'HV De Proefclub',
    );
    expect(_focused(tester, const Key('signup-other-name')), isTrue);
  });

  testWidgets('andere sport: geen verbinding laat de invoer staan, opnieuw '
      'lukt', (tester) async {
    final (_, http) = await _open(
      tester,
      AppRoutes.signup,
      until: find.text('Voor welk team ben jij trainer?'),
      setup: (http) {
        http
          ..on(_options, 200, SignupFixtures.options())
          ..routes[_other] = (request) => throw DioException.connectionError(
            requestOptions: request.options,
            reason: 'offline',
          );
      },
    );
    await _tap(tester, find.byKey(const ValueKey('signup-sport-other')));
    await _type(tester, const Key('signup-other-sport'), 'Handbal');
    await _type(tester, const Key('signup-other-club'), 'HV De Proefclub');
    await _type(tester, const Key('signup-other-name'), 'Sanne');
    await _type(tester, const Key('signup-other-email'), 'sanne@example.com');
    await _tap(tester, find.byKey(const Key('signup-other-submit')));

    expect(
      find.text(
        'Geen verbinding. Controleer je internet en probeer het opnieuw.',
      ),
      findsOneWidget,
    );
    expect(find.text('Opnieuw'), findsOneWidget);
    expect(find.textContaining('offline'), findsNothing);
    expect(find.textContaining('Exception'), findsNothing);
    expect(
      _field(tester, const Key('signup-other-email')).controller!.text,
      'sanne@example.com',
    );

    http.on(_other, 202, SignupFixtures.requested());
    await _tap(tester, find.byKey(const Key('signup-other-submit')));
    await pumpUntilFound(
      tester,
      find.byKey(const ValueKey('signup-requested')),
    );
  });

  testWidgets('laadfout → opnieuw', (tester) async {
    late FakeHttpAdapter api;
    await _open(
      tester,
      AppRoutes.signup,
      until: find.byKey(const ValueKey('signup-load-error')),
      setup: (http) {
        api = http..on(_options, 500, {'message': 'Server Error'});
      },
    );
    expect(find.text('Aanmelden lukt nu niet'), findsOneWidget);

    api.on(_options, 200, SignupFixtures.options());
    await _tap(tester, find.text('Opnieuw'));
    await pumpUntilFound(tester, find.text('Voor welk team ben jij trainer?'));
  });

  testWidgets('ingelogd zonder team: knop op het geen-teamscherm, na aanmelden '
      '"Naar de app" en /me opnieuw geladen', (tester) async {
    final (container, http) = await _start(
      tester,
      token: '12|abc',
      ready: find.byKey(const Key('no-team-signup')),
      setup: (http) => http
        ..on(_options, 200, SignupFixtures.options(sport: 'hockey'))
        ..on(_submit, 202, SignupFixtures.sent()),
    );
    expect(find.text('Team aanmelden'), findsOneWidget);
    await _tap(tester, find.byKey(const Key('no-team-signup')));
    await pumpUntilFound(tester, find.byKey(const Key('signup-club-search')));
    expect(_location(container), AppRoutes.signup);

    await _hockeyToTrainings(tester);

    final meCalls = http.requestsTo('GET /me').length;
    await _tap(tester, find.byKey(const Key('signup-trainings-continue')));
    await pumpUntilFound(tester, find.byKey(const ValueKey('signup-sent')));
    expect(find.byKey(const Key('signup-code-login')), findsNothing);
    expect(find.byKey(const Key('signup-to-app')), findsOneWidget);
    expect(http.requestsTo('GET /me').length, greaterThan(meCalls));
    expect(container.read(currentMembershipProvider), isNull);
  });

  group('ingelogd een tweede team (B-017)', () {
    Future<(ProviderContainer, FakeHttpAdapter)> submit(
      WidgetTester tester, {
      required bool mine,
    }) async {
      final (container, http) = await _start(
        tester,
        token: '12|abc',
        teams: [ApiFixtures.vogelsMembership()],
        ready: find.byKey(const Key('glass-tab-bar')),
        setup: (http) => http
          ..on(_options, 200, SignupFixtures.options(sport: 'hockey'))
          ..on('GET /teams/3/agenda', 200, ApiFixtures.emptyAgendaResponse())
          ..on('GET /teams/31/agenda', 200, ApiFixtures.emptyAgendaResponse())
          ..on(_submit, 202, SignupFixtures.sent()),
      );
      container.read(routerProvider).go(AppRoutes.signup);
      await pumpUntilFound(tester, find.byKey(const Key('signup-club-search')));
      await _hockeyToYou(tester);

      // Name and address are prefilled, and the keyboard stays closed.
      String text(String key) => _field(tester, Key(key)).controller!.text;
      expect(text('signup-name'), 'Sam de Vries');
      expect(text('signup-email'), 'sam@example.com');
      expect(_focused(tester, const Key('signup-name')), isFalse);
      await _agree(tester);
      await _tap(tester, find.byKey(const Key('signup-next')));
      await _tap(tester, find.byKey(const ValueKey('signup-day-2')));

      if (mine) {
        http.on(
          'GET /me',
          200,
          ApiFixtures.meResponse(
            teams: [ApiFixtures.vogelsMembership(), _newTeamMembership()],
          ),
        );
      }
      await tester.tap(find.byKey(const Key('signup-trainings-continue')));
      return (container, http);
    }

    testWidgets('naam en e-mail ingevuld, daarna opent het nieuwe team', (
      tester,
    ) async {
      final (container, http) = await submit(tester, mine: true);
      await pumpUntil(
        tester,
        () => container.read(currentMembershipProvider)?.team.id == 31,
      );
      await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));
      expect(find.byKey(const ValueKey('signup-sent')), findsNothing);
      expect(_location(container), isNot(AppRoutes.signup));
      expect(
        http.requestsTo(_submit).single.body,
        allOf(
          containsPair('name', 'Sam de Vries'),
          containsPair('email', 'sam@example.com'),
        ),
      );
    });

    testWidgets('hoort het team bij een ander account, dan "staat klaar" en '
        'blijf je in je eigen team', (tester) async {
      final (container, _) = await submit(tester, mine: false);
      await pumpUntilFound(tester, find.byKey(const ValueKey('signup-sent')));
      expect(container.read(currentMembershipProvider)?.team.id, 3);
    });
  });
}
