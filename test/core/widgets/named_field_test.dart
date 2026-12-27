import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/settings/presentation/widgets/settings_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/field_names.dart';

void main() {
  final field = find.byType(EditableText);

  Future<TextEditingController> pump(
    WidgetTester tester,
    Widget Function(TextEditingController) build,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(null),
        home: Scaffold(body: build(controller)),
      ),
    );
    return controller;
  }

  testWidgets('het veld zegt zijn naam, ook als het gevuld is, en de losse '
      'tekst erboven niet nog een keer', (tester) async {
    final controller = await pump(
      tester,
      (c) => SettingsFieldLabel(
        'Naam',
        field: TextField(
          controller: c,
          decoration: const InputDecoration(hintText: 'Bijv. Sam'),
        ),
      ),
    );
    expect(tester.getSemantics(field).label, 'Naam\nBijv. Sam');
    expect(find.text('NAAM'), findsOneWidget);
    expect(find.semantics.byLabel('NAAM'), findsNothing);

    controller.text = 'Nina';
    await tester.pumpAndSettle();
    expect(tester.getSemantics(field).label, 'Naam');
    expect(tester.getSemantics(field).value, 'Nina');
    await expectNamedFields(tester);
  });

  testWidgets('een fout blijft te horen', (tester) async {
    await pump(
      tester,
      (c) => SettingsFieldLabel(
        'Naam',
        field: TextField(
          controller: c,
          decoration: const InputDecoration(errorText: 'Vul een naam in.'),
        ),
      ),
    );
    expect(tester.getSemantics(field).label, 'Naam');
    expect(find.semantics.byLabel('Vul een naam in.'), findsOne);
  });

  testWidgets('zonder tekst erboven: de hint is de naam, nooit twee keer', (
    tester,
  ) async {
    final controller = await pump(
      tester,
      (c) => HintNamedField(
        name: 'E-mailadres',
        controller: c,
        field: TextField(
          controller: c,
          decoration: const InputDecoration(hintText: 'E-mailadres'),
        ),
      ),
    );
    expect(tester.getSemantics(field).label, 'E-mailadres');
    controller.text = 'a@b.nl';
    await tester.pumpAndSettle();
    expect(tester.getSemantics(field).label, 'E-mailadres');
  });

  testWidgets('een keuzeveld zegt zijn naam en de keuze', (tester) async {
    await pump(
      tester,
      (_) => SettingsFieldLabel(
        'Positie',
        field: AppSelectField<int>(
          value: 1,
          options: const [AppSelectOption(value: 1, label: 'Keeper')],
          onChanged: (_) {},
        ),
      ),
    );
    final node = tester.getSemantics(find.text('Keeper'));
    expect(node.label, 'Positie\nKeeper');
    expect(node.flagsCollection.isButton, isTrue);
  });
}
