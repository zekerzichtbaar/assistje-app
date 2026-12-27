import 'package:assistje/app.dart';
import 'package:assistje/features/auth/presentation/widgets/door_board.dart';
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

  testWidgets('fills an iPad, like the other doors', (tester) async {
    tester.view.physicalSize = const Size(1024, 1366);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await launch(tester, ApiFixtures.terms());
    await pumpUntilFound(tester, find.byKey(const Key('terms-gate')));
    expect(tester.getSize(find.byKey(const Key('terms-gate'))).width, 1024);
  });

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

  testWidgets('slow server: everything stays busy until the app opens', (
    tester,
  ) async {
    final backend = await launch(tester, ApiFixtures.terms());
    await pumpUntilFound(tester, find.byKey(const Key('terms-gate')));
    backend.http
      ..delay = const Duration(seconds: 1)
      ..on('POST /profile/terms', 200, {
        'data': ApiFixtures.terms(accepted: true),
      })
      ..on(
        'GET /me',
        200,
        ApiFixtures.meResponse(terms: ApiFixtures.terms(accepted: true)),
      );
    await tester.tap(find.byKey(const Key('terms-accept')));

    // The answer is in, /me is still on its way.
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump(const Duration(milliseconds: 400));
    expect(backend.http.requestsTo('POST /profile/terms'), hasLength(1));
    expect(find.byKey(const Key('terms-gate')), findsOneWidget);
    expect(
      tester
          .widget<DoorBoardButton>(find.byKey(const Key('terms-accept')))
          .busy,
      isTrue,
    );
    expect(
      tester
          .widget<DoorBoardLink>(find.byKey(const Key('terms-open-privacy')))
          .onPressed,
      isNull,
    );

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('terms-gate')), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('a screen reader cannot reach the app under the door', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final backend = await launch(tester, ApiFixtures.terms());
    await pumpUntilFound(tester, find.byKey(const Key('terms-gate')));
    await pumpUntilFound(tester, find.byKey(const ValueKey('agenda-tabs')));
    await tester.pump(const Duration(seconds: 1));

    // Everything a screen reader finds is part of the door.
    final app = find.semantics.byPredicate(
      (node) => RegExp('Komend|Agenda|Stats|Meer').hasMatch(node.label),
    );
    expect(app, findsNothing);
    expect(find.semantics.byLabel('Voorwaarden en privacy'), findsOne);

    // After "Akkoord" the app is readable again.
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
    await tester.pump(const Duration(seconds: 1));
    expect(app, findsAtLeast(1));
    handle.dispose();
  });

  testWidgets('geaccepteerd, of een server zonder terms: geen deur', (
    tester,
  ) async {
    await launch(tester, ApiFixtures.terms(accepted: true));
    await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));
    expect(find.byKey(const Key('terms-gate')), findsNothing);
  });
}
