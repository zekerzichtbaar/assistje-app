import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_harness.dart';

Widget _opener(AppToastVariant variant, {String title = 'Opgeslagen'}) =>
    Builder(
      builder: (context) => Center(
        child: TextButton(
          onPressed: () => showAppToast(
            context,
            title: title,
            message: 'Je afmelding is verwerkt.',
            variant: variant,
            closeLabel: 'Sluiten',
          ),
          child: const Text('toast'),
        ),
      ),
    );

void main() {
  testBothThemes('succes-toast verdwijnt na 4 seconden', (tester, dark) async {
    await pumpThemed(tester, _opener(AppToastVariant.success), dark: dark);
    await tester.tap(find.text('toast'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Opgeslagen'), findsOneWidget);
    expect(find.text('Je afmelding is verwerkt.'), findsOneWidget);
    if (dark) {
      // Donker: getekend het vinkje.
      expect(tester.widget<Glyph>(find.byType(Glyph)).name, GlyphName.done);
    } else {
      // Licht: Daan meldt het, zwart vlak met groene schaduw.
      final toast = tester.widget<DaanToast>(find.byType(DaanToast));
      expect(toast.accent, AssistjeDesign.grass);
      expect(find.byType(Glyph), findsNothing);
    }
    expect(isAppToastVisible, isTrue);

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Opgeslagen'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Opgeslagen'), findsNothing);
    expect(isAppToastVisible, isFalse);
  });

  testBothThemes('fout-toast sluit via de sluitknop', (tester, dark) async {
    await pumpThemed(
      tester,
      _opener(AppToastVariant.error, title: 'Er ging iets mis'),
      dark: dark,
    );
    final semantics = tester.ensureSemantics();
    await tester.tap(find.text('toast'));
    await tester.pumpAndSettle();
    if (dark) {
      // Donker: getekend het geschrokken gezichtje.
      expect(tester.widget<Glyph>(find.byType(Glyph)).name, GlyphName.oops);
    } else {
      // Licht: perzik, nooit rood.
      expect(
        tester.widget<DaanToast>(find.byType(DaanToast)).accent,
        AssistjeDesign.peach,
      );
    }
    // Tikvlak sluitknop 44×44.
    expect(
      tester.getSize(find.byKey(const ValueKey('app-toast-close'))),
      const Size(44, 44),
    );
    expect(find.bySemanticsLabel('Sluiten'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('app-toast-close')));
    await tester.pumpAndSettle();
    expect(find.text('Er ging iets mis'), findsNothing);
    semantics.dispose();
  });

  testWidgets('licht: zwart vlak, ronding 16, harde schaduw 4, Daan-vakje', (
    tester,
  ) async {
    await pumpThemed(
      tester,
      const Center(child: DaanToast(title: 'Top, je staat erbij.')),
      dark: false,
    );
    final box =
        tester
                .widget<Container>(
                  find
                      .descendant(
                        of: find.byType(DaanToast),
                        matching: find.byType(Container),
                      )
                      .first,
                )
                .decoration!
            as BoxDecoration;
    expect(box.color, AssistjeDesign.ink);
    expect(box.borderRadius, BorderRadius.circular(16));
    expect(box.boxShadow!.single.offset, const Offset(4, 4));
    expect(box.boxShadow!.single.color, AssistjeDesign.grass);
    expect(box.boxShadow!.single.blurRadius, 0);
    // 32×40 met padding 5/3: 42×46.
    expect(
      tester.getSize(find.byKey(const ValueKey('daan-toast-face'))),
      const Size(42, 46),
    );
    final text = tester.widget<Text>(find.text('Top, je staat erbij.'));
    expect(text.style!.color, Colors.white);
    expect(text.style!.fontWeight, FontWeight.w700);
  });

  testWidgets('nieuwe toast vervangt de vorige', (tester) async {
    late BuildContext ctx;
    await pumpThemed(
      tester,
      Builder(
        builder: (context) {
          ctx = context;
          return const SizedBox();
        },
      ),
      dark: false,
    );
    showAppToast(ctx, title: 'Eerste');
    await tester.pump();
    final handle = showAppToast(
      ctx,
      title: 'Tweede',
      variant: AppToastVariant.info,
    );
    await tester.pump();
    expect(find.text('Eerste'), findsNothing);
    expect(find.text('Tweede'), findsOneWidget);

    handle.dismiss();
    await tester.pumpAndSettle();
    expect(find.text('Tweede'), findsNothing);
  });
}
