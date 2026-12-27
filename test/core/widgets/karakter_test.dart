import 'dart:math' as math;

import 'package:assistje/core/theme/app_text_scaler.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_harness.dart';

/// Fase 2b: de bouwstenen met karakter (Daan-ballon, schuine tegel,
/// podium). Toast en lege staat: `app_toast_test`, `empty_state_test`.
void main() {
  BoxDecoration decoOf(WidgetTester tester, Finder f) =>
      tester.widget<Container>(f).decoration! as BoxDecoration;

  group('DaanBubble', () {
    testWidgets('licht: witte sticker, hoek naar Daan, op ooghoogte', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        const Center(
          child: SizedBox(
            width: 360,
            child: DaanBubble(text: 'Balen! Wat is er?', size: 104),
          ),
        ),
        dark: false,
      );
      final bubble = find.byKey(const ValueKey('daan-bubble'));
      final deco = decoOf(tester, bubble);
      expect(deco.color, Colors.white);
      expect(deco.border!.top.width, AssistjeDesign.stickerBorder);
      expect(deco.border!.top.color, AssistjeDesign.ink);
      expect(deco.borderRadius, DaanBubble.radius);
      expect(deco.boxShadow!.single.offset, const Offset(0, 2));

      // Daan rechts, de ballon 62 boven zijn voeten (60 % van 104).
      final daan = find.byKey(const ValueKey('daan-bubble-daan'));
      expect(tester.getSize(daan).height, 104);
      expect(
        tester.getTopLeft(daan).dx,
        greaterThan(tester.getTopRight(bubble).dx),
      );
      expect(
        tester.getBottomLeft(daan).dy - tester.getBottomLeft(bubble).dy,
        62,
      );
      final text = tester.widget<Text>(find.text('Balen! Wat is er?'));
      expect(text.style!.fontWeight, FontWeight.w700);
      expect(text.style!.fontSize, 15);
    });

    testWidgets('het pushvraag-kaartje verdwijnt als er een sheet opent', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        Builder(
          builder: (context) => Column(
            children: [
              TextButton(
                onPressed: () => showPresenterNote(context, 'Top!'),
                child: const Text('note'),
              ),
              TextButton(
                onPressed: () => showAppSheet<void>(
                  context: context,
                  builder: (_) => const Text('sheet'),
                ),
                child: const Text('open'),
              ),
            ],
          ),
        ),
        dark: false,
      );
      await tester.tap(find.text('note'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('presenter-note')), findsOneWidget);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('sheet'), findsOneWidget);
      expect(find.byKey(const Key('presenter-note')), findsNothing);
    });
  });

  group('TiltedTile', () {
    testWidgets('wit, rand 2,5, ronding 12, schaduw 3, 2° scheef', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        const Center(child: TiltedTile(text: '14:30')),
        dark: false,
      );
      final rotate = tester.widget<Transform>(
        find
            .ancestor(of: find.text('14:30'), matching: find.byType(Transform))
            .first,
      );
      // Rotatie van -2° in de matrix.
      expect(
        math.atan2(rotate.transform.entry(1, 0), rotate.transform.entry(0, 0)),
        closeTo(-2 * math.pi / 180, 1e-6),
      );
      final deco = decoOf(
        tester,
        find.ancestor(of: find.text('14:30'), matching: find.byType(Container)),
      );
      expect(deco.color, Colors.white);
      expect(deco.border!.top.width, AssistjeDesign.stickerBorder);
      expect(deco.borderRadius, BorderRadius.circular(12));
      expect(deco.boxShadow!.single.offset, const Offset(0, 2));
      final text = tester.widget<Text>(find.text('14:30'));
      expect(text.style!.fontFamily, 'ArchivoBlack');
      expect(text.style!.fontSize, 26);
    });

    testWidgets('vaste maat zonder kanteling (scoretegel)', (tester) async {
      await pumpThemed(
        tester,
        const Center(
          child: TiltedTile(
            text: '2',
            fill: AssistjeDesign.sun,
            width: 54,
            height: 64,
            radius: 14,
            fontSize: 40,
            angle: 0,
          ),
        ),
        dark: false,
      );
      final tile = find.ancestor(
        of: find.text('2'),
        matching: find.byType(Container),
      );
      expect(tester.getSize(tile), const Size(54, 64));
      expect(
        find.ancestor(of: tile, matching: find.byType(Transform)),
        findsNothing,
      );
      expect(decoOf(tester, tile).color, AssistjeDesign.sun);
    });

    testWidgets('minimale maat: groeit mee, vult geen ruimere ouder', (
      tester,
    ) async {
      Widget tile(String text) => TiltedTile(
        text: text,
        fontSize: 40,
        angle: 0,
        radius: 14,
        minWidth: 54,
        minHeight: 64,
      );
      // Een Column zonder uitrekken geeft ruime (losse) constraints mee.
      await pumpThemed(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [tile('1'), tile('24')],
        ),
        dark: false,
      );
      Size size(String text) => tester.getSize(
        find.ancestor(of: find.text(text), matching: find.byType(Container)),
      );
      expect(size('1').height, 64);
      expect(size('1').width, greaterThanOrEqualTo(54));
      // Twee cijfers (korfbal): breder, niet afgekapt.
      expect(size('24').width, greaterThan(size('1').width));
      expect(size('24').width, lessThan(400));
    });
  });

  group('Podium', () {
    const podium = Podium(
      first: PodiumPlace(
        name: 'Sem',
        initials: 'SW',
        value: '14',
        label: 'Topscorer',
      ),
      second: PodiumPlace(
        name: 'Ruben',
        initials: 'RB',
        value: '9',
        label: '2e',
      ),
      third: PodiumPlace(name: 'Mila', initials: 'ML', value: '7', label: '3e'),
    );

    BoxDecoration block(WidgetTester tester, String value) => decoOf(
      tester,
      find
          .ancestor(of: find.text(value), matching: find.byType(Container))
          .first,
    );

    testWidgets('licht: 2-1-3, winnaar hoogst in zon met scheef kroontje', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        const Padding(padding: EdgeInsets.all(20), child: podium),
        dark: false,
      );
      // Volgorde links → rechts: 2e, 1e, 3e.
      final x = [
        for (final r in [2, 1, 3])
          tester.getCenter(find.byKey(ValueKey('podium-$r'))).dx,
      ];
      expect(x[0], lessThan(x[1]));
      expect(x[1], lessThan(x[2]));

      // Blokhoogtes en kleuren van het bord.
      Size sizeOf(String v) => tester.getSize(
        find.ancestor(of: find.text(v), matching: find.byType(Container)).first,
      );
      expect(sizeOf('14').height, 112);
      expect(sizeOf('9').height, 78);
      expect(sizeOf('7').height, 58);
      expect(block(tester, '14').color, AssistjeDesign.sun);
      expect(block(tester, '9').color, AssistjeDesign.ice);
      expect(block(tester, '7').color, AssistjeDesign.peach);
      final win = block(tester, '14');
      expect(win.boxShadow!.single.offset, const Offset(0, 3));
      expect(win.border!.top.width, AssistjeDesign.stickerBorder);
      expect(
        win.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(14)),
      );
      // De winnaarskolom is breder (1,15).
      expect(
        tester.getSize(find.byKey(const ValueKey('podium-1'))).width,
        greaterThan(
          tester.getSize(find.byKey(const ValueKey('podium-2'))).width,
        ),
      );
      expect(find.byKey(const ValueKey('podium-crown')), findsOneWidget);
      expect(find.text('TOPSCORER'), findsOneWidget);
      // De blokken staan op één lijn.
      expect(
        tester.getBottomLeft(find.byKey(const ValueKey('podium-1'))).dy,
        tester.getBottomLeft(find.byKey(const ValueKey('podium-3'))).dy,
      );
    });

    testWidgets('grote letters: het blok groeit mee en loopt niet over', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        const MediaQuery(
          data: MediaQueryData(textScaler: AppTextScaler(2)),
          child: Padding(padding: EdgeInsets.all(20), child: podium),
        ),
        dark: false,
      );
      expect(tester.takeException(), isNull);
      double height(String value) => tester
          .getSize(
            find
                .ancestor(
                  of: find.text(value),
                  matching: find.byType(Container),
                )
                .first,
          )
          .height;
      expect(height('7'), greaterThan(58));
      expect(height('9'), greaterThanOrEqualTo(height('7')));
      expect(height('14'), greaterThan(height('9')));
    });

    testWidgets('met maar één plek', (tester) async {
      await pumpThemed(
        tester,
        const Podium(
          first: PodiumPlace(
            name: 'Sem',
            initials: 'SW',
            value: '3',
            label: 'Topscorer',
          ),
        ),
        dark: false,
      );
      expect(find.byKey(const ValueKey('podium-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('podium-2')), findsNothing);
    });
  });
}
