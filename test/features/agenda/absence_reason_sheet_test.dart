import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/agenda/data/models/agenda_models.dart';
import 'package:assistje/features/agenda/presentation/widgets/absence_reason_sheet.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

/// Opent de afmeld-sheet; de lijst krijgt wat hij teruggeeft.
Future<List<String?>> _open(
  WidgetTester tester, {
  bool dark = false,
  String? subtitle,
}) async {
  final results = <String?>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light('#006837'),
      darkTheme: AppTheme.dark('#006837'),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      locale: const Locale('nl'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async => results.add(
                await showAbsenceReasonSheet(
                  context,
                  status: AttendanceStatus.absent,
                  subtitle: subtitle,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return results;
}

BoxDecoration _face(WidgetTester tester, String reason) =>
    tester
            .widget<AnimatedContainer>(
              find.descendant(
                of: _key('reason-quick-$reason'),
                matching: _key('reason-chip-face'),
              ),
            )
            .decoration!
        as BoxDecoration;

void main() {
  setUpAll(() => initializeDateFormatting('nl'));

  group('bord Afmelden (licht)', () {
    testWidgets('Daan staat boven de sheet en valt half over de rand', (
      tester,
    ) async {
      await _open(tester, subtitle: 'Training · zaterdag 12 december · 20:00');

      expect(_key('reason-daan'), findsOneWidget);
      expect(find.text('Balen! Wat is er?'), findsOneWidget);
      final daan = find.byKey(const ValueKey('daan-bubble-daan'));
      final surface = _key('app-sheet-surface');
      // De voeten staan 14 achter de bovenrand van de sheet.
      expect(
        tester.getBottomLeft(daan).dy - tester.getTopLeft(surface).dy,
        moreOrLessEquals(AppSheet.aboveOverlap),
      );
      // Rechts, 22 van de kant.
      expect(
        tester.getTopRight(surface).dx - tester.getTopRight(daan).dx,
        moreOrLessEquals(22),
      );
      // En de sheet ligt eroverheen (later getekend).
      expect(tester.getSize(daan).height, 104);

      // De grote titel met soort · dag · tijd eronder, in hoofdletters.
      final title = tester.widget<Text>(_key('reason-title'));
      expect(title.data, 'Waarom ben je er niet?');
      expect(title.style!.fontFamily, 'ArchivoBlack');
      expect(title.style!.fontSize, 26);
      expect(
        tester.widget<Text>(_key('reason-subtitle')).data,
        'TRAINING · ZATERDAG 12 DECEMBER · 20:00',
      );
    });

    testWidgets('sheet als sticker: inkrand zonder onderkant, ronding 28', (
      tester,
    ) async {
      await _open(tester);
      final surface =
          tester.widget<DecoratedBox>(_key('app-sheet-surface')).decoration
              as BoxDecoration;
      expect(surface.color, Colors.white);
      expect(surface.boxShadow, isNull);
      final border = surface.border! as Border;
      expect(border.top.color, AssistjeDesign.ink);
      expect(border.top.width, AssistjeDesign.stickerBorder);
      expect(border.bottom, BorderSide.none);
      expect(
        surface.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(28)),
      );
      // De greep: een zwart staafje van 46×6.
      expect(
        tester.getSize(
          find.descendant(
            of: _key('app-sheet-grabber'),
            matching: find.byType(DecoratedBox),
          ),
        ),
        const Size(46, 6),
      );
    });

    testWidgets('een reden kiezen kleurt hem roze met schaduw; '
        'Afmelden verstuurt hem', (tester) async {
      final results = await _open(tester);

      // Zonder reden doet Afmelden niets.
      await tester.tap(_key('reason-submit'));
      await tester.pumpAndSettle();
      expect(results, isEmpty);

      // Vier redenen in twee kolommen van 56 hoog, met een eigen tekening.
      for (final reason in ['Blessure', 'Werk', 'Ziek', 'Vakantie']) {
        expect(tester.getSize(_key('reason-quick-$reason')).height, 56);
      }
      expect(
        tester.getTopLeft(_key('reason-quick-Werk')).dy,
        tester.getTopLeft(_key('reason-quick-Blessure')).dy,
      );
      expect(
        find.descendant(
          of: _key('reason-quick-Ziek'),
          matching: find.byWidgetPredicate(
            (w) => w is Glyph && w.name == GlyphName.thermometer,
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(_key('reason-quick-Blessure'));
      await tester.pumpAndSettle();
      expect(results, isEmpty, reason: 'kiezen verstuurt nog niets');
      expect(_face(tester, 'Blessure').color, AssistjeDesign.chosenAbsent);
      expect(_face(tester, 'Blessure').boxShadow, [
        const BoxShadow(color: AssistjeDesign.ink, offset: Offset(3, 3)),
      ]);
      expect(_face(tester, 'Werk').color, Colors.white);
      expect(_face(tester, 'Werk').boxShadow, isEmpty);
      expect(
        tester.getSemantics(_key('reason-quick-Blessure')),
        isSemantics(isButton: true, isSelected: true),
      );

      // Nog een tik laat los; een andere kiezen wisselt.
      await tester.tap(_key('reason-quick-Blessure'));
      await tester.pumpAndSettle();
      expect(_face(tester, 'Blessure').color, Colors.white);
      await tester.tap(_key('reason-quick-Ziek'));
      await tester.pumpAndSettle();

      await tester.tap(_key('reason-submit'));
      await tester.pumpAndSettle();
      expect(results, ['Ziek']);
    });

    testWidgets('zelf typen haalt de keuze weg, kiezen wist de tekst', (
      tester,
    ) async {
      final results = await _open(tester);

      await tester.tap(_key('reason-quick-Werk'));
      await tester.pump();
      await tester.enterText(_key('reason-input'), 'Bruiloft');
      await tester.pump();
      expect(_face(tester, 'Werk').color, Colors.white);

      await tester.tap(_key('reason-quick-Vakantie'));
      await tester.pump();
      expect(
        tester.widget<TextField>(_key('reason-input')).controller!.text,
        isEmpty,
      );

      await tester.enterText(_key('reason-input'), 'Bruiloft');
      await tester.pump();
      await tester.tap(_key('reason-submit'));
      await tester.pumpAndSettle();
      expect(results, ['Bruiloft']);
    });

    testWidgets('met het toetsenbord open wijkt Daan', (tester) async {
      await _open(tester);
      expect(_key('reason-daan'), findsOneWidget);

      tester.view.viewInsets = const FakeViewPadding(bottom: 900);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(_key('reason-daan'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('donker: geen Daan, de oude sheet', (tester) async {
    final results = await _open(tester, dark: true, subtitle: 'Training');

    expect(_key('reason-daan'), findsNothing);
    expect(find.text('Balen! Wat is er?'), findsNothing);
    // De titel staat klein in de kop, zonder regel eronder.
    expect(find.text('Waarom ben je er niet?'), findsOneWidget);
    expect(_key('reason-title'), findsNothing);
    expect(_key('reason-subtitle'), findsNothing);
    expect(_key('reason-chip-face'), findsNothing);

    // Ook in donker: kiezen, dan Afmelden.
    await tester.tap(_key('reason-quick-Ziek'));
    await tester.pumpAndSettle();
    expect(results, isEmpty);
    await tester.tap(_key('reason-submit'));
    await tester.pumpAndSettle();
    expect(results, ['Ziek']);
  });

  testWidgets('regel onder de titel: soort · dag · tijd', (tester) async {
    late AppLocalizations l10n;
    await tester.pumpWidget(
      Localizations(
        locale: const Locale('nl'),
        delegates: AppLocalizations.localizationsDelegates,
        child: Builder(
          builder: (context) {
            l10n = AppLocalizations.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(
      absenceReasonSubtitle(
        l10n,
        type: EventType.training,
        startsAt: DateTime(2026, 12, 12, 20),
      ),
      'Training · zaterdag 12 december · 20:00',
    );
    expect(
      absenceReasonSubtitle(
        l10n,
        type: EventType.match,
        competition: 'cup',
        startsAt: DateTime(2026, 12, 13, 14, 30),
      ),
      startsWith('${l10n.competitionCup} · zondag 13 december · 14:30'),
    );
  });
}
