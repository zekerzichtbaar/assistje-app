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
    // Daan meldt het, zwart vlak met groene schaduw.
    final toast = tester.widget<DaanToast>(find.byType(DaanToast));
    expect(toast.accent, AssistjeDesign.grass);
    expect(find.byType(Glyph), findsNothing);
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
    // perzik, nooit rood.
    expect(
      tester.widget<DaanToast>(find.byType(DaanToast)).accent,
      AssistjeDesign.peach,
    );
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

  testWidgets('licht: witte sticker met inkrand en inkschaduw, Daan-vakje', (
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
    expect(box.color, Colors.white);
    expect(box.borderRadius, BorderRadius.circular(16));
    expect((box.border! as Border).top.color, AssistjeDesign.ink);
    expect(box.boxShadow!.single.offset, const Offset(0, 3));
    expect(box.boxShadow!.single.color, AssistjeDesign.ink);
    expect(box.boxShadow!.single.blurRadius, 0);
    expect(
      tester.getSize(find.byKey(const ValueKey('daan-toast-face'))),
      DaanToast.faceSize,
    );
    final text = tester.widget<Text>(find.text('Top, je staat erbij.'));
    expect(text.style!.color, AssistjeDesign.ink);
    expect(text.style!.fontWeight, FontWeight.w700);
  });

  testWidgets('een rol van Daan staat op de onderrand van zijn vakje', (
    tester,
  ) async {
    await pumpThemed(
      tester,
      const Center(
        child: DaanToast(
          title: 'Genoteerd.',
          presenter: Presenter.daanTreasurer,
        ),
      ),
      dark: false,
    );
    final face = find.byKey(const ValueKey('daan-toast-face'));
    final image = find.descendant(of: face, matching: find.byType(Image));
    // De inkrand van het vakje (1,5) ligt eronder.
    expect(
      tester.getBottomLeft(image).dy,
      moreOrLessEquals(tester.getBottomLeft(face).dy - 1.5, epsilon: 0.5),
    );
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
