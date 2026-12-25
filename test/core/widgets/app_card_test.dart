import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_harness.dart';

void main() {
  testBothThemes('kaart: radius 18 en inkrand, tikbaar', (tester, dark) async {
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
    expect(shape.borderRadius, BorderRadius.circular(18));
    expect(shape.side.color, AssistjeDesign.ink);
    expect(shape.side.width, AssistjeDesign.stickerBorder);
    expect(material.elevation, 0);

    await tester.tap(find.text('Kaart'));
    expect(taps, 1);
  });

  double scale(WidgetTester tester) => tester
      .widget<AnimatedScale>(
        find
            .descendant(
              of: find.byType(AppCard),
              matching: find.byType(AnimatedScale),
            )
            .first,
      )
      .scale;

  testWidgets('licht: krimpt ingedrukt een tikje, zonder schaduw, ook op iOS', (
    tester,
  ) async {
    await pumpThemed(
      tester,
      AppCard(onTap: () {}, child: const Text('Kaart')),
      dark: false,
      platform: TargetPlatform.iOS,
    );
    expect(scale(tester), 1);

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Kaart')),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(scale(tester), AppCard.pressedScale);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(scale(tester), 1);
  });
}
