import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'live_fixtures.dart';

// Live volgen in de nieuwe stijl (vogels3 `Pages/Player/EventDetail.tsx`,
// `Components/LiveReactions.tsx`): het veld als scorebord, en een tijdlijn
// zonder losse smiley of prullenbak waarin de hele regel een sheet opent.

Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  bool manager = false,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [LiveFixtures.membership(manager: manager)],
    design: AppDesign.next,
    setup: (http) {
      http.on(LiveFixtures.get, 200, LiveFixtures.response(canManage: manager));
      setup?.call(http);
    },
  );
  unawaited(container.read(routerProvider).push('/events/412/live'));
  await pumpUntilFound(tester, find.byKey(const ValueKey('live-screen')));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _close(WidgetTester tester, ProviderContainer container) async {
  container.read(routerProvider).pop();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('het veld als scorebord: twee tegels en de speeltijd erboven', (
    tester,
  ) async {
    final (container, _) = await _open(tester);

    expect(_key('match-field'), findsOneWidget);
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: _key('match-field-home'),
              matching: find.byType(Text),
            ),
          )
          .data,
      '1',
    );
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: _key('match-field-away'),
              matching: find.byType(Text),
            ),
          )
          .data,
      '0',
    );
    expect(_key('match-field-kickoff'), findsNothing);
    expect(tester.widget<Text>(_key('match-field-above')).data, "12'");
    // De tegenstander zonder logo: initialen.
    expect(
      find.descendant(
        of: _key('match-field-opponent'),
        matching: find.text('DB'),
      ),
      findsOneWidget,
    );
    expect(find.text('6 kijken mee'), findsOneWidget);

    await _close(tester, container);
  });

  testWidgets('doelpunt: "Assistje" in plaats van "Voorzet"', (tester) async {
    final (container, _) = await _open(tester);

    expect(
      find.descendant(
        of: _key('live-item-g1834'),
        matching: find.text('Assistje: Sem de Wit'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Voorzet'), findsNothing);

    await _close(tester, container);
  });

  testWidgets('speler: de regel opent de sheet, zonder Verwijderen', (
    tester,
  ) async {
    final (container, http) = await _open(
      tester,
      setup: (http) => http.on(LiveFixtures.post('reactions'), 200, {
        'data': {
          'reactions': {
            'c1840': [
              {'emoji': '👏', 'count': 1, 'mine': true},
            ],
          },
        },
      }),
    );

    // Geen losse icoontjes naast de regel.
    expect(_key('live-react-g1834'), findsNothing);
    expect(_key('live-delete-g1834'), findsNothing);

    await _tap(tester, _key('live-row-c1840'));
    expect(_key('live-item-sheet'), findsOneWidget);
    expect(
      tester.widget<Text>(_key('live-item-sheet-title')).data,
      "33' Sem de Wit",
    );
    expect(_key('live-emoji-👏'), findsOneWidget);
    expect(_key('live-item-delete'), findsNothing);

    await _tap(tester, _key('live-emoji-👏'));
    expect(_key('live-item-sheet'), findsNothing);
    expect(http.requestsTo(LiveFixtures.post('reactions')), hasLength(1));
    expect(find.text('👏 1'), findsOneWidget);

    await _close(tester, container);
  });

  testWidgets('een duimpje onder de regel telt direct', (tester) async {
    final (container, http) = await _open(
      tester,
      setup: (http) => http.on(LiveFixtures.post('reactions'), 200, {
        'data': {'reactions': <String, dynamic>{}},
      }),
    );

    await _tap(tester, _key('live-reaction-g1834-🔥'));
    // Geen sheet: het duimpje doet alleen zichzelf.
    expect(_key('live-item-sheet'), findsNothing);
    expect(http.requestsTo(LiveFixtures.post('reactions')), hasLength(1));

    await _close(tester, container);
  });

  testWidgets('trainer: Verwijderen in de sheet haalt de regel weg', (
    tester,
  ) async {
    final (container, http) = await _open(
      tester,
      manager: true,
      setup: (http) => http.on(
        'DELETE ${LiveFixtures.event}/cards/1840',
        200,
        LiveFixtures.response(canManage: true, cards: const []),
      ),
    );

    expect(_key('live-delete-c1840'), findsNothing);

    await _tap(tester, _key('live-row-c1840'));
    expect(_key('live-item-sheet'), findsOneWidget);
    expect(_key('live-item-delete'), findsOneWidget);

    await _tap(tester, _key('live-item-delete'));
    await _tap(tester, _key('live-confirm-ok'));
    expect(
      http.requestsTo('DELETE ${LiveFixtures.event}/cards/1840'),
      hasLength(1),
    );
    expect(_key('live-item-c1840'), findsNothing);

    await _close(tester, container);
  });
}
