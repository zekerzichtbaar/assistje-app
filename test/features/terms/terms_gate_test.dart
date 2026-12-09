import 'package:assistje/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/pump.dart';
import '../../helpers/test_app.dart';

/// TermsGate: na inloggen eenmalig voorwaarden + privacyverklaring
/// accepteren, zolang `GET /me` `terms.accepted: false` zegt.
void main() {
  Future<TestBackend> launch(
    WidgetTester tester,
    Map<String, dynamic>? terms,
  ) async {
    final backend = TestBackend(token: '12|abc');
    await backend.init();
    backend.http
      ..on('GET /me', 200, ApiFixtures.meResponse(terms: terms))
      ..on('GET /teams/3/agenda', 200, ApiFixtures.agendaResponse());
    final container = backend.container();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AssistjeApp(),
      ),
    );
    return backend;
  }

  testWidgets(
    'niet geaccepteerd: de deur ligt over de app; Akkoord stuurt de versie',
    (tester) async {
      final backend = await launch(tester, ApiFixtures.terms());
      await pumpUntilFound(tester, find.byKey(const Key('terms-gate')));
      expect(find.text('Voorwaarden en privacy'), findsOneWidget);

      backend.http
        ..on('POST /profile/terms', 200, {
          'data': ApiFixtures.terms(accepted: true),
        })
        ..on(
          'GET /me',
          200,
          ApiFixtures.meResponse(terms: ApiFixtures.terms(accepted: true)),
        );
      await tester.tap(find.byKey(const Key('terms-accept')));
      for (var i = 0; i < 50; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find.byKey(const Key('terms-gate')).evaluate().isEmpty) break;
      }
      expect(find.byKey(const Key('terms-gate')), findsNothing);

      final post = backend.http.requestsTo('POST /profile/terms').single;
      expect(post.body, {'version': '2026-12-09'});
    },
  );

  testWidgets('geaccepteerd, of een server zonder terms: geen deur', (
    tester,
  ) async {
    await launch(tester, ApiFixtures.terms(accepted: true));
    await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));
    expect(find.byKey(const Key('terms-gate')), findsNothing);
  });
}
