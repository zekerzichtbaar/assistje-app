import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'fines_fixtures.dart';

// R11: in de Boetepot zegt jouw eigen rij je naam plus het label "Jij"
// (niet alleen de gele kleur), en alleen jouw rij.

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _open(WidgetTester tester, {required String myName}) async {
  final (container, _) = await pumpSignedIn(
    tester,
    teams: [
      ApiFixtures.membership(features: {'fines': true}),
    ],
    setup: (http) => http.on(
      'GET /teams/3/fines',
      200,
      FinesFixtures.overview({
        'rows': [
          {...FinesFixtures.rowSam(), 'name': myName, 'is_me': true},
          FinesFixtures.rowRonald(),
        ],
      }),
    ),
  );
  unawaited(container.read(routerProvider).push(AppRoutes.fines));
  await pumpUntilFound(tester, find.byKey(const ValueKey('fines-screen')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('jouw rij: je naam plus het label "Jij"; bij anderen niet', (
    tester,
  ) async {
    await _open(tester, myName: 'Sam de Vries');
    final mine = _key('fines-row-mine');
    await tester.ensureVisible(mine);
    await tester.pumpAndSettle();

    final you = find.byType(YouTag);
    expect(you, findsOneWidget);
    expect(find.descendant(of: mine, matching: you), findsOneWidget);
    expect(tester.widget<YouTag>(you).label, 'Jij');
    expect(
      find.descendant(of: mine, matching: find.text('Sam de Vries')),
      findsOneWidget,
    );
    // Rechts naast je naam.
    expect(
      tester.getCenter(you).dx,
      greaterThan(tester.getTopRight(find.text('Sam de Vries')).dx),
    );
    // Coach Ronald krijgt geen label.
    expect(
      find.descendant(of: _key('fines-row-u4'), matching: you),
      findsNothing,
    );
  });

  testWidgets('een lange naam: het label blijft heel', (tester) async {
    const long = 'Maximiliaan Alexander van Oldenbarnevelt-Wijnaendts';
    await _open(tester, myName: long);
    final mine = _key('fines-row-mine');
    await tester.ensureVisible(mine);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final row = tester.getRect(mine);
    final tag = tester.getRect(find.byType(YouTag));
    expect(tag.right, lessThan(row.right));
    // Het label staat in zijn geheel naast of onder de naam, nooit eroverheen.
    final name = tester.getRect(find.text(long));
    expect(tag.left >= name.right || tag.top >= name.bottom - 1, isTrue);
    expect(tester.getSize(find.byType(YouTag)).width, greaterThan(30));
  });
}
