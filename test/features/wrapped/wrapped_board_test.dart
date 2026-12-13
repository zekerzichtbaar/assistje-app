import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/agenda/data/models/agenda_models.dart';
import 'package:assistje/features/wrapped/presentation/wrapped_agenda_card.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../team/board_test_helpers.dart';

// De Wrapped-kaart bovenaan de agenda in licht als sticker (rand 1,5,
// schaduw 4, ijs voor de winterstop, zon voor jouw seizoen). Donker blijft
// zoals het was. Het scherm zelf staat in `wrapped_screen_test.dart`.

Future<void> _pump(
  WidgetTester tester,
  AgendaWrapped card, {
  bool dark = false,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: dark ? AppTheme.dark('#006837') : AppTheme.light('#006837'),
        locale: const Locale('nl'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(18),
            child: WrappedAgendaCard(card: card, onOpen: () {}),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

BoxDecoration _face(WidgetTester tester) =>
    tester.widget<Container>(byKey('agenda-wrapped-face')).decoration!
        as BoxDecoration;

void main() {
  setUpAll(loadBoardFonts);

  group('agendakaart (licht)', () {
    testWidgets('jouw seizoen: zon, inkrand 1,5, schaduw 4, niets scheef', (
      tester,
    ) async {
      await _pump(tester, const AgendaWrapped(title: 'Jouw seizoen'));
      final face = _face(tester);
      expect(face.color, AssistjeDesign.sun);
      expectInkBorder(face.border);
      expectLift(face.boxShadow, 4);
      expect(
        tester
            .widgetList<Transform>(
              inside(byKey('agenda-wrapped-card'), find.byType(Transform)),
            )
            .where((t) => t.transform.storage[1].abs() > 1e-6),
        isEmpty,
      );
      expectNoForbiddenColors(tester, byKey('agenda-wrapped-card'));
    });

    testWidgets('winterstop: ijs', (tester) async {
      await _pump(
        tester,
        const AgendaWrapped(edition: 'winter', title: 'Jouw winterstop'),
      );
      expect(_face(tester).color, AssistjeDesign.ice);
    });

    testWidgets('geopend: een witte tikbare sticker (schaduw 4)', (
      tester,
    ) async {
      await _pump(
        tester,
        const AgendaWrapped(title: 'Jouw seizoen', opened: true),
      );
      expectLift(cardShadow(tester, byKey('agenda-wrapped-card')), 4);
      expectNoForbiddenColors(tester, byKey('agenda-wrapped-card'));
    });
  });

  testWidgets('donker = de oude vorm: rand 2 in de clubkleur', (tester) async {
    await _pump(tester, const AgendaWrapped(title: 'Jouw seizoen'), dark: true);
    expect(byKey('agenda-wrapped-face'), findsNothing);
    final box = tester
        .widgetList<Container>(
          inside(byKey('agenda-wrapped-card'), find.byType(Container)),
        )
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .first;
    expect((box.border! as Border).top.width, 2);
    expect(find.byType(AppCard), findsNothing);
  });
}
