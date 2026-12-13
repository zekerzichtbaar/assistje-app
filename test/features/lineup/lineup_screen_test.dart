import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/shell/floating_pills.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/lineup/data/models/lineup_models.dart';
import 'package:assistje/features/lineup/presentation/lineup_view.dart';
import 'package:assistje/features/lineup/presentation/widgets/field_painters.dart';
import 'package:assistje/features/lineup/presentation/widgets/lineup_field.dart';
import 'package:assistje/features/lineup/presentation/widgets/lineup_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'lineup_fixtures.dart';

Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  Map<String, dynamic>? lineup,
  bool editor = true,
  String variant = 'football',
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [LineupFixtures.membership(editor: editor, variant: variant)],
    setup: (http) {
      http
        ..on(
          LineupFixtures.get,
          200,
          lineup ?? LineupFixtures.response(variant: variant),
        )
        ..routes[LineupFixtures.patch] = LineupFixtures.echoSave(
          variant: variant,
        );
      setup?.call(http);
    },
  );
  unawaited(container.read(routerProvider).push('/events/412/lineup'));
  await pumpUntilFound(tester, find.byKey(const ValueKey('lineup-screen')));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Finder _key(String key) => find.byKey(ValueKey(key));

/// Het label van de deelknop (het deelicoon naast de bel).
String? _shareLabel(WidgetTester tester) =>
    tester.widget<ActionsPill>(find.byType(ActionsPill)).single?.label;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Lang genoeg vasthouden dat de [LongPressDraggable] meekomt, dan slepen.
Future<void> _drag(WidgetTester tester, Finder from, Finder to) async {
  final gesture = await tester.startGesture(tester.getCenter(from));
  await tester.pump(const Duration(milliseconds: 300));
  final target = tester.getCenter(to);
  await gesture.moveTo(target - const Offset(4, 4));
  await tester.pump();
  await gesture.moveTo(target);
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

List<Object?> _patchSlots(FakeHttpAdapter http) =>
    ((http.requestsTo(LineupFixtures.patch).last.body! as Map)['slots'] as List)
        .map((s) => '${(s as Map)['slot_code']}:${s['player_id']}')
        .toList();

void main() {
  // Eén widgettest per veldvariant: veld getekend door de juiste painter,
  // posities op de x/y-procenten uit `formation_slots`.
  final sports = <String, (Type, String, List<(String, int)>)>{
    'football': (FootballFieldPainter, 'football-pitch', [('GK', 11)]),
    'hockey': (HockeyFieldPainter, 'hockey-field', [('GK', 11)]),
    'korfball': (KorfballFieldPainter, 'korfball-field', [('A1', 37)]),
    'volleyball': (VolleyballFieldPainter, 'volleyball-court', [('P1', 37)]),
  };

  for (final MapEntry(key: variant, value: (type, painterKey, slots))
      in sports.entries) {
    testWidgets('$variant: veld en posities uit de API', (tester) async {
      await _open(
        tester,
        variant: variant,
        lineup: LineupFixtures.response(
          variant: variant,
          slots: slots,
          captain: null,
        ),
      );

      expect(currentTitle(tester), 'Opstelling tegen SV Merel 2');
      final field = _key('lineup-field-$painterKey');
      expect(field, findsOneWidget);
      expect(tester.widget<CustomPaint>(field).painter.runtimeType, type);

      final rect = tester.getRect(field);
      final formation =
          LineupFixtures.formationsByVariant[variant]!.values.first;
      for (final slot in formation) {
        final center = tester.getCenter(_key('lineup-slot-${slot['code']}'));
        expect(
          center.dx,
          moreOrLessEquals(
            rect.left + rect.width * (slot['x'] as int) / 100,
            epsilon: 1,
          ),
          reason: '${slot['code']} x',
        );
        expect(
          center.dy,
          moreOrLessEquals(
            rect.top + rect.height * (slot['y'] as int) / 100,
            epsilon: 1,
          ),
          reason: '${slot['code']} y',
        );
      }
      // De speler staat op zijn plek; lege plekken tonen het API-label.
      final (code, playerId) = slots.single;
      expect(
        find.descendant(
          of: _key('lineup-slot-$code'),
          matching: _key('lineup-player-$playerId'),
        ),
        findsOneWidget,
      );
      final empty = formation.firstWhere((s) => s['code'] != code);
      expect(
        find.descendant(
          of: _key('lineup-slot-${empty['code']}'),
          matching: find.text(empty['label'] as String),
        ),
        findsOneWidget,
      );
      // Formatiekiezer met de labels uit de API (segmenten: hoofdletters).
      for (final label in LineupFixtures.formationLabels[variant]!.values) {
        expect(find.text(label.toUpperCase()), findsOneWidget);
      }
    });
  }

  testWidgets('onbekende veldvariant: neutraal veld', (tester) async {
    await _open(
      tester,
      variant: 'handball',
      lineup: LineupFixtures.response(variant: 'handball'),
    );
    final field = _key('lineup-field-neutral');
    expect(field, findsOneWidget);
    expect(
      tester.widget<CustomPaint>(field).painter,
      isA<NeutralFieldPainter>(),
    );
    expect(_key('lineup-slot-GK'), findsOneWidget);
  });

  testWidgets('bank toont voornamen zonder positie, en gasten', (tester) async {
    await _open(tester);
    expect(find.text('BIJ DAAN OP DE BANK (2)'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('lineup-bench-player-60'),
        matching: find.text('Centrale verdediger'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: _key('lineup-bench-player-52'),
        matching: find.text('Gast · JO19-2'),
      ),
      findsOneWidget,
    );
    expect(_key('lineup-filled'), findsOneWidget);
    expect(find.text('2/6'), findsOneWidget);
  });

  testWidgets('kijkstand: gedeelde opstelling zonder bewerkknoppen', (
    tester,
  ) async {
    await _open(
      tester,
      editor: false,
      lineup: LineupFixtures.response(
        canEdit: false,
        publishedAt: '2026-10-11T19:02:11+02:00',
      ),
    );

    expect(find.text('WISSELSPELERS (2)'), findsOneWidget);
    expect(find.text('1-4-3-3'), findsOneWidget);
    expect(_key('lineup-formations'), findsNothing);
    expect(_key('lineup-share'), findsNothing);
    expect(_key('lineup-captain-badge'), findsOneWidget);
    // Lege plekken zijn in kijkstand gewoon gras.
    expect(find.text('CV'), findsNothing);
    expect(find.byType(DragTarget<Object>), findsNothing);

    // Tikken doet niets (geen selectie, geen verzoek).
    await _tap(tester, _key('lineup-player-37'));
    expect(_key('lineup-captain-toggle'), findsNothing);
  });

  testWidgets('403: nog niet gedeeld', (tester) async {
    await _open(
      tester,
      editor: false,
      setup: (http) => http.on(LineupFixtures.get, 403, {'message': 'Nee.'}),
    );
    expect(_key('lineup-not-shared'), findsOneWidget);
    expect(find.text('Nog niet gedeeld'), findsOneWidget);
    expect(currentTitle(tester), 'Opstelling');
  });

  testWidgets('404: ander team', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on(LineupFixtures.get, 404, {'message': 'Nee.'}),
    );
    expect(_key('lineup-not-found'), findsOneWidget);
  });

  testWidgets('laadfout met opnieuw proberen', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(LineupFixtures.get, 500, {'message': 'Kapot.'}),
    );
    expect(_key('lineup-error'), findsOneWidget);

    http.on(LineupFixtures.get, 200, LineupFixtures.response());
    await _tap(tester, _key('lineup-retry'));
    expect(_key('lineup-field-football-pitch'), findsOneWidget);
  });

  testWidgets('Daan tipt wie het langst op de bank zat, ook na het slepen', (
    tester,
  ) async {
    final response = LineupFixtures.response();
    (response['data'] as Map<String, dynamic>)['bench_minutes'] = [
      // Bram wacht het langst; Sam staat al op het veld, de gast telt niet.
      {
        'player_id': 60,
        'bench_minutes': 567,
        'minutes_played': 333,
        'matches_present': 10,
      },
      {
        'player_id': 37,
        'bench_minutes': 900,
        'minutes_played': 0,
        'matches_present': 10,
      },
    ];
    final (_, http) = await _open(tester, lineup: response);

    expect(_key('lineup-bench-tip'), findsOneWidget);
    expect(
      find.text(
        'Bram zat dit seizoen al 567 minuten naast me. Eens laten beginnen?',
      ),
      findsOneWidget,
    );

    // Tikken op de tip pakt Bram op, dan een plek: opgesteld, tip weg.
    await _tap(tester, _key('lineup-bench-tip'));
    await _tap(tester, _key('lineup-slot-CB'));
    expect(_patchSlots(http), ['GK:11', 'CB:60', 'ST:37']);
    expect(_key('lineup-bench-tip'), findsNothing);

    // Sam terug naar de bank: de tip komt terug, nu over hem (de PATCH
    // stuurt geen bankminuten mee; de app houdt die van het openen vast).
    await _drag(tester, _key('lineup-player-37'), _key('lineup-bench'));
    expect(find.textContaining('Sam zat dit seizoen al 900'), findsOneWidget);
  });

  testWidgets('zonder bankminuten geen tip', (tester) async {
    await _open(tester);
    expect(_key('lineup-bench-tip'), findsNothing);
  });

  testWidgets('slepen: bank → positie slaat op', (tester) async {
    final (_, http) = await _open(tester);

    await _drag(tester, _key('lineup-bench-player-60'), _key('lineup-slot-CB'));

    expect(_patchSlots(http), ['GK:11', 'CB:60', 'ST:37']);
    expect(
      find.descendant(
        of: _key('lineup-slot-CB'),
        matching: _key('lineup-player-60'),
      ),
      findsOneWidget,
    );
    expect(_key('lineup-bench-player-60'), findsNothing);
    expect(find.text('OPGESLAGEN'), findsOneWidget);
  });

  testWidgets('slepen: positie → positie ruilt', (tester) async {
    final (_, http) = await _open(tester);
    await _drag(tester, _key('lineup-player-11'), _key('lineup-slot-ST'));
    expect(_patchSlots(http), ['GK:37', 'ST:11']);
  });

  testWidgets('slepen: veld → bank haalt van het veld', (tester) async {
    final (_, http) = await _open(tester);
    await _drag(tester, _key('lineup-player-11'), _key('lineup-bench'));
    expect(_patchSlots(http), ['ST:37']);
    expect(_key('lineup-bench-player-11'), findsOneWidget);
  });

  testWidgets('tikken: bankspeler oppakken en op een positie zetten', (
    tester,
  ) async {
    final (_, http) = await _open(tester);

    await _tap(tester, _key('lineup-bench-player-52'));
    expect(find.text('Tik op een positie'), findsOneWidget);

    await _tap(tester, _key('lineup-slot-LB'));
    expect(_patchSlots(http), ['GK:11', 'LB:52', 'ST:37']);
  });

  testWidgets('C geven via de aangetikte kaart; verwijderknop', (tester) async {
    final (_, http) = await _open(tester);

    await _tap(tester, _key('lineup-player-11'));
    await _tap(tester, _key('lineup-captain-toggle'));
    expect(
      (http.requestsTo(LineupFixtures.patch).last.body!
          as Map)['captain_player_id'],
      11,
    );

    // De kaart blijft aangetikt: de verwijderknop staat er nog.
    await _tap(tester, _key('lineup-remove-11'));
    expect(_patchSlots(http), ['ST:37']);
  });

  testWidgets('opslaan mislukt: toast en veld terug', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) =>
          http.on(LineupFixtures.patch, 500, {'message': 'Server kapot.'}),
    );
    await _drag(tester, _key('lineup-bench-player-60'), _key('lineup-slot-CB'));
    expect(find.text('Opslaan mislukt'), findsOneWidget);
    expect(find.text('Server kapot.'), findsOneWidget);
    expect(_key('lineup-bench-player-60'), findsOneWidget);
    expect(http.requestsTo(LineupFixtures.patch), hasLength(1));
  });

  testWidgets('formatie wisselen', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(
        LineupFixtures.formation,
        200,
        LineupFixtures.response(formation: '4-4-2'),
      ),
    );
    await _tap(tester, find.text('1-4-4-2'));

    expect(http.requestsTo(LineupFixtures.formation).single.body, {
      'formation': '4-4-2',
    });
    expect(_key('lineup-slot-LS'), findsOneWidget);
    expect(_key('lineup-slot-LB'), findsNothing);
  });

  testWidgets('delen met bevestiging', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(
        LineupFixtures.publish,
        200,
        LineupFixtures.response(publishedAt: '2026-10-11T19:02:11+02:00'),
      ),
    );
    expect(_shareLabel(tester), 'Deel met het team');

    await _tap(tester, _key('lineup-share'));
    expect(find.text('Opstelling delen?'), findsOneWidget);
    await _tap(tester, _key('lineup-share-confirm'));

    expect(http.requestsTo(LineupFixtures.publish), hasLength(1));
    expect(find.text('Opstelling gedeeld'), findsOneWidget);
    expect(_shareLabel(tester), 'Gedeeld met het team');
    expect(_key('lineup-share-status'), findsOneWidget);
    expect(find.textContaining('Gedeeld op'), findsOneWidget);
  });

  testWidgets('delen annuleren stuurt niets', (tester) async {
    final (_, http) = await _open(tester);
    await _tap(tester, _key('lineup-share'));
    await _tap(tester, _key('lineup-share-cancel'));
    expect(http.requestsTo(LineupFixtures.publish), isEmpty);
  });

  testWidgets('delen 422: toast met de boodschap van de server', (
    tester,
  ) async {
    await _open(
      tester,
      setup: (http) => http.on(LineupFixtures.publish, 422, {
        'message': 'Er staat nog niemand in de opstelling.',
      }),
    );
    await _tap(tester, _key('lineup-share'));
    await _tap(tester, _key('lineup-share-confirm'));

    expect(find.text('Delen mislukt'), findsOneWidget);
    expect(find.text('Er staat nog niemand in de opstelling.'), findsOneWidget);
    expect(_shareLabel(tester), 'Deel met het team');
  });

  testWidgets('aangepast na delen: "Opnieuw delen"', (tester) async {
    await _open(
      tester,
      lineup: LineupFixtures.response(
        publishedAt: '2026-10-11T19:02:11+02:00',
        changed: true,
      ),
    );
    expect(_shareLabel(tester), 'Opnieuw delen');
    expect(
      find.text(
        'Aangepast na het delen. Het team ziet nog de oude opstelling.',
      ),
      findsOneWidget,
    );
    await _tap(tester, _key('lineup-share'));
    expect(find.text('Opnieuw delen?'), findsOneWidget);
  });

  testWidgets('leeg veld: delen kan niet', (tester) async {
    await _open(
      tester,
      lineup: LineupFixtures.response(slots: const [], captain: null),
    );
    await _tap(tester, _key('lineup-share'));
    expect(find.text('Opstelling delen?'), findsNothing);
  });

  group('bord Opstelling (licht)', () {
    /// Het witte stickerrondje (inkrand, harde schaduw) binnen [of].
    BoxDecoration dotOf(WidgetTester tester, Finder of) => tester
        .widgetList<Container>(
          find.descendant(of: of, matching: find.byType(Container)),
        )
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .firstWhere(
          (d) => d.shape == BoxShape.circle && d.color == Colors.white,
        );

    testWidgets('maaibanen zichtbaar: Scaffold doorzichtig', (tester) async {
      await _open(tester);
      expect(
        tester.widget<Scaffold>(_key('lineup-screen')).backgroundColor,
        isNull,
      );
    });

    testWidgets('veld als sticker: rand 1,5, ronding 18, schaduw 4, '
        'verhouding van het bord', (tester) async {
      await _open(tester);
      final sticker = _key('lineup-field-sticker');
      final box =
          tester.widget<Container>(sticker).decoration! as BoxDecoration;
      expect((box.border! as Border).top.width, AssistjeDesign.stickerBorder);
      expect((box.border! as Border).top.color, AssistjeDesign.ink);
      expect(box.borderRadius, BorderRadius.circular(18));
      expect(box.boxShadow!.single.offset, const Offset(4, 4));
      expect(box.boxShadow!.single.blurRadius, 0);
      final rect = tester.getRect(sticker);
      expect(rect.height, moreOrLessEquals(rect.width * 350 / 354));

      // Witte lijnen op de banen van het bord.
      final painter =
          tester
                  .widget<CustomPaint>(_key('lineup-field-football-pitch'))
                  .painter!
              as FootballFieldPainter;
      expect(painter.sticker, isTrue);

      // Statuslabel: smalle hoofdletters op een wit pilletje.
      final status = tester.widget<Text>(_key('lineup-status'));
      expect(status.data, 'OPGESLAGEN');
      expect(status.style!.fontFamily, 'ArchivoNarrow');
      expect(status.style!.fontSize, 11);
    });

    testWidgets('speler: rondje 50 met schaduw 2, zwart rugnummer, '
        'naamplaatje; C in het geel van het bord', (tester) async {
      await _open(tester);
      final player = _key('lineup-player-37');
      final dot = dotOf(tester, player);
      expect(dot.boxShadow!.single.offset, const Offset(2, 2));
      expect((dot.border! as Border).top.color, AssistjeDesign.ink);
      final initials = tester.widget<Text>(
        find.descendant(of: player, matching: find.text('SS')),
      );
      expect(initials.style!.fontFamily, 'ArchivoBlack');
      expect(initials.style!.fontSize, 15);
      final number = tester.widget<Text>(
        find.descendant(of: player, matching: find.text('9')),
      );
      expect(number.style!.color, Colors.white);
      expect(
        find.descendant(of: player, matching: find.text('SAM SPITS')),
        findsOneWidget,
      );
      final captain =
          tester
                  .widget<Container>(
                    find.descendant(
                      of: _key('lineup-captain-badge'),
                      matching: find.byType(Container),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(captain.color, lineupCaptainFill);
      expect((captain.border! as Border).top.color, AssistjeDesign.ink);
    });

    testWidgets('lege plek: rondje 46 met gestippelde inkrand', (tester) async {
      await _open(tester);
      final ring = find.descendant(
        of: _key('lineup-slot-CB'),
        matching: _key('lineup-empty-slot-ring'),
      );
      expect(tester.getSize(ring), const Size(46, 46));
      final painter =
          tester.widget<CustomPaint>(ring).foregroundPainter!
              as DashedCirclePainter;
      expect(painter.dashed, isTrue);
      expect(painter.color, AssistjeDesign.ink);
      final label = tester.widget<Text>(
        find.descendant(of: _key('lineup-slot-CB'), matching: find.text('CV')),
      );
      expect(label.style!.fontFamily, 'ArchivoNarrow');
      expect(label.style!.fontSize, 13);
    });

    testWidgets('formatiekeuze als segmenten, actieve in de clubkleur', (
      tester,
    ) async {
      await _open(tester);
      expect(
        tester.widget<AppTabPills<String>>(_key('lineup-formations')).selected,
        '4-3-3',
      );
      final active = tester.widget<Text>(find.text('1-4-3-3'));
      expect(active.style!.fontSize, 15);
      final context = tester.element(_key('lineup-formations'));
      final indicator =
          tester
                  .widget<DecoratedBox>(
                    find.descendant(
                      of: _key('pills-indicator'),
                      matching: find.byType(DecoratedBox),
                    ),
                  )
                  .decoration
              as BoxDecoration;
      expect(indicator.color, AssistjeTokens.of(context).primary);
      // Tikbare segmenten van minstens 44 hoog.
      final tap = find
          .ancestor(
            of: find.text('1-4-4-2'),
            matching: find.byType(GestureDetector),
          )
          .first;
      expect(tester.getSize(tap).height, greaterThanOrEqualTo(44));
    });

    testWidgets('bank: Daan als heel poppetje in de kop, stickergroep met '
        'perzik plank en dezelfde rondjes', (tester) async {
      await _open(tester);
      final bench = _key('lineup-bench');
      final daan = tester.widget<PresenterAvatar>(
        find.descendant(of: bench, matching: find.byType(PresenterAvatar)),
      );
      expect(daan.presenter, Presenter.daan);
      expect(daan.size, 45);
      expect(
        find.descendant(of: bench, matching: find.byType(PresenterFace)),
        findsNothing,
      );
      expect(find.text('BIJ DAAN OP DE BANK (2)'), findsOneWidget);
      final hint = tester.widget<Text>(_key('lineup-hint'));
      expect(hint.data, 'Tik of sleep om op te stellen');
      expect(hint.style!.fontSize, 13);

      // Witte sticker met schaduw (er valt iets aan te tikken).
      final card = tester.widget<AppCard>(_key('lineup-bench-card'));
      expect(card.lifted, isTrue);
      // Bankspeler: hetzelfde rondje met schaduw 2.
      final dot = dotOf(tester, _key('lineup-bench-player-60'));
      expect(dot.boxShadow!.single.offset, const Offset(2, 2));
      expect(
        find.descendant(
          of: _key('lineup-bench-player-60'),
          matching: find.text('BRAM'),
        ),
        findsOneWidget,
      );
      // De plank: perzik met inkrand, ronding 6.
      final plank = tester
          .widgetList<DecoratedBox>(
            find.descendant(of: bench, matching: find.byType(DecoratedBox)),
          )
          .map((b) => b.decoration)
          .whereType<BoxDecoration>()
          .where((d) => d.color == AssistjeDesign.peach);
      expect(plank.single.borderRadius, BorderRadius.circular(6));
    });

    testWidgets('kijkstand: veld en bank zonder schaduw', (tester) async {
      await _open(
        tester,
        editor: false,
        lineup: LineupFixtures.response(
          canEdit: false,
          publishedAt: '2026-10-11T19:02:11+02:00',
        ),
      );
      final box =
          tester.widget<Container>(_key('lineup-field-sticker')).decoration!
              as BoxDecoration;
      expect(box.boxShadow, isEmpty);
      expect(tester.widget<AppCard>(_key('lineup-bench-card')).lifted, isFalse);
    });

    testWidgets('donker houdt de oude vorm', (tester) async {
      final (container, _) = await _open(tester);
      await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
      await tester.pumpAndSettle();

      expect(_key('lineup-field-sticker'), findsNothing);
      expect(find.byType(PlayerDot), findsNothing);
      expect(find.byType(AppTabPills<String>), findsNothing);
      expect(_key('lineup-formation-4-4-2'), findsOneWidget);
      expect(_key('lineup-bench-card'), findsNothing);
      expect(
        find.descendant(
          of: _key('lineup-bench'),
          matching: find.byType(PresenterFace),
        ),
        findsOneWidget,
      );
      expect(find.text('opgeslagen'), findsOneWidget);
      expect(_key('lineup-empty-slot-ring'), findsNothing);
      final painter =
          tester
                  .widget<CustomPaint>(_key('lineup-field-football-pitch'))
                  .painter!
              as FootballFieldPainter;
      expect(painter.sticker, isFalse);
      expect(
        tester.widget<Scaffold>(_key('lineup-screen')).backgroundColor,
        isNotNull,
      );

      await container.read(themeModeProvider.notifier).set(ThemeMode.light);
      await tester.pumpAndSettle();
    });
  });

  group('lineupOpponent', () {
    LineupEvent match(String? home, String? away) =>
        LineupEvent(id: 1, homeTeam: home, awayTeam: away);

    test('thuis of uit op naam, ook met clubprefix', () {
      expect(
        lineupOpponent(match('VRC 2', 'Valleivogels 3'), 'Valleivogels 3'),
        'VRC 2',
      );
      expect(
        lineupOpponent(match('VV Vogels 3', 'SV Merel 2'), 'Vogels 3'),
        'SV Merel 2',
      );
    });

    test('onduidelijk: geen tegenstander (titel blijft "Opstelling")', () {
      expect(lineupOpponent(match('A 1', 'B 2'), 'Vogels 3'), isNull);
      expect(lineupOpponent(match(null, null), 'Vogels 3'), isNull);
      // Een "3" mag niet op "Vogels 13" matchen.
      expect(lineupOpponent(match('Vogels 13', 'B 2'), 'Vogels 3'), isNull);
    });
  });
}
