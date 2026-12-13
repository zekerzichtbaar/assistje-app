import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/profile/presentation/widgets/settings_group.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _hex = '#006837';

/// Een gepusht scherm met een lange, scrollende lijst.
Widget _app({required bool dark}) => MaterialApp(
  theme: AppTheme.light(_hex),
  darkTheme: AppTheme.dark(_hex),
  themeMode: dark ? ThemeMode.dark : ThemeMode.light,
  home: Scaffold(
    body: ListView(
      key: const ValueKey('list'),
      children: [
        for (var i = 0; i < 60; i++)
          SizedBox(height: 60, child: Text('Rij $i')),
      ],
    ),
  ),
);

void main() {
  group('maaibanen', () {
    testWidgets('licht: crème grond, Scaffold doorzichtig, banen onder de '
        'pagina', (tester) async {
      await tester.pumpWidget(_app(dark: false));

      final theme = AppTheme.light(_hex);
      expect(theme.scaffoldBackgroundColor, Colors.transparent);
      expect(
        theme.extension<AssistjeTokens>()!.sunken,
        const Color(0xFFF6F1E1),
      );
      final stripes = find.byKey(const ValueKey('striped-background'));
      expect(stripes, findsOneWidget);
      // De lijst ligt óp de banen.
      expect(
        find.descendant(of: stripes, matching: find.byKey(const Key('list'))),
        findsOneWidget,
      );
    });

    testWidgets('scrollen schuift de banen niet mee', (tester) async {
      await tester.pumpWidget(_app(dark: false));
      final stripes = find.byKey(const ValueKey('striped-background'));
      final before = tester.getRect(stripes);
      final rowBefore = tester.getTopLeft(find.text('Rij 9'));

      await tester.drag(find.byKey(const Key('list')), const Offset(0, -300));
      await tester.pumpAndSettle();

      // De inhoud is verschoven, de grond niet: hij vult het scherm.
      expect(tester.getTopLeft(find.text('Rij 9')).dy, lessThan(rowBefore.dy));
      expect(tester.getRect(stripes), before);
      expect(
        before,
        Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio,
      );
    });

    testWidgets('donker: geen banen, de effen donkere grond', (tester) async {
      await tester.pumpWidget(_app(dark: true));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('striped-background')), findsNothing);
      final theme = AppTheme.dark(_hex);
      expect(
        theme.scaffoldBackgroundColor,
        theme.extension<AssistjeTokens>()!.sunken,
      );
    });

    testWidgets('een gepusht scherm krijgt ook de banen', (tester) async {
      await tester.pumpWidget(_app(dark: false));
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      // ignore: unawaited_futures
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Gepusht')),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.ancestor(
          of: find.text('Gepusht'),
          matching: find.byKey(const ValueKey('striped-background')),
        ),
        findsOneWidget,
      );
    });
  });

  group('stickermaten uit één bron', () {
    test('rand 1,5, ronding 18/14, schaduw 4/3/2 naar rechtsonder', () {
      const light = AssistjeDesign(dark: false);
      expect(AssistjeDesign.stickerBorder, 1.5);
      expect(AssistjeDesign.cardRadius, 18);
      expect(AssistjeDesign.buttonRadius, 14);
      expect(light.shadow(StickerLift.card).single.offset, const Offset(4, 4));
      expect(
        light.shadow(StickerLift.button).single.offset,
        const Offset(3, 3),
      );
      expect(light.shadow(StickerLift.dot).single.offset, const Offset(2, 2));
      expect(light.shadow(StickerLift.card).single.blurRadius, 0);
      expect(light.pressedOffset(StickerLift.button), const Offset(3, 3));
    });

    test('donker: geen schaduw en niet schuiven', () {
      const dark = AssistjeDesign(dark: true);
      expect(dark.shadow(StickerLift.card), isEmpty);
      expect(dark.pressedOffset(StickerLift.card), Offset.zero);
    });

    for (final dark in [false, true]) {
      testWidgets(
        'ronding van kaart en knop: ${dark ? 'donker 16 en 12' : 'licht 18 en 14'}',
        (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: dark ? AppTheme.dark(_hex) : AppTheme.light(_hex),
              home: Scaffold(
                body: Column(
                  children: [
                    const AppCard(child: Text('Kaart')),
                    const AppCard(radius: 10, child: Text('Eigen ronding')),
                    PrimaryButton(label: 'Opslaan', onPressed: () {}),
                    SecondaryButton(label: 'Terug', onPressed: () {}),
                    const SettingsGroup(
                      label: 'Groep',
                      children: [Text('Rij')],
                    ),
                  ],
                ),
              ),
            ),
          );
          BorderRadius? of(String text) =>
              (tester
                              .widget<AnimatedContainer>(
                                find
                                    .ancestor(
                                      of: find.text(text),
                                      matching: find.byType(AnimatedContainer),
                                    )
                                    .first,
                              )
                              .decoration!
                          as BoxDecoration)
                      .borderRadius
                  as BorderRadius?;
          final card = BorderRadius.circular(dark ? 16 : 18);
          final button = BorderRadius.circular(dark ? 12 : 14);
          expect(of('Kaart'), card);
          expect(of('Eigen ronding'), BorderRadius.circular(10));
          expect(of('Opslaan'), button);
          expect(of('Terug'), button);
          // Ook het vlak zelf en de kaart van een groep rijen.
          final shape =
              tester
                      .widget<Material>(
                        find
                            .ancestor(
                              of: find.text('Kaart'),
                              matching: find.byType(Material),
                            )
                            .first,
                      )
                      .shape!
                  as RoundedRectangleBorder;
          expect(shape.borderRadius, card);
          expect(
            tester
                .widget<ClipRRect>(
                  find.ancestor(
                    of: find.text('Rij'),
                    matching: find.byType(ClipRRect),
                  ),
                )
                .borderRadius,
            card,
          );
          // Een kaart met een veld of kleurvlak: in donker 20.
          expect(AssistjeDesign(dark: dark).fieldCorner, dark ? 20 : 18);
        },
      );
    }

    testWidgets('AppCard: inkrand en schaduw; informerend zonder schaduw', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(_hex),
          home: const Scaffold(
            body: Column(
              children: [
                AppCard(key: Key('tik'), child: Text('Tik')),
                AppCard(key: Key('info'), lifted: false, child: Text('Info')),
              ],
            ),
          ),
        ),
      );

      List<BoxShadow> shadowOf(String key) {
        final box = tester.widget<AnimatedContainer>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(AnimatedContainer),
          ),
        );
        return (box.decoration! as BoxDecoration).boxShadow!;
      }

      expect(shadowOf('tik').single.offset, const Offset(4, 4));
      expect(shadowOf('info'), isEmpty);
      final material = tester.widget<Material>(
        find
            .descendant(
              of: find.byKey(const Key('tik')),
              matching: find.byType(Material),
            )
            .first,
      );
      final side = (material.shape! as RoundedRectangleBorder).side;
      expect(side.color, AssistjeDesign.ink);
      expect(side.width, AssistjeDesign.stickerBorder);
    });
  });
}
