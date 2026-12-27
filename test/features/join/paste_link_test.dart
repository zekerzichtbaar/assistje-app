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
import 'join_fixtures.dart';

// Je teamlink of uitnodiging zelf plakken (B-032), ook als je al een account
// maar nog geen team hebt (B-033).

final Finder _field = find.byKey(const Key('paste-link'));
final Finder _submit = find.byKey(const Key('paste-link-submit'));
final Finder _error = find.textContaining('Hier zit geen teamlink in.');

/// Zo lang als de codes van de server.
final String _fullToken = 'Ab3x' * 12;

Future<ProviderContainer> _open(WidgetTester tester, {String? token}) async {
  final backend = TestBackend(token: token);
  await backend.init();
  backend.http
    ..on('GET /me', 200, ApiFixtures.meResponse(teams: []))
    ..on('POST /auth/request', 202, ApiFixtures.requestResponse())
    ..on('GET ${JoinFixtures.joinPath}', 200, JoinFixtures.link());
  final container = backend.container();
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  await pumpUntilFound(
    tester,
    find.text(token == null ? 'Log in bij je team' : 'Nog geen team'),
  );
  return container;
}

String _path(ProviderContainer container) =>
    container.read(routerProvider).state.uri.path;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('inlogscherm: de app leest het klembord niet zelf; een hele link '
      'gaat vanzelf verder', (tester) async {
    var reads = 0;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') reads++;
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final container = await _open(tester);

    await _tap(tester, find.byKey(const Key('login-teamlink')));
    expect(_field, findsOneWidget);
    expect(reads, 0);

    // Het hele bericht uit de groepsapp, met tekst op de regel erna.
    await tester.enterText(
      _field,
      'Doe mee: https://vogels.assistje.nl/meedoen/$_fullToken\nTot zaterdag!',
    );
    await tester.pumpAndSettle();
    expect(_path(container), AppRoutes.joinLink(_fullToken));
  });

  testWidgets('een uitnodiging uit de mail kan ook', (tester) async {
    final container = await _open(tester);
    await _tap(tester, find.byKey(const Key('login-teamlink')));
    await tester.enterText(
      _field,
      'https://vogels.assistje.nl/register/invite/$_fullToken',
    );
    await tester.pumpAndSettle();
    expect(_path(container), AppRoutes.inviteLink(_fullToken));
  });

  testWidgets('geen link: gewone taal, de tekst blijft staan; een korte link '
      'erachter opent het meedoenscherm', (tester) async {
    final container = await _open(tester);
    await _tap(tester, find.byKey(const Key('login-teamlink')));
    await tester.enterText(_field, 'Zaterdag om tien uur');
    await tester.pumpAndSettle();
    expect(_error, findsNothing);
    await _tap(tester, _submit);
    expect(_error, findsOneWidget);
    expect(find.text('Zaterdag om tien uur'), findsOneWidget);

    // Een afgekapte link gaat niet vanzelf, wel met de knop (B-030).
    await tester.enterText(
      _field,
      'Zaterdag om tien uur https://assistje.nl/meedoen/${JoinFixtures.token}',
    );
    await tester.pumpAndSettle();
    expect(_error, findsNothing);
    expect(_field, findsOneWidget);
    await _tap(tester, _submit);
    expect(_path(container), AppRoutes.joinLink(JoinFixtures.token));
  });

  testWidgets('codescherm: ook hier plakken, en terug staat alles er nog', (
    tester,
  ) async {
    await _open(tester);
    await tester.enterText(
      find.byKey(const Key('login-email')),
      'sam@example.com',
    );
    await tester.tap(find.text('Stuur mij een code'));
    await pumpUntilFound(tester, find.text('Vul je code in'));
    await _tap(tester, find.byKey(const Key('login-code-help')));
    await _tap(tester, find.byKey(const Key('login-code-teamlink')));
    expect(_field, findsOneWidget);

    await _tap(tester, find.byKey(const Key('paste-link-back')));
    expect(find.textContaining('sam@example.com'), findsOneWidget);
    expect(find.byKey(const Key('login-code-teamlink')), findsOneWidget);
  });

  testWidgets('nog geen team: je teamlink kun je hier kwijt (B-033)', (
    tester,
  ) async {
    final container = await _open(tester, token: '12|abc');
    await _tap(tester, find.byKey(const Key('no-team-teamlink')));
    expect(_field, findsOneWidget);

    await _tap(tester, find.byKey(const Key('paste-link-back')));
    expect(find.text('Nog geen team'), findsOneWidget);

    await _tap(tester, find.byKey(const Key('no-team-teamlink')));
    await tester.enterText(
      _field,
      'https://assistje.nl/meedoen/${JoinFixtures.token}',
    );
    await _tap(tester, _submit);
    expect(_path(container), AppRoutes.joinLink(JoinFixtures.token));
    expect(find.text('Tik je naam aan'), findsOneWidget);
  });
}
