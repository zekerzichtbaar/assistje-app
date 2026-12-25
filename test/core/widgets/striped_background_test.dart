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
  group('grond', () {
    testWidgets('licht: effen warm grijs, Scaffold doorzichtig, grond onder '
        'de pagina', (tester) async {
      await tester.pumpWidget(_app(dark: false));

      final theme = AppTheme.light(_hex);
      expect(theme.scaffoldBackgroundColor, Colors.transparent);
      expect(
        theme.extension<AssistjeTokens>()!.sunken,
        const Color(0xFFF1EEE7),
      );
      final stripes = find.byKey(const ValueKey('striped-background'));
      expect(stripes, findsOneWidget);
      // Effen, zonder maaibanen.
      expect(tester.widget<ColoredBox>(stripes).color, const Color(0xFFF1EEE7));
      // De lijst ligt óp de grond.
      expect(
        find.descendant(of: stripes, matching: find.byKey(const Key('list'))),
        findsOneWidget,
      );
    });

    testWidgets('scrollen schuift de grond niet mee', (tester) async {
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

    testWidgets('donker: dezelfde grond in donkergroen', (tester) async {
      await tester.pumpWidget(_app(dark: true));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('striped-background')), findsWidgets);
      expect(AppTheme.dark(_hex).scaffoldBackgroundColor, Colors.transparent);
    });

    testWidgets('een gepusht scherm krijgt ook de grond', (tester) async {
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
    test('rand 1,5, ronding 18/14, schaduw 3/2/1 recht naar beneden', () {
      const light = AssistjeDesign(dark: false);
      expect(AssistjeDesign.stickerBorder, 1.5);
      expect(AssistjeDesign.cardRadius, 18);
      expect(AssistjeDesign.buttonRadius, 14);
      expect(light.shadow(StickerLift.card).single.offset, const Offset(0, 3));
      expect(
        light.shadow(StickerLift.button).single.offset,
        const Offset(0, 2),
      );
      expect(light.shadow(StickerLift.dot).single.offset, const Offset(0, 1));
      expect(light.shadow(StickerLift.card).single.blurRadius, 0);
      expect(light.pressedOffset(StickerLift.button), const Offset(0, 2));
    });

    test('donker: dezelfde schaduw en dezelfde afstand', () {
      const dark = AssistjeDesign(dark: true);
      const light = AssistjeDesign(dark: false);
      for (final lift in StickerLift.values) {
        expect(dark.shadow(lift), light.shadow(lift));
        expect(dark.pressedOffset(lift), light.pressedOffset(lift));
      }
    });

    for (final dark in [false, true]) {
      testWidgets(
        'ronding van kaart en knop 18 en 14 (${dark ? 'donker' : 'licht'})',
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
          final card = BorderRadius.circular(AssistjeDesign.cardRadius);
          final button = BorderRadius.circular(AssistjeDesign.buttonRadius);
          BorderRadiusGeometry shapeOf(String text) =>
              (tester
                          .widget<Material>(
                            find
                                .ancestor(
                                  of: find.text(text),
                                  matching: find.byType(Material),
                                )
                                .first,
                          )
                          .shape!
                      as RoundedRectangleBorder)
                  .borderRadius;
          expect(shapeOf('Kaart'), card);
          expect(shapeOf('Eigen ronding'), BorderRadius.circular(10));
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
        },
      );
    }

    testWidgets('AppCard: inkrand zonder schaduw, ook als hij tikbaar is', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(_hex),
          home: const Scaffold(
            body: Column(
              children: [
                AppCard(key: Key('tik'), onTap: _noop, child: Text('Tik')),
                AppCard(key: Key('info'), child: Text('Info')),
              ],
            ),
          ),
        ),
      );

      // Nergens een schaduw: die is voor knoppen.
      for (final key in ['tik', 'info']) {
        final shadows = tester
            .widgetList<DecoratedBox>(
              find.descendant(
                of: find.byKey(Key(key)),
                matching: find.byType(DecoratedBox),
              ),
            )
            .map((box) => box.decoration)
            .whereType<BoxDecoration>()
            .expand((d) => d.boxShadow ?? const <BoxShadow>[]);
        expect(shadows, isEmpty, reason: key);
      }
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

void _noop() {}
