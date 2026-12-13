import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_harness.dart';

void main() {
  testBothThemes('kaart: radius 18 en inkrand in licht, radius 16 en haarlijn '
      'in donker, tikbaar', (tester, dark) async {
    var taps = 0;
    await pumpThemed(
      tester,
      AppCard(onTap: () => taps++, child: const Text('Kaart')),
      dark: dark,
    );

    final material = tester.widget<Material>(
      find
          .ancestor(of: find.text('Kaart'), matching: find.byType(Material))
          .first,
    );
    final shape = material.shape! as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(dark ? 16 : 18));
    if (dark) {
      expect(shape.side.width, 1);
    } else {
      expect(shape.side.color, AssistjeDesign.ink);
      expect(shape.side.width, AssistjeDesign.stickerBorder);
    }
    expect(material.elevation, 0);

    await tester.tap(find.text('Kaart'));
    expect(taps, 1);
  });

  Matrix4 transform(WidgetTester tester) => tester
      .widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byType(AppCard),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      )
      .transform!;

  testWidgets('licht: schuift ingedrukt in zijn schaduw, ook op iOS', (
    tester,
  ) async {
    await pumpThemed(
      tester,
      AppCard(onTap: () {}, child: const Text('Kaart')),
      dark: false,
      platform: TargetPlatform.iOS,
    );
    expect(transform(tester).getTranslation().x, 0);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Kaart')),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(transform(tester).getTranslation().x, 4);
    expect(transform(tester).getTranslation().y, 4);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(transform(tester).getTranslation().x, 0);
  });

  testWidgets('donker: deukt in onder je vinger', (tester) async {
    await pumpThemed(
      tester,
      AppCard(onTap: () {}, child: const Text('Kaart')),
      dark: true,
      platform: TargetPlatform.iOS,
    );
    double scale() =>
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;
    expect(scale(), 1);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Kaart')),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(scale(), AppCard.pressedScale);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(scale(), 1);
  });
}
