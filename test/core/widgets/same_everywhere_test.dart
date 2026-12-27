import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/player_management/data/models/player_management_models.dart';
import 'package:assistje/features/player_management/presentation/widgets/pm_ui.dart';
import 'package:assistje/features/profile/presentation/widgets/settings_group.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_harness.dart';

/// De vormen en woorden die op elk scherm gelijk horen te zijn.
void main() {
  test('een wedstrijd heet overal "thuis - uit"', () {
    expect(matchLabel('Wedstrijd — A vs B'), 'A - B');
    expect(matchLabel('Bekerwedstrijd — A vs B'), 'A - B');
    expect(matchLabel('wat dan ook', 'A', 'B'), 'A - B');
    expect(matchLabel('Training'), 'Training');
    // Eén naam is te weinig: dan blijft de titel staan.
    expect(matchLabel('Beker — finale', 'A', ''), 'Beker — finale');
  });

  testBothThemes('avatar: inktrand, en het rugnummer als wit rondje', (
    tester,
    dark,
  ) async {
    await pumpThemed(
      tester,
      const Center(child: AppAvatar(name: 'Sam de Vries', shirtNumber: 9)),
      dark: dark,
    );
    final circle = tester.widget<Container>(
      find.ancestor(of: find.text('SD'), matching: find.byType(Container)),
    );
    final border = (circle.decoration! as BoxDecoration).border! as Border;
    expect(border.top.color, AssistjeDesign.ink);
    expect(find.widgetWithText(ShirtBadge, '9'), findsOneWidget);
  });

  // B-172: een naam brak midden in het woord naast een knop.
  for (final (scale, under) in [(1.0, false), (2.35, true)]) {
    testBothThemes('rij met knop bij tekst × $scale', (tester, dark) async {
      await pumpThemed(
        tester,
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Center(
            child: SizedBox(
              width: 340,
              child: SettingsRow(
                title: 'Bartholomeus',
                trailing: SettingsButton(label: 'Terughalen', onPressed: () {}),
              ),
            ),
          ),
        ),
        dark: dark,
      );
      final name = tester.getRect(find.text('Bartholomeus'));
      final button = tester.getRect(find.byType(SettingsButton));
      expect(button.top >= name.bottom, under);
    });
  }

  // B-105: een bezet rugnummer zegt vooraf van wie het is.
  testBothThemes('bezet rugnummer', (tester, dark) async {
    final shirt = TextEditingController(text: '9');
    addTearDown(shirt.dispose);
    await pumpThemed(
      tester,
      Center(
        child: ShirtTakenNote(
          shirt: shirt,
          exceptId: 1,
          players: const [
            ManagedPlayer(id: 1, name: 'Sam', shirtNumber: 9),
            ManagedPlayer(id: 2, name: 'Rik', shirtNumber: 10),
          ],
        ),
      ),
      dark: dark,
    );
    const note = ValueKey('pm-shirt-taken');
    // Je eigen nummer is niet bezet.
    expect(find.byKey(note), findsNothing);
    shirt.text = '10';
    await tester.pump();
    expect(find.text('Nummer 10 is al van Rik. Dubbel mag.'), findsOneWidget);
    shirt.text = '';
    await tester.pump();
    expect(find.byKey(note), findsNothing);
  });

  // B-173: "11" stond bij grote letters op twee regels, en een kop met een
  // telling ernaast brak midden in het woord.
  testBothThemes('grote letters: nummer op één regel, telling onder de kop', (
    tester,
    dark,
  ) async {
    await pumpThemed(
      tester,
      const MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(2.35)),
        child: SizedBox(
          width: 340,
          child: Column(
            children: [
              StickerShirtNumber(11),
              StickerShirtNumber(null),
              SectionLabel('Reacties', trailing: Text('14/14 gereageerd')),
            ],
          ),
        ),
      ),
      dark: dark,
    );
    expect(tester.getSize(find.text('11')).height, lessThan(50));
    expect(
      tester.getRect(find.text('14/14 gereageerd')).top,
      greaterThanOrEqualTo(tester.getRect(find.text('REACTIES')).bottom),
    );
  });
}
