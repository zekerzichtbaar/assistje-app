import 'package:assistje/core/theme/app_text_scaler.dart';
import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_b4.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The label in the corner of the match field ("OEFENWEDSTRIJD · THUIS")
/// stays clear of the word above the time and of the club logos, on a narrow
/// phone and with large text.
void main() {
  setUpAll(() async {
    // The real letters: the test font is twice as wide.
    final loader = FontLoader('ArchivoNarrow')
      ..addFont(rootBundle.load('assets/fonts/ArchivoNarrow-Variable.ttf'));
    await loader.load();
  });

  for (final width in [328.0, 343.0]) {
    for (final factor in [1.0, 1.35, 1.6, 2.0]) {
      for (final label in ['Competitie · uit', 'Oefenwedstrijd · thuis']) {
        testWidgets('$label, $width wide, text x$factor', (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light('#006837'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              locale: const Locale('nl'),
              home: MediaQuery(
                data: MediaQueryData(textScaler: AppTextScaler(factor)),
                child: Material(
                  child: Center(
                    child: SizedBox(
                      width: width,
                      child: B4MatchField(
                        homeTeam: 'Vogels 3',
                        awayTeam: 'Arnhemia 2',
                        ownSide: 'home',
                        kickoff: '14:30',
                        kickoffWord: 'Aanvang',
                        label: label,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          final tag = tester.getRect(
            find.byKey(const ValueKey('b4-field-label')),
          );
          // The logos stay on the halfway line.
          expect(
            tester.getCenter(find.byKey(const ValueKey('b4-own-mark'))).dy,
            closeTo(tester.getCenter(find.byType(B4MatchField)).dy, 1.5),
          );
          for (final other in [
            find.text('AANVANG'),
            find.byKey(const ValueKey('b4-own-mark')),
            find.byKey(const ValueKey('b4-kickoff')),
          ]) {
            expect(
              tag.overlaps(tester.getRect(other)),
              isFalse,
              reason: '$tag over ${tester.getRect(other)}',
            );
          }
        });
      }
    }
  }
}
