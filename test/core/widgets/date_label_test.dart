import 'package:assistje/core/widgets/date_label.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('nl'));
  final now = DateTime(2026, 10, 9, 18, 30);

  group('dateLabel', () {
    test('dag, dag van de maand en maand zonder punt', () {
      expect(dateLabel(DateTime(2026, 10, 9), now: now), 'vr 9 okt');
      expect(dateLabel(DateTime(2026, 3, 2), now: now), 'ma 2 mrt');
      expect(dateLabel(DateTime(2026, 5, 31), now: now), 'zo 31 mei');
    });

    test('het jaar alleen als het niet dit jaar is', () {
      expect(dateLabel(DateTime(2025, 10, 9), now: now), 'do 9 okt 2025');
      expect(dateLabel(DateTime(2027, 1, 4), now: now), 'ma 4 jan 2027');
    });

    test('zonder weekdag voor een krap bereik', () {
      expect(
        dateLabel(DateTime(2026, 8, 2), now: now, weekday: false),
        '2 aug',
      );
      expect(
        dateLabel(DateTime(2027, 6, 30), now: now, weekday: false),
        '30 jun 2027',
      );
    });

    test('rekent in lokale tijd', () {
      final utc = DateTime.utc(2026, 10, 9, 12);
      expect(dateLabel(utc, now: now), dateLabel(utc.toLocal(), now: now));
    });
  });

  group('dateTimeLabel', () {
    test('datum, middenpunt en tijd', () {
      expect(
        dateTimeLabel(DateTime(2026, 10, 9, 17, 42), now: now),
        'vr 9 okt · 17:42',
      );
      expect(
        dateTimeLabel(DateTime(2026, 10, 10, 9, 5), now: now),
        'za 10 okt · 09:05',
      );
    });

    test('met het jaar als het niet dit jaar is', () {
      expect(
        dateTimeLabel(DateTime(2025, 12, 31, 23, 59), now: now),
        'wo 31 dec 2025 · 23:59',
      );
    });
  });
}
