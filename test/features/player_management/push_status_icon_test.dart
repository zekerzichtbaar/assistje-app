import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/features/player_management/data/models/player_management_models.dart';
import 'package:assistje/features/player_management/presentation/widgets/person_tiles.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

Future<void> _pump(
  WidgetTester tester,
  PushStatusIcon icon, {
  AppDesign design = AppDesign.next,
}) => tester.pumpWidget(
  MaterialApp(
    locale: const Locale('nl'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: AppTheme.light('#006837', design: design),
    home: Scaffold(body: Center(child: icon)),
  ),
);

void main() {
  testWidgets('nieuwe stijl: wie de native app mist krijgt een '
      'telefoontje-met-streep, ook met webpush', (tester) async {
    await _pump(
      tester,
      const PushStatusIcon(status: PushStatus.push, hasNativeApp: false),
    );
    expect(find.byKey(const ValueKey('pm-no-app')), findsOneWidget);
    expect(find.bySemanticsLabel('Nog geen app'), findsOneWidget);
  });

  testWidgets('nieuwe stijl: op de native app of zonder account niets', (
    tester,
  ) async {
    await _pump(
      tester,
      const PushStatusIcon(status: PushStatus.push, hasNativeApp: true),
    );
    expect(find.byKey(const ValueKey('pm-no-app')), findsNothing);
    expect(find.byType(Icon), findsNothing);

    await _pump(
      tester,
      const PushStatusIcon(status: PushStatus.na, hasNativeApp: false),
    );
    expect(find.byKey(const ValueKey('pm-no-app')), findsNothing);
  });

  testWidgets('nieuwe stijl, oudere server: alleen de uitzondering als '
      'icoontje', (tester) async {
    await _pump(tester, const PushStatusIcon(status: PushStatus.push));
    expect(find.byType(Icon), findsNothing);

    await _pump(tester, const PushStatusIcon(status: PushStatus.none));
    expect(find.byIcon(PhosphorIconsBold.bellSlash), findsOneWidget);
  });

  testWidgets('klassiek: het groene belletje blijft', (tester) async {
    await _pump(
      tester,
      const PushStatusIcon(status: PushStatus.push, hasNativeApp: false),
      design: AppDesign.classic,
    );
    expect(find.byIcon(PhosphorIconsFill.bell), findsOneWidget);
    expect(find.byKey(const ValueKey('pm-no-app')), findsNothing);
  });
}
