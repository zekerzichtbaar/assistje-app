import 'package:assistje/features/fines/data/models/fines_models.dart';
import 'package:assistje/features/fines/presentation/fines_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// De voorgestelde naam bij "Periode afsluiten en nieuwe beginnen": het
/// kwartaal, zoals de server kiest (`FinePeriod::freeQuarterName`).
void main() {
  FinesOverview overview(List<String> names) => FinesOverview(
    period: FinePeriod(id: 1, name: names.first),
    periods: [
      for (final (i, name) in names.indexed) FinePeriod(id: i + 1, name: name),
    ],
  );

  test('het kwartaal van vandaag', () {
    expect(
      freePeriodName(overview(['Q4 2026']), DateTime(2027, 1, 2)),
      'Q1 2027',
    );
    expect(
      freePeriodName(overview(['Q1 2027']), DateTime(2027, 6, 30)),
      'Q2 2027',
    );
    expect(freePeriodName(overview(['Q2 2027']), DateTime(2027, 7)), 'Q3 2027');
  });

  test('heet de lopende periode al zo, dan het volgende kwartaal', () {
    expect(
      freePeriodName(overview(['Q4 2026', 'Q3 2026']), DateTime(2026, 12, 27)),
      'Q1 2027',
    );
    expect(
      freePeriodName(overview(['Q2 2027']), DateTime(2027, 5, 2)),
      'Q3 2027',
    );
  });

  test('zijn beide al bezet, dan met een volgnummer', () {
    expect(
      freePeriodName(overview(['Q1 2027', 'Q4 2026']), DateTime(2026, 11, 3)),
      'Q4 2026 (2)',
    );
    expect(
      freePeriodName(
        overview(['Q4 2026 (2)', 'Q1 2027', 'Q4 2026']),
        DateTime(2026, 11, 3),
      ),
      'Q4 2026 (3)',
    );
  });
}
