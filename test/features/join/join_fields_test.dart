import 'package:assistje/app.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/test_app.dart';
import 'join_fixtures.dart';

final _show = 'GET ${JoinFixtures.joinPath}';
final _join = 'POST ${JoinFixtures.joinPath}';

/// Uitgelogd naar de teamlink, tot de namenlijst er staat.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  void Function(FakeHttpAdapter http)? setup,
}) async {
  tester.view
    ..physicalSize = const Size(1800, 4200)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final backend = TestBackend();
  await backend.init();
  backend.http
    ..on('GET /me', 200, ApiFixtures.meResponse())
    ..on('GET /teams/3/agenda', 200, ApiFixtures.emptyAgendaResponse())
    ..on(_show, 200, JoinFixtures.link())
    ..on(_join, 202, JoinFixtures.confirmationSent());
  setup?.call(backend.http);
  final container = ProviderContainer(
    overrides: backend.overrides,
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  await pumpUntilFound(tester, find.byKey(const Key('login-email')));
  container.read(routerProvider).go(AppRoutes.joinLink(JoinFixtures.token));
  await pumpUntilFound(tester, find.byKey(const ValueKey('join-player-12')));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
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

String _text(WidgetTester tester, Key key) =>
    _field(tester, key).controller!.text;

/// Als toeschouwer "Oma Proef" naar het e-mailveld.
Future<void> _spectatorToEmail(WidgetTester tester) async {
  await _tap(tester, find.byKey(const Key('join-role-spectator')));
  await tester.enterText(find.byKey(const Key('join-name')), 'Oma Proef');
  await tester.pump();
  await _tap(tester, find.byKey(const Key('join-next')));
}

void main() {
  testWidgets('naamveld en e-mailveld: focus, toetsenbord, Volgende en '
      'Gereed', (tester) async {
    final (_, http) = await _open(tester);
    // Het eerste scherm heeft geen veld: geen toetsenbord.
    expect(
      FocusManager.instance.primaryFocus?.context?.widget,
      isNot(isA<EditableText>()),
    );

    await _tap(tester, find.byKey(const Key('join-not-listed')));
    expect(find.text('Hoe heet je?'), findsOneWidget);
    expect(
      find.text('Leuk dat je meedoet! Gebruik de naam die je team kent.'),
      findsOneWidget,
    );
    expect(_focused(tester, const Key('join-name')), isTrue);
    final name = _field(tester, const Key('join-name'));
    expect(name.keyboardType, TextInputType.name);
    expect(name.autofillHints, [AutofillHints.name]);
    expect(name.textInputAction, TextInputAction.next);
    expect(name.textCapitalization, TextCapitalization.words);

    // Volgende met een te korte naam: blijft staan.
    await tester.enterText(find.byKey(const Key('join-name')), 'S');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(find.text('Hoe heet je?'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('join-name')), 'Sam Proef');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(find.text('Hoe kom je er straks weer in?'), findsOneWidget);
    expect(
      find.text(
        'Top, Sam! Met je e-mailadres kom je ook op een ander toestel '
        'binnen. Een wachtwoord heb je niet nodig.',
      ),
      findsOneWidget,
    );
    expect(_focused(tester, const Key('join-email')), isTrue);
    final email = _field(tester, const Key('join-email'));
    expect(email.keyboardType, TextInputType.emailAddress);
    expect(email.autofillHints, [AutofillHints.email]);
    expect(email.textInputAction, TextInputAction.done);
    expect(email.autocorrect, isFalse);
    expect(email.enableSuggestions, isFalse);
    expect(email.textCapitalization, TextCapitalization.none);

    // Gereed verstuurt.
    await tester.enterText(
      find.byKey(const Key('join-email')),
      'sam@example.com',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(http.requestsTo(_join).single.body, {
      'role': 'player',
      'player_id': null,
      'claim_confirmed': false,
      'name': 'Sam Proef',
      'email': 'sam@example.com',
      'device_name': 'iPhone',
    });
    expect(find.byKey(const Key('join-sent-email')), findsOneWidget);
  });

  testWidgets('naast het veld tikken sluit het toetsenbord', (tester) async {
    await _open(tester);
    await _tap(tester, find.byKey(const Key('join-role-spectator')));
    expect(_focused(tester, const Key('join-name')), isTrue);

    await tester.tap(find.text('Hoe heet je?'));
    await tester.pumpAndSettle();
    expect(_focused(tester, const Key('join-name')), isFalse);
  });

  testWidgets('Android-terug: vorige stap met de invoer erin, op het eerste '
      'scherm sluiten', (tester) async {
    final (container, _) = await _open(tester);
    await _spectatorToEmail(tester);
    await tester.enterText(
      find.byKey(const Key('join-email')),
      'oma@example.com',
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Hoe heet je?'), findsOneWidget);
    expect(_text(tester, const Key('join-name')), 'Oma Proef');
    expect(_focused(tester, const Key('join-name')), isTrue);

    // Weer vooruit: het adres staat er nog.
    await _tap(tester, find.byKey(const Key('join-next')));
    expect(_text(tester, const Key('join-email')), 'oma@example.com');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Tik je naam aan'), findsOneWidget);

    // "Ben jij …?" terug = de lijst.
    await _tap(tester, find.byKey(const ValueKey('join-player-12')));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Tik je naam aan'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      container.read(routerProvider).state.uri.toString(),
      AppRoutes.login,
    );
  });

  testWidgets(
    'iOS: vegen vanaf de linkerrand is de vorige stap',
    (tester) async {
      await _open(tester);
      // Op het eerste scherm is er niets om naartoe terug te vegen.
      expect(find.byKey(const Key('join-edge-swipe')), findsNothing);
      await _tap(tester, find.byKey(const Key('join-not-listed')));
      await tester.enterText(find.byKey(const Key('join-name')), 'Sam');
      await tester.pump();

      await tester.dragFrom(const Offset(4, 700), const Offset(240, 0));
      await tester.pumpAndSettle();
      expect(find.text('Tik je naam aan'), findsOneWidget);

      await _tap(tester, find.byKey(const Key('join-not-listed')));
      expect(_text(tester, const Key('join-name')), 'Sam');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('422 op de naam: terug naar het naamveld, met focus', (
    tester,
  ) async {
    await _open(
      tester,
      setup: (http) => http.on(
        _join,
        422,
        JoinFixtures.validation('name', 'Deze naam is te kort.'),
      ),
    );
    await _spectatorToEmail(tester);
    await _tap(tester, find.byKey(const Key('join-skip')));

    expect(find.text('Hoe heet je?'), findsOneWidget);
    expect(find.text('Deze naam is te kort.'), findsOneWidget);
    expect(_focused(tester, const Key('join-name')), isTrue);
    expect(_text(tester, const Key('join-name')), 'Oma Proef');

    // Aanpassen haalt de fout weg.
    await tester.enterText(find.byKey(const Key('join-name')), 'Oma Proeft');
    await tester.pump();
    expect(find.text('Deze naam is te kort.'), findsNothing);
  });

  testWidgets('422 op het adres: blijft op de stap, het veld krijgt focus', (
    tester,
  ) async {
    await _open(
      tester,
      setup: (http) => http.on(
        _join,
        422,
        JoinFixtures.validation('email', 'Dit e-mailadres klopt niet.'),
      ),
    );
    await _spectatorToEmail(tester);
    await tester.enterText(
      find.byKey(const Key('join-email')),
      'oma@example.com',
    );
    await _tap(tester, find.byKey(const Key('join-submit')));
    expect(find.text('Dit e-mailadres klopt niet.'), findsOneWidget);
    expect(_focused(tester, const Key('join-email')), isTrue);
  });

  testWidgets('geen verbinding: invoer blijft staan, Daan zegt het, opnieuw '
      'lukt', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.routes[_join] = (request) =>
          throw DioException.connectionError(
            requestOptions: request.options,
            reason: 'offline',
          ),
    );
    await _spectatorToEmail(tester);
    await tester.enterText(
      find.byKey(const Key('join-email')),
      'oma@example.com',
    );
    await _tap(tester, find.byKey(const Key('join-submit')));

    expect(find.byKey(const Key('join-error')), findsOneWidget);
    expect(find.textContaining('offline'), findsNothing);
    expect(find.textContaining('Exception'), findsNothing);
    expect(_text(tester, const Key('join-email')), 'oma@example.com');

    http.on(_join, 202, JoinFixtures.confirmationSent());
    await _tap(tester, find.byKey(const Key('join-submit')));
    expect(find.byKey(const Key('join-sent-email')), findsOneWidget);
  });
}
