import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/shell.dart';

const _team = Key('shell-team');
const _home = Key('shell-home');

const _longName = 'Zwaluwen JO13-1 zaterdagochtend met een lange naam';

void main() {
  final vogels = ApiFixtures.membership();
  final zwaluwen = ApiFixtures.membership(
    teamId: 9,
    name: _longName,
    role: 'trainer',
    features: {'stats': true},
    hasPoule: true,
  );

  testWidgets('één team: het logo, geen teamknop', (tester) async {
    await pumpSignedIn(tester, teams: [vogels]);
    await tester.pumpAndSettle();

    expect(find.byKey(_home), findsOneWidget);
    expect(find.byKey(_team), findsNothing);
  });

  testWidgets('twee teams: logo met teamnaam linksboven, met volledig label', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpSignedIn(tester, teams: [vogels, zwaluwen]);
    await tester.pumpAndSettle();

    expect(find.byKey(_home), findsNothing);
    expect(find.byKey(_team), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(_team), matching: find.text('Vogels 3')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Vogels 3, wissel van team'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('lange naam: afgekapt, maar helemaal voorgelezen', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpSignedIn(tester, teams: [zwaluwen, vogels]);
    await tester.pumpAndSettle();

    final name = tester.widget<Text>(find.byKey(const Key('shell-team-name')));
    expect(name.overflow, TextOverflow.ellipsis);
    expect(name.maxLines, 1);
    // Hoogstens de helft van de balk.
    final width = tester.getSize(find.byKey(_team)).width;
    expect(width, lessThanOrEqualTo((600 - 36) / 2 + 0.5));
    expect(
      find.bySemanticsLabel('$_longName, wissel van team'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('tik opent de teams; kiezen wisselt van team', (tester) async {
    final (container, backend) = await pumpSignedIn(
      tester,
      teams: [vogels, zwaluwen],
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(_team));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('team-sheet')), findsOneWidget);
    expect(find.text('Wissel van team'), findsOneWidget);
    expect(find.byKey(const ValueKey('team-sheet-3')), findsOneWidget);
    expect(find.byKey(const ValueKey('team-sheet-9')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('team-sheet-9')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('team-sheet')), findsNothing);
    expect(container.read(currentMembershipProvider)?.team.id, 9);
    expect(backend.prefs.getInt('current_team_id'), 9);
    expect(container.read(routerProvider).state.uri.path, '/agenda');
    expect(
      find.descendant(of: find.byKey(_team), matching: find.text(_longName)),
      findsOneWidget,
    );
  });

  testWidgets('het huidige team kiezen sluit alleen de sheet', (tester) async {
    final (container, _) = await pumpSignedIn(
      tester,
      teams: [vogels, zwaluwen],
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(_team));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('team-sheet-3')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('team-sheet')), findsNothing);
    expect(container.read(currentMembershipProvider)?.team.id, 3);
  });

  testWidgets('op een vervolgscherm: de terugknop, geen teamknop', (
    tester,
  ) async {
    final (container, _) = await pumpSignedIn(
      tester,
      teams: [vogels, zwaluwen],
    );
    await tester.pumpAndSettle();

    unawaited(container.read(routerProvider).push('/profile'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shell-back')), findsOneWidget);
    expect(find.byKey(_team), findsNothing);
  });
}
