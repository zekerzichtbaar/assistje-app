import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Text fields that do not say what they are for. The hint does not count: it
/// goes away once something is filled in, so every field gets a character
/// first. Also finds a name that is read twice: inside the field, or once more
/// as the loose (capital) text above it.
Future<String?> fieldsWithoutName(WidgetTester tester) async {
  // Not every EditableText: SelectableText is one too.
  final fields = find.byType(TextField);
  final found = <String>{};
  for (var i = 0; i < fields.evaluate().length; i++) {
    final key = tester.widget(fields.at(i)).key;
    final field = find.descendant(
      of: fields.at(i),
      matching: find.byType(EditableText),
    );
    final controller = tester.widget<EditableText>(field).controller;
    final before = controller.value;
    final emptyLines = tester.getSemantics(field).label.split('\n');
    if (emptyLines.toSet().length != emptyLines.length) {
      found.add('$key zegt twee keer hetzelfde: ${emptyLines.join(' / ')}');
    }
    if (before.text.isEmpty) {
      controller.text = '1';
      // The first frame starts fading out the hint, the second ends it.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }
    final name = tester.getSemantics(field).label.trim();
    if (name.isEmpty) found.add('$key heeft geen naam');
    final caps = name.toUpperCase();
    final loose = find.semantics
        .byLabel(caps)
        .evaluate()
        .where((node) => !node.flagsCollection.isHeader);
    if (caps != name && loose.isNotEmpty) {
      found.add('$key: "$caps" staat er ook nog los boven');
    }
    if (before.text.isEmpty) {
      controller.value = before;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }
  }
  return found.isEmpty ? null : 'Invulveld: ${found.join(' | ')}';
}

/// Every text field on screen says its name, once.
Future<void> expectNamedFields(WidgetTester tester) async {
  expect(find.byType(TextField), findsWidgets);
  expect(await fieldsWithoutName(tester), isNull);
}
