import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/duties/presentation/widgets/duties_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'duties_fixtures.dart';

const _overview = 'GET /teams/3/duty-overview';

Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  String role = 'player',
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [ApiFixtures.membership(role: role, hasDuties: true)],
    setup: (http) {
      http.on(_overview, 200, DutiesFixtures.overview());
      setup?.call(http);
    },
  );
  unawaited(container.read(routerProvider).push(AppRoutes.dutyOverview));
  await pumpUntilFound(
    tester,
    find.byKey(const ValueKey('duty-overview-screen')),
  );
  await tester.pumpAndSettle();
  return (container, backend.http);
}

String _path(ProviderContainer c) => c.read(routerProvider).state.uri.path;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('eigen beurten eerst, dan per dienst gepland en groepen', (
    tester,
  ) async {
    await _open(tester);

    expect(currentTitle(tester), 'Diensten');
    final mine = find.byKey(const ValueKey('duty-overview-mine'));
    expect(
      find.descendant(of: mine, matching: find.textContaining('JOUW BEURTEN')),
      findsOneWidget,
    );
    // Jouw beurten: het diensttype voorop, met waarbij (de datum staat in
    // het datumblok).
    expect(
      find.descendant(of: mine, matching: find.text('Rijden')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: mine, matching: find.text('Kraaien 1 – Vogels 3')),
      findsOneWidget,
    );

    // Per type: de namen, "Jij" en "en nog" naar de agenda.
    final rijden = find.byKey(const ValueKey('duty-overview-type-3'));
    expect(
      find.descendant(
        of: rijden,
        matching: find.text('Sam de Vries, Bram Visser'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: rijden, matching: find.text('JIJ')),
      findsOneWidget,
    );
    expect(find.text('En nog 9 — zie de agenda'), findsOneWidget);

    // Groepsdienst: Gepland + Groepen, een gedane beurt zonder wedstrijd.
    final kantine = find.byKey(const ValueKey('duty-overview-type-4'));
    await tester.ensureVisible(kantine);
    expect(
      find.descendant(of: kantine, matching: find.text('GEPLAND')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: kantine, matching: find.text('GROEPEN')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: kantine, matching: find.text('GEDAAN')),
      findsOneWidget,
    );
    expect(find.text('Sleutel ophalen'), findsOneWidget);
    expect(find.text('Bram Visser, Sam de Vries'), findsOneWidget);
    expect(find.text('Nog niemand ingedeeld'), findsOneWidget);
  });

  testWidgets('een beurt bij een wedstrijd opent de wedstrijd', (tester) async {
    final (container, _) = await _open(tester);

    await _tap(tester, find.byKey(const ValueKey('duty-overview-mine-120')));
    expect(_path(container), '/events/812');
  });

  testWidgets('"en nog" gaat naar de agenda', (tester) async {
    final (container, _) = await _open(tester);

    await _tap(tester, find.byKey(const ValueKey('duty-overview-type-3-more')));
    expect(_path(container), AppRoutes.agenda);
  });

  testWidgets('niets voor jou, en geen diensten', (tester) async {
    await _open(
      tester,
      role: 'spectator',
      setup: (http) =>
          http.on(_overview, 200, DutiesFixtures.overview(mine: const [])),
    );
    expect(find.text('Je staat nergens op ingepland.'), findsOneWidget);
  });

  testWidgets('leeg: nog geen diensten gepland', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on(
        _overview,
        200,
        DutiesFixtures.overview(mine: const [], duties: const []),
      ),
    );
    expect(find.byKey(const ValueKey('duty-overview-empty')), findsOneWidget);
    expect(find.text('Er staan nog geen diensten gepland.'), findsOneWidget);
  });

  testWidgets('fout bij laden, opnieuw proberen', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(_overview, 500, {'message': 'Server error'}),
    );
    expect(find.byKey(const ValueKey('duty-overview-error')), findsOneWidget);

    http.on(_overview, 200, DutiesFixtures.overview());
    await _tap(tester, find.byKey(const ValueKey('duty-overview-retry')));
    expect(find.byKey(const ValueKey('duty-overview-mine')), findsOneWidget);
  });

  testWidgets('trekken om te verversen haalt opnieuw op', (tester) async {
    final (_, http) = await _open(tester);
    final before = http.requestsTo(_overview).length;

    await tester.fling(
      find.byKey(const ValueKey('duty-overview-mine')),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(http.requestsTo(_overview).length, before + 1);
  });

  group('Meer-tab: Diensten alleen met has_duties, niet voor de trainer', () {
    Future<List<String>> menu(
      WidgetTester tester,
      Map<String, dynamic> membership,
    ) async {
      await pumpSignedIn(tester, teams: [membership]);
      await openMenu(tester);
      return visibleMenuItems(tester);
    }

    testWidgets('speler met diensten', (tester) async {
      final items = await menu(tester, ApiFixtures.membership(hasDuties: true));
      expect(items, contains('menu-dutyOverview'));
      // Direct na Team, als `navItems.ts`.
      expect(
        items.indexOf('menu-dutyOverview'),
        items.indexOf('menu-team') + 1,
      );
    });

    testWidgets('toeschouwer met diensten', (tester) async {
      final items = await menu(
        tester,
        ApiFixtures.membership(role: 'spectator', hasDuties: true),
      );
      expect(items, contains('menu-dutyOverview'));
    });

    testWidgets('speler zonder diensten', (tester) async {
      final items = await menu(tester, ApiFixtures.membership());
      expect(items, isNot(contains('menu-dutyOverview')));
    });

    testWidgets('trainer heeft het beheer, niet het overzicht', (tester) async {
      final items = await menu(
        tester,
        ApiFixtures.membership(role: 'trainer', hasDuties: true),
      );
      expect(items, contains('menu-duties'));
      expect(items, isNot(contains('menu-dutyOverview')));
    });

    testWidgets('de rij opent het overzicht', (tester) async {
      final (container, _) = await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership(hasDuties: true)],
        setup: (http) => http.on(_overview, 200, DutiesFixtures.overview()),
      );
      await openMenu(tester);
      await _tap(tester, find.byKey(const ValueKey('menu-dutyOverview')));
      expect(_path(container), AppRoutes.dutyOverview);
      expect(
        find.byKey(const ValueKey('duty-overview-screen')),
        findsOneWidget,
      );
    });
  });

  testWidgets('donker: leeg toont de getekende vlag en één regel', (
    tester,
  ) async {
    final (container, _) = await _open(
      tester,
      setup: (http) => http.on(
        _overview,
        200,
        DutiesFixtures.overview(mine: const [], duties: const []),
      ),
    );
    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('duty-overview-empty')), findsOneWidget);
    expect(find.byType(EmptyState), findsNothing);
    final flag = tester.widget<Glyph>(
      find.byKey(const ValueKey('duty-overview-empty-glyph')),
    );
    expect(flag.name, GlyphName.flag);
    expect(flag.size, 48);
    expect(find.text('Er staan nog geen diensten gepland.'), findsOneWidget);
    expect(find.text('Nog geen diensten'), findsNothing);
    await container.read(themeModeProvider.notifier).set(ThemeMode.light);
    await tester.pumpAndSettle();
  });

  group('diensten-overzicht (licht)', () {
    Finder key(String key) => find.byKey(ValueKey(key));
    Finder inside(String parent, Finder finder) =>
        find.descendant(of: key(parent), matching: finder);

    AppCard card(WidgetTester tester, String k) =>
        tester.widget<AppCard>(key(k));

    testWidgets('zijmarge 18, 14 tussen de blokken, koppen in smalle '
        'hoofdletters met het aantal als zwart pilletje', (tester) async {
      await _open(tester);
      final width = tester.getSize(key('duty-overview-screen')).width;

      final mine = tester.getRect(key('duty-overview-mine'));
      expect(mine.left, 18);
      expect(mine.right, width - 18);
      expect(tester.getRect(key('duty-overview-type-3')).top - mine.bottom, 14);

      // Kop "Jouw beurten" = DutiesSectionTitle met het aantal.
      final title = tester.widget<DutiesSectionTitle>(
        inside('duty-overview-mine', find.byType(DutiesSectionTitle)),
      );
      expect(title.title, 'Jouw beurten');
      expect(title.count, 1);
      expect(inside('duty-overview-mine', key('duties-count')), findsOneWidget);

      // Een dienst: de tekening en de naam als blokkop, zonder kaart.
      expect(
        inside('duty-overview-type-3', key('duty-overview-type-3-glyph')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<DutiesSectionTitle>(
              inside('duty-overview-type-3', find.byType(DutiesSectionTitle)),
            )
            .title,
        'Rijden',
      );
      expect(find.byType(SectionCard), findsNothing);

      // Kopjes binnen een dienst: smalle hoofdletters in inkt, niet grijs.
      final planned = tester.widget<Text>(find.text('GEPLAND'));
      expect(planned.style?.fontFamily, DesignType.cond().fontFamily);
      expect(planned.style?.color, AssistjeDesign.ink);
      expect(planned.style?.fontSize, 12);
    });

    testWidgets('beurten als stickers: datumblok met perzik band, jouw '
        'beurt zon-geel, "Jij" erop, schaduw alleen als je doortikt', (
      tester,
    ) async {
      await _open(tester);

      // Jouw beurt: zon-geel, tikbaar (wedstrijd), dus met schaduw.
      final mine = card(tester, 'duty-overview-mine-120');
      expect(mine.tint, AssistjeDesign.sun);
      expect(mine.lifted, isTrue);
      expect(mine.onTap, isNotNull);
      final band = tester.widget<Container>(
        inside('duty-overview-mine-120', key('duties-date-block-band')),
      );
      expect((band.decoration! as BoxDecoration).color, AssistjeDesign.peach);
      expect(inside('duty-overview-mine-120', find.text('8')), findsOneWidget);
      expect(
        inside('duty-overview-mine-120', find.byType(YouTag)),
        findsNothing,
      );
      // VoiceOver leest de datum van het blok.
      expect(find.bySemanticsLabel(RegExp('zo 8 nov')), findsWidgets);

      // Bij een dienst: wit, met het scheve "Jij" als jij erbij bent.
      final row = card(tester, 'duty-overview-type-3-120');
      expect(row.tint, isNull);
      expect(row.lifted, isTrue);
      final you = tester.widget<YouTag>(
        inside('duty-overview-type-3-120', find.byType(YouTag)),
      );
      expect(you.label, 'Jij');
      expect(you.fill, AssistjeDesign.sun);

      // Zonder wedstrijd valt er niets te tikken: rand zonder schaduw.
      await tester.ensureVisible(key('duty-overview-type-4-140'));
      final quiet = card(tester, 'duty-overview-type-4-140');
      expect(quiet.lifted, isFalse);
      expect(quiet.onTap, isNull);
      final done = tester.widget<Container>(
        inside('duty-overview-type-4-140', key('duty-overview-done')),
      );
      final doneDecoration = done.decoration! as BoxDecoration;
      expect(doneDecoration.color, AssistjeDesign.grass);
      expect(doneDecoration.boxShadow, isNull);
    });

    testWidgets('"en nog" is een stickerknop met schaduw en een tikvlak van '
        '44', (tester) async {
      await _open(tester);
      final more = key('duty-overview-type-3-more');
      expect(tester.widget(more), isA<DutiesStickerButton>());
      expect(tester.getSize(more).height, greaterThanOrEqualTo(44));
      final face = find.descendant(
        of: more,
        matching: find.byType(AnimatedContainer),
      );
      expect(tester.getSize(face).height, 40);
      final decoration =
          tester.widget<AnimatedContainer>(face).decoration! as BoxDecoration;
      expect(decoration.boxShadow, isNotEmpty);
      expect(find.text('En nog 9 — zie de agenda'), findsOneWidget);
    });

    testWidgets('groepen: één kaart zonder schaduw, jouw groep zon-geel met '
        '"Jij" en zonder stippellijn ernaast', (tester) async {
      await _open(tester);
      final mineGroup = key('duty-overview-group-11');
      await tester.ensureVisible(key('duty-overview-group-12'));

      final groups = find.ancestor(
        of: mineGroup,
        matching: find.byType(AppCard),
      );
      expect(tester.widget<AppCard>(groups.first).lifted, isFalse);
      final decoration =
          tester.widget<Container>(mineGroup).decoration! as BoxDecoration;
      expect(decoration.color, AssistjeDesign.sun);
      expect(decoration.boxShadow, isNull);
      expect(
        tester
            .widget<YouTag>(
              find.descendant(of: mineGroup, matching: find.byType(YouTag)),
            )
            .fill,
        Colors.white,
      );
      // Twee groepen, de eerste is van jou: geen stippellijn ertussen.
      expect(
        find.descendant(
          of: groups.first,
          matching: find.byType(StickerDivider),
        ),
        findsNothing,
      );
      expect(find.text('Nog niemand ingedeeld'), findsOneWidget);
    });

    testWidgets('niets voor jou: Daan zegt het', (tester) async {
      await _open(
        tester,
        setup: (http) =>
            http.on(_overview, 200, DutiesFixtures.overview(mine: const [])),
      );
      final empty = key('duty-overview-mine-empty');
      expect(tester.widget(empty), isA<DaanBubble>());
      expect(
        find.descendant(
          of: empty,
          matching: find.text(
            'Je staat nergens op '
            'ingepland.',
          ),
        ),
        findsOneWidget,
      );
      // Zonder beurten ook geen aantal.
      expect(inside('duty-overview-mine', key('duties-count')), findsNothing);
    });

    testWidgets('geen diensten: Daan in de lege staat', (tester) async {
      await _open(
        tester,
        setup: (http) => http.on(
          _overview,
          200,
          DutiesFixtures.overview(mine: const [], duties: const []),
        ),
      );
      expect(tester.widget(key('duty-overview-empty')), isA<EmptyState>());
      expect(key('empty-state-daan'), findsOneWidget);
      expect(find.text('Nog geen diensten'), findsOneWidget);
      expect(find.text('Er staan nog geen diensten gepland.'), findsOneWidget);
    });

    testWidgets('niets gepland bij een dienst: een kaart zonder schaduw', (
      tester,
    ) async {
      await _open(
        tester,
        setup: (http) => http.on(
          _overview,
          200,
          DutiesFixtures.overview(
            duties: [
              {
                'id': 9,
                'name': 'Wassen',
                'icon': 'tshirt',
                'mode': 'individual',
                'upcoming': <Object>[],
                'upcoming_total': 0,
                'groups': <Object>[],
              },
            ],
          ),
        ),
      );
      final empty = card(tester, 'duty-overview-type-9-empty');
      expect(empty.lifted, isFalse);
      expect(find.text('Nog niets gepland.'), findsOneWidget);
      expect(key('duty-overview-type-9-more'), findsNothing);
    });

    testWidgets('donker houdt de oude vorm', (tester) async {
      final (container, _) = await _open(tester);
      await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
      await tester.pumpAndSettle();

      expect(tester.getRect(key('duty-overview-mine')).left, 12);
      expect(find.byType(DutiesCard), findsWidgets);
      expect(find.byType(DutiesSectionTitle), findsNothing);
      expect(find.byType(YouTag), findsNothing);
      expect(find.byType(DutiesDateBlock), findsNothing);
      expect(find.text('JOUW BEURTEN'), findsOneWidget);
      expect(find.text('zo 8 nov · Kraaien 1 – Vogels 3'), findsWidgets);
      expect(inside('duty-overview-type-3', find.text('Jij')), findsOneWidget);
      await tester.ensureVisible(key('duty-overview-type-4'));
      expect(find.text('zo 8 nov · Sleutel ophalen'), findsOneWidget);
      expect(
        inside('duty-overview-type-4', find.text('gedaan')),
        findsOneWidget,
      );

      await container.read(themeModeProvider.notifier).set(ThemeMode.light);
      await tester.pumpAndSettle();
    });
  });
}
