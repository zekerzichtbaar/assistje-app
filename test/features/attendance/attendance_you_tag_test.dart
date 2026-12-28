import 'dart:convert';

import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/agenda/data/models/agenda_models.dart';
import 'package:assistje/features/attendance/data/models/attendance_models.dart';
import 'package:assistje/features/attendance/presentation/widgets/attendance_row_tile.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'attendance_fixtures.dart';

// R11: jouw eigen rij in de aanwezigheid zegt je naam plus het label "Jij",
// en de rij rekent dat label mee als ze kiest tussen "naast elkaar" en
// "onder elkaar".

Future<void> _loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

AttendanceRow _row(String name) => AttendanceRow.fromJson(
  AttendanceFixtures.row(
    playerId: 43,
    userId: 7,
    shirtNumber: 7,
    name: name,
    position: 'A',
  ),
);

Future<void> _pump(
  WidgetTester tester, {
  required double width,
  required String name,
  required bool own,
}) async {
  tester.view
    ..physicalSize = Size(width, 400) * 3
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light('#006837'),
      locale: const Locale('nl'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: Padding(
          // 18 opzij, de kaart zelf heeft geen binnenruimte.
          padding: const EdgeInsets.symmetric(horizontal: 18),
          // In een lijst, zodat de rij zijn eigen hoogte heeft.
          child: ListView(
            children: [
              AttendanceAnswerTile(
                row: _row(name),
                positionLabel: 'Aanvaller',
                options: const [
                  AttendanceStatus.present,
                  AttendanceStatus.absent,
                  AttendanceStatus.nonplay,
                ],
                onAnswer: (_) {},
                own: own,
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('jouw rij: je naam plus het label "Jij"; bij anderen niet', (
    tester,
  ) async {
    await _pump(tester, width: 440, name: 'Sam de Vries', own: true);
    final you = find.byType(YouTag);
    expect(you, findsOneWidget);
    expect(tester.widget<YouTag>(you).label, 'Jij');
    expect(find.text('Sam de Vries'), findsOneWidget);
    // Rechts naast de naam.
    expect(
      tester.getCenter(you).dx,
      greaterThan(tester.getTopRight(find.text('Sam de Vries')).dx),
    );

    await _pump(tester, width: 440, name: 'Sam de Vries', own: false);
    expect(find.byType(YouTag), findsNothing);
  });

  testWidgets('het label telt mee: naast de rondjes wordt de naam nooit '
      'afgekapt, anders gaan de rondjes eronder', (tester) async {
    const name = 'Annemarie Vermeulen-Bakker';
    var stacked = 0;
    var beside = 0;
    for (var width = 340.0; width <= 480; width += 4) {
      await _pump(tester, width: width, name: name, own: true);
      expect(tester.takeException(), isNull, reason: 'breedte $width');
      final paragraph = tester.renderObject<RenderParagraph>(find.text(name));
      expect(
        paragraph.didExceedMaxLines,
        isFalse,
        reason: 'naam afgekapt op $width',
      );
      // Het label blijft heel en binnen de rij.
      final row = tester.getRect(find.byType(AttendanceAnswerTile));
      expect(
        tester.getRect(find.byType(YouTag)).right,
        lessThanOrEqualTo(row.right),
      );
      final dots = tester.getRect(
        find.byKey(const ValueKey('attendance-answers-player-43')),
      );
      final nameRect = tester.getRect(find.text(name));
      if (dots.top >= nameRect.bottom) {
        stacked++;
      } else {
        beside++;
      }
    }
    // Over deze breedtes komen beide vormen voor.
    expect(stacked, greaterThan(0));
    expect(beside, greaterThan(0));
  });
}
