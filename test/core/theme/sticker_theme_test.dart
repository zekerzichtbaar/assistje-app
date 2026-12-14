import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/widgets/striped_background.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// De app heeft één vormgeving, de stickertaal; donker is dezelfde met het
// licht uit. Dat de indeling per scherm gelijk is, toetst `hig_audit_test`.

void main() {
  final light = AppTheme.light('#006837');
  final dark = AppTheme.dark('#006837');

  test('het thema draagt de stickerextensie', () {
    final design = light.extension<AssistjeDesign>()!;

    expect(design.dark, isFalse);
    expect(design.shadow(StickerLift.card), isNotEmpty);
  });

  test('donker: opgetilde clubkleur, donkergroene vlakken, lichte letters', () {
    final t = dark.extension<AssistjeTokens>()!;

    expect(dark.brightness, Brightness.dark);
    expect(dark.colorScheme.primary, const Color(0xFF13EC86));
    expect(dark.colorScheme.onPrimary, const Color(0xFF000000));
    expect(t.surface, const Color(0xFF2E3F35));
    expect(t.sunken, StripedBackground.groundDark);
    expect(t.ink, AssistjeDesign.paper);
  });

  test('inkOn: inkt op een sticker, licht op een donker vlak', () {
    for (final fill in [
      Colors.white,
      AssistjeDesign.sun,
      AssistjeDesign.grass,
      AssistjeDesign.chosenAbsent,
    ]) {
      expect(AssistjeDesign.inkOn(fill), AssistjeDesign.ink);
    }
    final t = dark.extension<AssistjeTokens>()!;
    expect(AssistjeDesign.inkOn(t.surface), AssistjeDesign.paper);
    expect(AssistjeDesign.inkOn(t.raised), AssistjeDesign.paper);
  });

  testWidgets('een gele kaart houdt in het donker de lichte kleuren', (
    tester,
  ) async {
    late AssistjeTokens onCard;
    late AssistjeTokens onTinted;
    Widget probe(ValueChanged<AssistjeTokens> seen) => Builder(
      builder: (context) {
        seen(AssistjeTokens.of(context));
        return const SizedBox();
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: dark,
        home: Column(
          children: [
            AppCard(child: probe((t) => onCard = t)),
            AppCard(
              tint: AssistjeDesign.sun,
              child: probe((t) => onTinted = t),
            ),
          ],
        ),
      ),
    );

    expect(onCard.ink, AssistjeDesign.paper);
    expect(onTinted.ink, AssistjeDesign.ink);
  });
}
