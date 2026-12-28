import 'dart:async';
import 'dart:math' as math;

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/event/presentation/widgets/light_team_mark.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'live_fixtures.dart';

// Live volgen in de nieuwe stijl (vogels3 `Pages/Player/EventDetail.tsx`,
// `Components/LiveReactions.tsx`): het veld als scorebord, en een tijdlijn
// zonder losse smiley of prullenbak waarin de hele regel een sheet opent.

Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  bool manager = false,
  Map<String, dynamic>? live,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [LiveFixtures.membership(manager: manager)],
    setup: (http) {
      http.on(
        LiveFixtures.get,
        200,
        live ?? LiveFixtures.response(canManage: manager),
      );
      setup?.call(http);
    },
  );
  unawaited(container.read(routerProvider).push('/events/412/live'));
  await pumpUntilFound(tester, find.byKey(const ValueKey('live-screen')));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _close(WidgetTester tester, ProviderContainer container) async {
  container.read(routerProvider).pop();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('het veld als scorebord: twee tegels en de klok eronder', (
    tester,
  ) async {
    final (container, _) = await _open(tester);

    expect(_key('match-field'), findsOneWidget);
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: _key('match-field-home'),
              matching: find.byType(Text),
            ),
          )
          .data,
      '1',
    );
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: _key('match-field-away'),
              matching: find.byType(Text),
            ),
          )
          .data,
      '0',
    );
    expect(_key('match-field-kickoff'), findsNothing);
    // De klok in minuten en seconden (bord Wedstrijd: `67:12`).
    expect(tester.widget<Text>(_key('match-field-above')).data, '12:00');
    // De tegenstander zonder logo: initialen.
    expect(
      find.descendant(
        of: _key('match-field-opponent'),
        matching: find.text('DB'),
      ),
      findsOneWidget,
    );
    expect(find.text('6 kijken mee'), findsOneWidget);

    await _close(tester, container);
  });

  testWidgets('doelpunt: "Assistje" in plaats van "Voorzet"', (tester) async {
    final (container, _) = await _open(tester);

    expect(
      find.descendant(
        of: _key('live-item-g1834'),
        matching: find.text('Assistje: Sem de Wit · 1–0'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Voorzet'), findsNothing);

    await _close(tester, container);
  });

  testWidgets('speler: de regel opent de sheet, zonder Verwijderen', (
    tester,
  ) async {
    final (container, http) = await _open(
      tester,
      setup: (http) => http.on(LiveFixtures.post('reactions'), 200, {
        'data': {
          'reactions': {
            'c1840': [
              {'emoji': '👏', 'count': 1, 'mine': true},
            ],
          },
        },
      }),
    );

    // Geen losse icoontjes naast de regel.
    expect(_key('live-react-g1834'), findsNothing);
    expect(_key('live-delete-g1834'), findsNothing);

    await _tap(tester, _key('live-row-c1840'));
    expect(_key('live-item-sheet'), findsOneWidget);
    expect(
      tester.widget<Text>(_key('live-item-sheet-title')).data,
      "33' Sem de Wit",
    );
    expect(_key('live-emoji-👏'), findsOneWidget);
    expect(_key('live-item-delete'), findsNothing);

    await _tap(tester, _key('live-emoji-👏'));
    expect(_key('live-item-sheet'), findsNothing);
    expect(http.requestsTo(LiveFixtures.post('reactions')), hasLength(1));
    expect(find.text('👏 1'), findsOneWidget);

    await _close(tester, container);
  });

  testWidgets('gekozen is plat: je eigen duimpje en emoji zonder schaduw, '
      'een ander duimpje met', (tester) async {
    final (container, _) = await _open(
      tester,
      live: LiveFixtures.response(
        reactions: {
          'g1834': [
            {'emoji': '🔥', 'count': 4, 'mine': true},
            {'emoji': '👏', 'count': 2, 'mine': false},
          ],
        },
      ),
    );
    BoxDecoration face(Finder of) =>
        tester
                .widget<Container>(
                  find
                      .descendant(of: of, matching: find.byType(Container))
                      .first,
                )
                .decoration!
            as BoxDecoration;

    final mine = face(_key('live-reaction-g1834-🔥'));
    expect(mine.color, AssistjeDesign.sun);
    expect(mine.boxShadow ?? const <BoxShadow>[], isEmpty);
    expect(face(_key('live-reaction-g1834-👏')).boxShadow, isNotEmpty);

    await _tap(tester, _key('live-row-g1834'));
    expect(_key('live-item-sheet'), findsOneWidget);
    final picked = face(_key('live-emoji-🔥'));
    expect((picked.border! as Border).top.color, AssistjeDesign.ink);
    expect(picked.boxShadow ?? const <BoxShadow>[], isEmpty);

    await _close(tester, container);
  });

  testWidgets('een duimpje onder de regel telt direct', (tester) async {
    final (container, http) = await _open(
      tester,
      setup: (http) => http.on(LiveFixtures.post('reactions'), 200, {
        'data': {'reactions': <String, dynamic>{}},
      }),
    );

    await _tap(tester, _key('live-reaction-g1834-🔥'));
    // Geen sheet: het duimpje doet alleen zichzelf.
    expect(_key('live-item-sheet'), findsNothing);
    expect(http.requestsTo(LiveFixtures.post('reactions')), hasLength(1));

    await _close(tester, container);
  });

  testWidgets('trainer: Verwijderen in de sheet haalt de regel weg', (
    tester,
  ) async {
    final (container, http) = await _open(
      tester,
      manager: true,
      setup: (http) => http.on(
        'DELETE ${LiveFixtures.event}/cards/1840',
        200,
        LiveFixtures.response(canManage: true, cards: const []),
      ),
    );

    expect(_key('live-delete-c1840'), findsNothing);

    await _tap(tester, _key('live-row-c1840'));
    expect(_key('live-item-sheet'), findsOneWidget);
    expect(_key('live-item-delete'), findsOneWidget);

    await _tap(tester, _key('live-item-delete'));
    await _tap(tester, _key('live-confirm-ok'));
    expect(
      http.requestsTo('DELETE ${LiveFixtures.event}/cards/1840'),
      hasLength(1),
    );
    expect(_key('live-item-c1840'), findsNothing);

    await _close(tester, container);
  });

  group('bord Wedstrijd (licht)', () {
    // 1–1: wij thuis scoren eerst, daarna De Buren.
    Map<String, dynamic> equaliser() => LiveFixtures.response(
      awayScore: 1,
      goals: [
        LiveFixtures.goal(),
        LiveFixtures.goal(
          id: 1845,
          minute: 31,
          type: 'opponent_goal',
          scorer: null,
          assist: null,
        ),
      ],
    );

    testWidgets('het bordje staat 2° scheef, onze tegel is zon-geel', (
      tester,
    ) async {
      final (container, _) = await _open(tester, live: equaliser());

      final board = tester.widget<Transform>(_key('match-field-board'));
      final m = board.transform;
      final degrees = math.atan2(m.entry(1, 0), m.entry(0, 0)) * 180 / math.pi;
      expect(degrees, closeTo(-2, 0.01));
      // Wij spelen thuis: de linkertegel is van ons.
      expect(
        tester.widget<TiltedTile>(_key('match-field-home')).fill,
        AssistjeDesign.sun,
      );
      expect(
        tester.widget<TiltedTile>(_key('match-field-away')).fill,
        Colors.white,
      );
      // 54×64 als minimum (het testfont is breder dan Archivo Black).
      final tile = tester.getSize(_key('match-field-home'));
      expect(tile.height, 64);
      expect(tile.width, greaterThanOrEqualTo(54));

      await _close(tester, container);
    });

    testWidgets('de ploegen zijn hetzelfde merk als op het wedstrijddetail; '
        'de naam groeit tot 1,6×', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final (container, _) = await _open(tester, live: equaliser());

      expect(find.byType(LightTeamMark), findsNWidgets(2));
      final own = find.ancestor(
        of: _key('match-field-own'),
        matching: find.byType(LightTeamMark),
      );
      expect(
        tester.getSize(_key('match-field-own')),
        const Size.square(LightTeamMark.size),
      );
      final name = tester.widget<LightTeamMark>(own).name.toUpperCase();
      final context = tester.element(
        find.descendant(of: own, matching: find.text(name)),
      );
      expect(MediaQuery.textScalerOf(context).scale(10), 16);

      await _close(tester, container);
    });

    testWidgets('de klok is zwart met groene cijfers', (tester) async {
      final (container, _) = await _open(tester);

      final clock = tester.widget<Container>(_key('live-clock'));
      expect((clock.decoration! as BoxDecoration).color, AssistjeDesign.ink);
      final digits = tester.widget<Text>(_key('match-field-above'));
      expect(digits.data, '12:00');
      expect(digits.style!.color, AssistjeDesign.grass);
      // Het zwarte LIVE-label naast de wedstrijd.
      expect(_key('live-chip'), findsOneWidget);
      expect(find.text('Test Team - De Buren'), findsOneWidget);

      await _close(tester, container);
    });

    testWidgets('tijdlijn: stickers, de tegengoal roze', (tester) async {
      final (container, _) = await _open(tester, live: equaliser());

      expect(find.text('TIJDLIJN'), findsOneWidget);
      Color? fill(String itemKey) =>
          (tester
                      .widget<AnimatedContainer>(_key('live-item-$itemKey'))
                      .decoration!
                  as BoxDecoration)
              .color;
      List<BoxShadow>? shadow(String itemKey) =>
          (tester
                      .widget<AnimatedContainer>(_key('live-item-$itemKey'))
                      .decoration!
                  as BoxDecoration)
              .boxShadow;

      expect(fill('g1845'), AssistjeDesign.chosenAbsent);
      expect(fill('g1834'), isNot(AssistjeDesign.chosenAbsent));
      expect(
        find.descendant(
          of: _key('live-item-g1845'),
          matching: find.text('Tegendoelpunt'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _key('live-item-g1845'),
          matching: find.text('De Buren · 1–1'),
        ),
        findsOneWidget,
      );
      // Tikbaar (reageren) = schaduw van 4.
      expect(shadow('g1834')!.single.offset, const Offset(0, 3));

      await _close(tester, container);
    });

    testWidgets('niets kunnen doen = rand zonder schaduw', (tester) async {
      final (container, _) = await _open(
        tester,
        live: LiveFixtures.response(canReact: false),
      );

      final box =
          tester.widget<AnimatedContainer>(_key('live-item-g1834')).decoration!
              as BoxDecoration;
      expect(box.boxShadow, isEmpty);
      expect(box.border, isNotNull);
      expect(_key('live-row-g1834'), findsNothing);

      await _close(tester, container);
    });

    testWidgets('geen momenten: Daan zegt het', (tester) async {
      final (container, _) = await _open(
        tester,
        live: LiveFixtures.response(
          goals: const [],
          subs: const [],
          cards: const [],
          moments: const [],
          reactions: const <String, dynamic>{},
        ),
      );

      expect(
        find.descendant(
          of: _key('live-timeline-empty'),
          matching: find.byType(DaanBubble),
        ),
        findsOneWidget,
      );

      await _close(tester, container);
    });
  });
}
