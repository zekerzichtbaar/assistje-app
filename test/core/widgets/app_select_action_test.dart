import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_harness.dart';

Future<void> _pump(
  WidgetTester tester,
  TargetPlatform platform,
  Widget Function(BuildContext context) child,
) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light(testTeamHex).copyWith(platform: platform),
    locale: const Locale('nl'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(body: Builder(builder: child)),
  ),
);

Widget _field(String? value, ValueChanged<String?> onChanged) =>
    AppSelectField<String?>(
      key: const ValueKey('field'),
      value: value,
      hint: 'Kies',
      options: const [
        AppSelectOption(value: null, label: 'Geen'),
        AppSelectOption(value: 'K', label: 'Keeper'),
        AppSelectOption(value: 'V', label: 'Verdediger'),
      ],
      onChanged: onChanged,
    );

void main() {
  testWidgets('AppSelectField: op iOS een wieltje met Gereed', (tester) async {
    String? chosen = 'K';
    await _pump(
      tester,
      TargetPlatform.iOS,
      (_) => _field('K', (v) => chosen = v),
    );
    expect(find.text('Keeper'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('field')));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoPicker), findsOneWidget);

    await tester.drag(find.byType(CupertinoPicker), const Offset(0, -40));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('picker-done')));
    await tester.pumpAndSettle();
    expect(chosen, 'V');
  });

  testWidgets('AppSelectField: elders een lijst; "Geen" kan', (tester) async {
    String? chosen = 'K';
    await _pump(
      tester,
      TargetPlatform.android,
      (_) => _field('K', (v) => chosen = v),
    );
    await tester.tap(find.byKey(const ValueKey('field')));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoPicker), findsNothing);
    await tester.tap(find.text('Geen').last);
    await tester.pumpAndSettle();
    expect(chosen, isNull);
  });

  testWidgets(
    'showAppActionSheet: op elk toestel dezelfde lijst; ernaast tikken sluit',
    (tester) async {
      String? result = 'nog niets';
      await _pump(
        tester,
        TargetPlatform.iOS,
        (context) => TextButton(
          onPressed: () async => result = await showAppActionSheet<String>(
            context: context,
            title: 'Periode 2',
            actions: const [
              AppAction(value: 'edit', label: 'Bewerken'),
              AppAction(
                value: 'delete',
                label: 'Verwijderen',
                destructive: true,
              ),
            ],
          ),
          child: const Text('open'),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(SheetActionTile), findsNWidgets(2));
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(result, isNull);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Verwijderen'));
      await tester.pumpAndSettle();
      expect(result, 'delete');
    },
  );
}
