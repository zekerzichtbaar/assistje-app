import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_harness.dart';

/// De aanvinkregel en de keuzepil: in licht een inkrand, ook als ze niet
/// gekozen zijn; in donker de haarlijn van altijd.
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

    testBothThemes('leeg vakje: inkrand, donker de haarlijn', (
      tester,
      dark,
    ) async {
      await pump(tester, dark, value: false);
      final side = (face(tester, StickerCheckTile).border! as Border).top;
      final t = tokens(tester, StickerCheckTile);
      expect(side.color, dark ? t.line : AssistjeDesign.ink);
      expect(side.width, AssistjeDesign.stickerBorder);
    });

    testBothThemes('aangevinkt: het vinkje in gainInk, donker lichtgroen', (
      tester,
      dark,
    ) async {
      await pump(tester, dark, value: true);
      expect(
        tester.widget<Icon>(find.byType(Icon)).color,
        dark ? const Color(0xFF7EE3A8) : AssistjeDesign.gainInk,
      );
    });
  });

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

    testBothThemes(
      'ongekozen: inkrand en schaduw 2, donker de haarlijn en plat',
      (tester, dark) async {
        await pump(tester, dark, selected: false);
        final box = face(tester, StickerChoicePill);
        final side = (box.border! as Border).top;
        final t = tokens(tester, StickerChoicePill);
        expect(side.color, dark ? t.line : AssistjeDesign.ink);
        expect(side.width, dark ? 1 : AssistjeDesign.stickerBorder);
        expect(box.color, t.surface);
        if (dark) {
          expect(box.boxShadow, isEmpty);
        } else {
          expect(box.boxShadow!.single.offset, const Offset(2, 2));
        }
      },
    );

    testBothThemes('gekozen: clubkleur en plat, licht met inkrand', (
      tester,
      dark,
    ) async {
      await pump(tester, dark, selected: true);
      final box = face(tester, StickerChoicePill);
      expect(box.color, tokens(tester, StickerChoicePill).primary);
      if (dark) {
        expect(box.border, isNull);
      } else {
        expect((box.border! as Border).top.color, AssistjeDesign.ink);
      }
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
}
