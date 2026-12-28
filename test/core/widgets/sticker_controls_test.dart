import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_harness.dart';

/// De aanvinkregel en de keuzepil: in licht een inkrand, ook als ze niet
/// gekozen zijn, in beide thema's.
void main() {
  BoxDecoration face(WidgetTester tester, Type type) =>
      tester
              .widget<AnimatedContainer>(
                find.descendant(
                  of: find.byType(type),
                  matching: find.byType(AnimatedContainer),
                ),
              )
              .decoration!
          as BoxDecoration;

  AssistjeTokens tokens(WidgetTester tester, Type type) =>
      AssistjeTokens.of(tester.element(find.byType(type)));

  group('StickerChoicePill', () {
    Future<void> pump(
      WidgetTester tester,
      bool dark, {
      required bool selected,
    }) => pumpThemed(
      tester,
      Center(
        child: StickerChoicePill(
          label: 'Iedereen',
          selected: selected,
          onTap: () {},
        ),
      ),
      dark: dark,
    );

    testBothThemes('ongekozen: inkrand en schaduw 2', (tester, dark) async {
      await pump(tester, dark, selected: false);
      final box = face(tester, StickerChoicePill);
      final side = (box.border! as Border).top;
      final t = tokens(tester, StickerChoicePill);
      expect(side.color, AssistjeDesign.ink);
      expect(side.width, AssistjeDesign.stickerBorder);
      expect(box.color, t.surface);
      expect(box.boxShadow!.single.offset, const Offset(0, 1));
    });

    testBothThemes('gekozen: zon-geel en plat, met inkrand', (
      tester,
      dark,
    ) async {
      await pump(tester, dark, selected: true);
      final box = face(tester, StickerChoicePill);
      expect(box.color, AssistjeDesign.sun);
      expect((box.border! as Border).top.color, AssistjeDesign.ink);
      expect(box.boxShadow, isEmpty);
    });

    testWidgets('licht: kiezen verandert de breedte niet', (tester) async {
      await pump(tester, false, selected: false);
      final before = tester.getSize(find.byType(StickerChoicePill));
      await pump(tester, false, selected: true);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(StickerChoicePill)), before);
    });
  });

  group('StickerCheckTile', () {
    Future<void> pump(WidgetTester tester, bool dark, {required bool value}) =>
        pumpThemed(
          tester,
          StickerCheckTile(
            value: value,
            onChanged: (_) {},
            title: const Text('Meedoen'),
          ),
          dark: dark,
        );

    testBothThemes('leeg vakje: een rand die je ziet', (tester, dark) async {
      await pump(tester, dark, value: false);
      final side = (face(tester, StickerCheckTile).border! as Border).top;
      expect(side.color, AssistjeDesign(dark: dark).boxEdge);
      expect(side.width, AssistjeDesign.stickerBorder);
    });

    testBothThemes('aangevinkt: het vinkje in gainInk', (tester, dark) async {
      await pump(tester, dark, value: true);
      expect(
        tester.widget<Icon>(find.byType(Icon)).color,
        AssistjeDesign.gainInk,
      );
    });

    testBothThemes('label achter de naam: hetzelfde als overal, GAST perzik '
        'en STAF lila, in hoofdletters', (tester, dark) async {
      Widget tile(String badge, {Color? fill}) => StickerCheckTile(
        value: false,
        onChanged: (_) {},
        title: const Text('Gerrit'),
        titleText: 'Gerrit',
        badge: badge,
        badgeFill: fill ?? AssistjeDesign.peach,
      );
      await pumpThemed(tester, tile('gast'), dark: dark);
      expect(find.text('GAST'), findsOneWidget);
      expect(
        tester.widget<StickerTag>(find.byType(StickerTag)).fill,
        AssistjeDesign.peach,
      );
      // VoiceOver hoort het label gewoon als woord.
      expect(find.bySemanticsLabel('Gerrit, gast'), findsOneWidget);

      await pumpThemed(
        tester,
        tile('staf', fill: AssistjeDesign.lilac),
        dark: dark,
      );
      expect(find.text('STAF'), findsOneWidget);
      expect(
        tester.widget<StickerTag>(find.byType(StickerTag)).fill,
        AssistjeDesign.lilac,
      );
    });
  });
}
