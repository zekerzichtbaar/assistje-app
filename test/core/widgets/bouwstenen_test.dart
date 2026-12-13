import 'dart:math' as math;

import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_harness.dart';

/// De bouwstenen van fase 2a (lijsten en formulieren), met de maten van de
/// borden in `docs/slides/_archive/stijl-kern/ontwerp`. Licht volgt het bord, donker
/// blijft wat het was.
void main() {
  group('paginatitel', () {
    testWidgets('licht: Archivo Black 34, zonder markeerstreep', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        const ScreenHeader(title: 'Agenda', titleKey: ValueKey('title')),
        dark: false,
      );
      expect(find.byType(MarkedTitle), findsOneWidget);
      final text = tester.widget<Text>(find.text('Agenda'));
      expect(text.style!.fontFamily, 'ArchivoBlack');
      expect(text.style!.fontSize, 34);
      expect(text.style!.height, 1);
      // Geen streep meer achter de letters.
      expect(
        find.descendant(
          of: find.byType(MarkedTitle),
          matching: find.byType(CustomPaint),
        ),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('title')), findsOneWidget);
      expect(find.bySemanticsLabel('Agenda'), findsOneWidget);
    });

    testWidgets('donker: de vette titel van 28, zonder streep', (tester) async {
      await pumpThemed(tester, const ScreenHeader(title: 'Agenda'), dark: true);
      expect(find.byType(MarkedTitle), findsNothing);
      final text = tester.widget<Text>(find.text('Agenda'));
      expect(text.style!.fontSize, 28);
      expect(text.style!.fontWeight, FontWeight.w700);
    });
  });

  group('icoonknop', () {
    Widget button({int badge = 0, VoidCallback? onTap}) => Center(
      child: StickerIconButton(
        tapKey: const ValueKey('ib'),
        badgeKey: const ValueKey('ib-badge'),
        label: 'Meldingen',
        badge: badge,
        icon: const Icon(Icons.notifications),
        onTap: onTap,
      ),
    );

    BoxDecoration face(WidgetTester tester) =>
        tester
                .widget<AnimatedContainer>(
                  find.descendant(
                    of: find.byKey(const ValueKey('ib')),
                    matching: find.byType(AnimatedContainer),
                  ),
                )
                .decoration!
            as BoxDecoration;

    testWidgets('licht: 44, wit, inkrand 1,5, ronding 14, schaduw 3; '
        'ingedrukt schuift hij in zijn schaduw', (tester) async {
      var taps = 0;
      await pumpThemed(tester, button(onTap: () => taps++), dark: false);

      expect(
        tester.getSize(find.byKey(const ValueKey('ib'))),
        const Size(44, 44),
      );
      final deco = face(tester);
      expect(deco.color, Colors.white);
      expect(deco.border!.top.color, AssistjeDesign.ink);
      expect(deco.border!.top.width, AssistjeDesign.stickerBorder);
      expect(deco.borderRadius, BorderRadius.circular(14));
      expect(deco.boxShadow!.single.offset, const Offset(3, 3));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('ib'))),
      );
      await tester.pumpAndSettle();
      expect(face(tester).boxShadow, isEmpty);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(face(tester).boxShadow, isNotEmpty);
      expect(find.bySemanticsLabel('Meldingen'), findsOneWidget);
    });

    testWidgets('licht: badge als koraal sticker buiten de knop, 9+', (
      tester,
    ) async {
      await pumpThemed(tester, button(badge: 12, onTap: () {}), dark: false);
      final badge = find.byKey(const ValueKey('ib-badge'));
      expect(find.descendant(of: badge, matching: find.text('9+')), findsOne);
      final deco =
          tester
                  .widget<Container>(
                    find.descendant(
                      of: badge,
                      matching: find.byType(Container),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(deco.color, AssistjeDesign.badge);
      expect(deco.border!.top.color, AssistjeDesign.ink);
      // `top/right: -9` vanaf de binnenkant van de rand van 1,5, net als
      // in CSS: 6,5 buiten de knop.
      final knop = tester.getRect(find.byKey(const ValueKey('ib')));
      final sticker = tester.getRect(badge);
      expect(sticker.top, knop.top + AssistjeDesign.stickerBorder - 9);
      expect(sticker.right, knop.right - AssistjeDesign.stickerBorder + 9);
    });

    testWidgets('zonder actie: uitgeschakeld en half doorzichtig', (
      tester,
    ) async {
      await pumpThemed(tester, button(), dark: false);
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        0.4,
      );
    });

    testWidgets('donker: rond knopje met haarlijn, geen schaduw', (
      tester,
    ) async {
      await pumpThemed(tester, button(onTap: () {}), dark: true);
      expect(find.byType(AnimatedContainer), findsNothing);
      final deco =
          tester
                  .widget<Container>(
                    find
                        .descendant(
                          of: find.byKey(const ValueKey('ib')),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      expect(deco.shape, BoxShape.circle);
      expect(deco.boxShadow, isNull);
    });
  });

  group('dagkop', () {
    testWidgets('licht: zwart nummerblokje, cond-label, maand gedempt', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        const DayHeader(number: '12', label: 'Donderdag', detail: 'december'),
        dark: false,
      );
      final block = tester.widget<Container>(
        find.byKey(const ValueKey('day-header-number')),
      );
      final deco = block.decoration! as BoxDecoration;
      expect(deco.color, AssistjeDesign.ink);
      expect(deco.borderRadius, BorderRadius.circular(9));
      final number = tester.widget<Text>(find.text('12'));
      expect(number.style!.fontFamily, 'ArchivoBlack');
      expect(number.style!.fontSize, 18);
      expect(number.style!.color, Colors.white);
      final label = tester.widget<Text>(find.text('DONDERDAG'));
      expect(label.style!.fontFamily, 'ArchivoNarrow');
      expect(label.style!.fontSize, 15);
      expect(find.text('december'), findsOneWidget);
    });

    testWidgets('donker: het nummer zonder blokje', (tester) async {
      await pumpThemed(
        tester,
        const DayHeader(number: '12', label: 'Donderdag'),
        dark: true,
      );
      expect(find.byKey(const ValueKey('day-header-number')), findsNothing);
      expect(find.text('12'), findsOneWidget);
    });
  });

  group('stickergroep', () {
    testWidgets('licht: gestippelde lijn van 2 tussen rijen', (tester) async {
      await pumpThemed(
        tester,
        const Column(children: [Text('a'), StickerDivider(), Text('b')]),
        dark: false,
      );
      final line = find.byKey(const ValueKey('sticker-divider'));
      expect(line, findsOneWidget);
      expect(tester.getSize(line).height, 2);
      final paint = tester.widget<CustomPaint>(
        find.descendant(of: line, matching: find.byType(CustomPaint)),
      );
      expect(
        (paint.painter! as DashedLinePainter).color,
        AssistjeDesign.dashedLine,
      );
      expect(find.byType(Divider), findsNothing);
    });

    testWidgets('donker: de haarlijn', (tester) async {
      await pumpThemed(
        tester,
        const Column(children: [Text('a'), StickerDivider(), Text('b')]),
        dark: true,
      );
      expect(find.byKey(const ValueKey('sticker-divider')), findsNothing);
      expect(find.byType(Divider), findsOneWidget);
    });
  });

  group('Jij-label', () {
    testWidgets('licht: geel, inkrand, 3 graden scheef, hoofdletters', (
      tester,
    ) async {
      await pumpThemed(tester, const YouTag(label: 'Jij'), dark: false);
      final tilt = tester.widget<Transform>(
        find.descendant(
          of: find.byType(YouTag),
          matching: find.byType(Transform),
        ),
      );
      final angle = math.atan2(tilt.transform[1], tilt.transform[0]);
      expect(angle * 180 / math.pi, closeTo(3, 0.01));
      final deco =
          tester
                  .widget<Container>(
                    find.descendant(
                      of: find.byType(YouTag),
                      matching: find.byType(Container),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(deco.color, AssistjeDesign.sun);
      expect(deco.border!.top.color, AssistjeDesign.ink);
      expect(find.text('JIJ'), findsOneWidget);
    });

    testWidgets('donker: recht', (tester) async {
      await pumpThemed(tester, const YouTag(label: 'Jij'), dark: true);
      expect(
        find.descendant(
          of: find.byType(YouTag),
          matching: find.byType(Transform),
        ),
        findsNothing,
      );
      expect(find.text('Jij'), findsOneWidget);
    });
  });

  group('invoerveld', () {
    testBothThemes('licht inkrand 1,5 en ronding 14, donker haarlijn', (
      tester,
      dark,
    ) async {
      await pumpThemed(
        tester,
        const Padding(padding: EdgeInsets.all(16), child: TextField()),
        dark: dark,
      );
      final theme = Theme.of(tester.element(find.byType(TextField)));
      final border =
          theme.inputDecorationTheme.enabledBorder! as OutlineInputBorder;
      expect(theme.inputDecorationTheme.fillColor, isNotNull);
      if (dark) {
        expect(border.borderSide.width, 1);
      } else {
        expect(theme.inputDecorationTheme.fillColor, const Color(0xFFFFFDF4));
        expect(border.borderSide.color, AssistjeDesign.ink);
        expect(border.borderSide.width, AssistjeDesign.stickerBorder);
        expect(border.borderRadius, BorderRadius.circular(14));
      }
    });
  });

  group('schakelaar', () {
    testWidgets('licht: 54×32, inkrand 1,5, bolletje 23; tik wisselt', (
      tester,
    ) async {
      var value = false;
      await pumpThemed(
        tester,
        StatefulBuilder(
          builder: (context, setState) => Center(
            child: StickerSwitch(
              value: value,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
        ),
        dark: false,
      );
      final track = find.byKey(const ValueKey('sticker-switch-track'));
      final knob = find.byKey(const ValueKey('sticker-switch-knob'));
      expect(tester.getSize(track), const Size(54, 32));
      expect(tester.getSize(knob), const Size(23, 23));
      final deco =
          tester.widget<AnimatedContainer>(track).decoration! as BoxDecoration;
      expect(deco.border!.top.width, AssistjeDesign.stickerBorder);
      expect(deco.border!.top.color, AssistjeDesign.ink);
      expect(deco.color, StickerSwitch.offTrack);
      // Uit: links, 2 van de binnenrand; verticaal in het midden.
      expect(
        tester.getTopLeft(knob).dx - tester.getTopLeft(track).dx,
        AssistjeDesign.stickerBorder + 2,
      );
      expect(tester.getCenter(knob).dy, tester.getCenter(track).dy);
      // Tikvlak 44 hoog.
      expect(tester.getSize(find.byType(StickerSwitch)).height, 44);

      await tester.tap(find.byType(StickerSwitch));
      await tester.pumpAndSettle();
      expect(value, isTrue);
      expect(
        tester.getTopRight(track).dx - tester.getTopRight(knob).dx,
        AssistjeDesign.stickerBorder + 2,
      );
      expect(tester.getCenter(knob).dy, tester.getCenter(track).dy);
    });

    testWidgets('donker: 48×28 zonder inkrand, bolletje op 4 van boven, '
        'onder en 3 van de kant', (tester) async {
      await pumpThemed(
        tester,
        Center(child: StickerSwitch(value: true, onChanged: (_) {})),
        dark: true,
      );
      final track = find.byKey(const ValueKey('sticker-switch-track'));
      expect(tester.getSize(track), const Size(48, 28));
      final deco =
          tester.widget<AnimatedContainer>(track).decoration! as BoxDecoration;
      expect(deco.border!.top.color, Colors.transparent);
      final rect = tester.getRect(track);
      final knob = tester.getRect(
        find.byKey(const ValueKey('sticker-switch-knob')),
      );
      expect(knob.top - rect.top, 4);
      expect(rect.bottom - knob.bottom, 4);
      expect(rect.right - knob.right, 3);
    });
  });
}
