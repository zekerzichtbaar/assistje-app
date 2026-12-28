import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// De regels achter ⋯ in de bovenbalk van het live-scherm, in volgorde. Met
/// één regel staat die als eigen knop in de balk; dan alleen die. Sluit de
/// sheet weer.
Future<List<String>> liveMenu(WidgetTester tester) async {
  final pill = find.byKey(const Key('shell-actions'));
  if (pill.evaluate().isEmpty) return const [];
  final single = find.descendant(of: pill, matching: find.byType(KeyedSubtree));
  if (single.evaluate().isNotEmpty) {
    return [
      for (final e in single.evaluate())
        if (e.widget.key case ValueKey<String>(:final value)) value,
    ];
  }
  await tester.tap(pill);
  await tester.pumpAndSettle();
  final sheet = find.byKey(const ValueKey('shell-actions-sheet'));
  final keys = [
    for (final e
        in find
            .descendant(of: sheet, matching: find.byType(SheetActionTile))
            .evaluate())
      if (e.widget.key case ValueKey<String>(:final value)) value,
  ];
  Navigator.of(tester.element(sheet)).pop();
  await tester.pumpAndSettle();
  return keys;
}

/// Tikt [item] achter ⋯ (of de losse knop als het de enige regel is).
Future<void> liveMenuTap(WidgetTester tester, String item) async {
  final pill = find.byKey(const Key('shell-actions'));
  await tester.tap(pill);
  await tester.pumpAndSettle();
  final row = find.byKey(ValueKey(item));
  if (find.byKey(const ValueKey('shell-actions-sheet')).evaluate().isEmpty) {
    return;
  }
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
}
