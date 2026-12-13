import 'package:assistje/core/widgets/team_name_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// In het testfont is elk teken 1 em breed: 12 plus 0,72 letterspatiëring.
void main() {
  Future<Text> pump(
    WidgetTester tester,
    String name, {
    double width = 108,
    double scale = 1,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Center(
            child: SizedBox(width: width, child: TeamNameLine(name)),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    return tester.widget<Text>(find.byType(Text));
  }

  testWidgets('past hij, dan staat hij er gewoon', (tester) async {
    final text = await pump(tester, 'Vogels 3');
    expect(text.data, 'VOGELS 3');
    expect(text.style!.fontSize, 12);
    expect(text.maxLines, 1);
  });

  testWidgets('iets te lang: eerst krimpen', (tester) async {
    final text = await pump(tester, 'Rietvink 2');
    expect(text.data, 'RIETVINK 2');
    expect(text.style!.fontSize, inExclusiveRange(9.5, 12));
  });

  testWidgets('veel te lang: afkappen met het teamnummer erachter', (
    tester,
  ) async {
    final text = await pump(tester, 'Hooglanderveen 2');
    expect(text.data, matches(r'^HOOG[A-Z]*… 2$'));
    // VoiceOver leest de hele naam.
    expect(text.semanticsLabel, 'Hooglanderveen 2');

    final youth = await pump(tester, 'vv Beek Vooruit JO12-4', width: 130);
    expect(youth.data, matches(r'^VV.*… JO12-4$'));
  });

  testWidgets('zonder nummer: gewoon afkappen aan het eind', (tester) async {
    final text = await pump(tester, 'Valleivogelsterren');
    expect(text.data, 'VALLEIVOGELSTERREN');
    expect(text.overflow, TextOverflow.ellipsis);
  });

  testWidgets('altijd even hoog, ook gekrompen of met grote tekst', (
    tester,
  ) async {
    for (final scale in [1.0, 3.12]) {
      await pump(tester, 'Vogels 3', scale: scale);
      final short = tester.getSize(find.byType(TeamNameLine)).height;
      await pump(tester, 'Hooglanderveen 2', scale: scale);
      expect(tester.getSize(find.byType(TeamNameLine)).height, short);
    }
  });
}
