import 'package:assistje/features/agenda/presentation/widgets/agenda_b4.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/shell.dart';

// Een beslist gelijkspel: "n.v." of "4–3 n.s." achter de uitslag
// (`live.result_suffix`), zoals de agenda in de PWA.

Map<String, dynamic> _decided(int id, String? suffix) {
  final event = ApiFixtures.agendaEvent(id: id, year: 2025);
  return {
    ...event,
    'home_score': 2,
    'away_score': 2,
    'live': {
      ...event['live'] as Map<String, dynamic>,
      'ended_at': '2025-10-11T16:20:51+02:00',
      'result_suffix': suffix,
    },
  };
}

void main() {
  testWidgets('afgelopen uitslag met de toevoeging erachter', (tester) async {
    await pumpSignedIn(
      tester,
      teams: [ApiFixtures.membership()],
      agenda: ApiFixtures.agendaResponse(
        past: [_decided(300, '4–3 n.s.'), _decided(301, null)],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('VERLEDEN'));
    await tester.pumpAndSettle();

    B4MatchField field(int id) => tester.widget<B4MatchField>(
      find.descendant(
        of: find.byKey(ValueKey('e-$id')),
        matching: find.byType(B4MatchField),
      ),
    );
    // De uitslag op het veld, de toevoeging eronder.
    expect(field(300).score, (2, 2));
    expect(field(300).below, '4–3 n.s.');
    expect(find.text('4–3 N.S.'), findsOneWidget);
    expect(field(301).score, (2, 2));
    expect(field(301).below, isNull);
  });
}
