import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/shell/floating_pills.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/lineup/presentation/widgets/field_painters.dart';
import 'package:assistje/features/lineup/presentation/widgets/lineup_field.dart';
import 'package:assistje/features/lineup/presentation/widgets/lineup_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../helpers/fake_http_adapter.dart';
import '../../helpers/flat_card.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../attendance/attendance_fixtures.dart';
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
  await gesture.moveTo(target - const Offset(0, 4));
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

      expect(currentTitle(tester), 'Opstelling');
      expect(find.textContaining('SV Merel 2'), findsWidgets);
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
    expect(find.textContaining('BIJ DAAN OP DE BANK'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('lineup-bench-count')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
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

    expect(find.textContaining('WISSELSPELERS'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('lineup-bench-count')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
    expect(find.text('1-4-3-3'), findsOneWidget);
    expect(_key('lineup-formations'), findsNothing);
    expect(_key('lineup-share'), findsNothing);
    expect(_key('lineup-captain-badge'), findsOneWidget);
    // Lege plekken zijn in kijkstand gewoon gras.
    expect(find.text('CV'), findsNothing);
    expect(find.byType(DragTarget<Object>), findsNothing);

    // Tikken doet niets (geen lijst, geen verzoek).
    await _tap(tester, _key('lineup-player-37'));
    expect(_key('lineup-slot-sheet'), findsNothing);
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

  group('tik op een plek, kies een speler (scherm 3)', () {
    testWidgets('lege plek: "Wie staat er op LB?" met de bank; kiezen zet '
        'de speler neer', (tester) async {
      final (_, http) = await _open(tester);

      await _tap(tester, _key('lineup-slot-LB'));
      expect(_key('lineup-slot-sheet'), findsOneWidget);
      expect(find.text('Wie staat er op LB?'), findsOneWidget);
      expect(_key('lineup-sheet-player-52'), findsOneWidget);
      expect(_key('lineup-sheet-player-60'), findsOneWidget);
      // Wie op het veld staat, staat niet in de lijst; een lege plek heeft
      // geen aanvoerder of weghalen.
      expect(_key('lineup-sheet-player-11'), findsNothing);
      expect(_key('lineup-sheet-captain'), findsNothing);
      expect(_key('lineup-sheet-remove'), findsNothing);
      expect(http.requestsTo(LineupFixtures.patch), isEmpty);

      await _tap(tester, _key('lineup-sheet-player-52'));
      expect(_key('lineup-slot-sheet'), findsNothing);
      expect(_patchSlots(http), ['GK:11', 'LB:52', 'ST:37']);
      expect(
        find.descendant(
          of: _key('lineup-slot-LB'),
          matching: _key('lineup-player-52'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('dichtdoen zonder kiezen stuurt niets', (tester) async {
      final (_, http) = await _open(tester);
      await _tap(tester, _key('lineup-slot-LB'));
      Navigator.of(tester.element(_key('lineup-slot-sheet'))).pop();
      await tester.pumpAndSettle();
      expect(_key('lineup-slot-sheet'), findsNothing);
      expect(http.requestsTo(LineupFixtures.patch), isEmpty);
    });

    testWidgets('bezette plek: aanvoerder maken vanuit de lijst', (
      tester,
    ) async {
      final (_, http) = await _open(tester);

      await _tap(tester, _key('lineup-player-11'));
      expect(find.text('Wie staat er op K?'), findsOneWidget);
      expect(find.text('Maak aanvoerder'), findsOneWidget);
      await _tap(tester, _key('lineup-sheet-captain'));
      expect(
        (http.requestsTo(LineupFixtures.patch).last.body!
            as Map)['captain_player_id'],
        11,
      );

      // De aanvoerder ziet "Geen aanvoerder meer".
      await _tap(tester, _key('lineup-player-11'));
      expect(find.text('Geen aanvoerder meer'), findsOneWidget);
    });

    testWidgets('bezette plek: van het veld halen vanuit de lijst', (
      tester,
    ) async {
      final (_, http) = await _open(tester);
      await _tap(tester, _key('lineup-player-11'));
      await _tap(tester, _key('lineup-sheet-remove'));
      expect(_patchSlots(http), ['ST:37']);
      expect(_key('lineup-bench-player-11'), findsOneWidget);
    });

    testWidgets('bezette plek: een bankspeler kiezen wisselt', (tester) async {
      final (_, http) = await _open(tester);
      await _tap(tester, _key('lineup-player-11'));
      await _tap(tester, _key('lineup-sheet-player-60'));
      expect(_patchSlots(http), ['GK:60', 'ST:37']);
      expect(_key('lineup-bench-player-11'), findsOneWidget);
    });

    testWidgets('geen knopjes van 20 op het rondje meer', (tester) async {
      await _open(tester);
      await _tap(tester, _key('lineup-player-11'));
      Navigator.of(tester.element(_key('lineup-slot-sheet'))).pop();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('lineup-captain-toggle')), findsNothing);
      expect(find.byKey(const ValueKey('lineup-remove-11')), findsNothing);
      // Elke knop in de lijst is minstens 44 hoog.
      await _tap(tester, _key('lineup-player-11'));
      for (final key in [
        'lineup-sheet-captain',
        'lineup-sheet-remove',
        'lineup-sheet-player-60',
      ]) {
        expect(
          tester.getSize(_key(key)).height,
          greaterThanOrEqualTo(44),
          reason: key,
        );
      }
    });

    testWidgets('met een opgepakte bankspeler zet een tik hem meteen neer', (
      tester,
    ) async {
      final (_, http) = await _open(tester);
      await _tap(tester, _key('lineup-bench-player-60'));
      await _tap(tester, _key('lineup-player-11'));
      expect(_key('lineup-slot-sheet'), findsNothing);
      expect(_patchSlots(http), ['GK:60', 'ST:37']);
    });

    testWidgets('niemand meer op de bank: dat staat in de lijst', (
      tester,
    ) async {
      await _open(
        tester,
        lineup: LineupFixtures.response(
          slots: const [],
          captain: null,
          pool: const [],
        ),
      );
      await _tap(tester, _key('lineup-slot-LB'));
      expect(_key('lineup-sheet-empty'), findsOneWidget);
    });
  });

  testWidgets('niemand aanwezig: knop naar de aanwezigheid', (tester) async {
    final (container, http) = await _open(
      tester,
      lineup: LineupFixtures.response(
        slots: const [],
        captain: null,
        pool: const [],
      ),
      setup: (http) => http
        ..on(
          'GET /teams/3/events/412/attendance',
          200,
          AttendanceFixtures.attendance(
            rows: [
              AttendanceFixtures.row(playerId: 2, name: 'Bas Open'),
              AttendanceFixtures.row(playerId: 3, name: 'Cas Open'),
            ],
          ),
        )
        ..on(
          'PATCH /teams/3/events/412/attendance/2',
          200,
          AttendanceFixtures.saved(playerId: 2),
        )
        ..on(
          'PATCH /teams/3/events/412/attendance/3',
          200,
          AttendanceFixtures.saved(playerId: 3),
        ),
    );
    await _tap(tester, _key('lineup-fill-attendance'));
    expect(
      container.read(routerProvider).state.uri.path,
      '/events/412/attendance',
    );

    // And back: they are on the bench, without pulling down to refresh.
    http.on(
      LineupFixtures.get,
      200,
      LineupFixtures.response(slots: const [], captain: null),
    );
    await _tap(tester, _key('attendance-all-present'));
    await _tap(tester, _key('attendance-confirm-ok'));
    container.read(routerProvider).pop();
    await tester.pumpAndSettle();
    expect(_key('lineup-fill-attendance'), findsNothing);
    expect(_key('lineup-bench-player-52'), findsOneWidget);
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
    expect(_shareLabel(tester), 'Delen met het team');
    // R7: delen is overal de drie verbonden bolletjes.
    expect(
      find.descendant(
        of: _key('lineup-share'),
        matching: find.byIcon(PhosphorIconsRegular.shareNetwork),
      ),
      findsOneWidget,
    );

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
    expect(_shareLabel(tester), 'Delen met het team');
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
      find.text('Aangepast. Het team ziet dit, maar zonder bericht.'),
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

  group('vol veld op een klein toestel (B-066)', () {
    // Where vogels3 puts the default hockey formation.
    const hockey = [
      ('GK', 50, 92),
      ('LCB', 25, 68),
      ('CB', 50, 70),
      ('RCB', 75, 68),
      ('LH', 22, 48),
      ('CH', 50, 50),
      ('RH', 78, 48),
      ('LW', 18, 26),
      ('AM', 50, 30),
      ('RW', 82, 26),
      ('ST', 50, 10),
    ];
    // An older server: the last defender almost on top of the keeper.
    const crowded = [('GK', 50, 92), ('CB', 50, 80), ('CM', 50, 74)];

    Future<FakeHttpAdapter> open(
      WidgetTester tester,
      List<(String, int, int)> spots, {
      Size size = const Size(375, 667),
      bool keeper = true,
    }) async {
      Map<String, dynamic> player(int i) =>
          LineupFixtures.player(100 + i, 'Speler$i Lang', shirt: 10 + i);
      final data = LineupFixtures.data(variant: 'hockey', captain: null)
        ..addAll({
          'formation_slots': [
            for (final (code, x, y) in spots)
              {'code': code, 'x': x, 'y': y, 'label': code},
          ],
          'pool': [for (var i = 0; i < spots.length; i++) player(i)],
          'slots': [
            for (var i = keeper ? 0 : 1; i < spots.length; i++)
              {'id': i + 1, 'slot_code': spots[i].$1, 'player': player(i)},
          ],
        });
      final (_, http) = await _open(
        tester,
        variant: 'hockey',
        lineup: {'data': data},
      );
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      await tester.pumpAndSettle();
      return http;
    }

    Rect part(WidgetTester tester, int id, Type type) => tester.getRect(
      find.descendant(
        of: _key('lineup-player-$id'),
        matching: find.byType(type),
      ),
    );

    for (final size in const [Size(375, 667), Size(360, 640)]) {
      testWidgets('${size.width.round()} breed: elke naam en elk nummer vrij', (
        tester,
      ) async {
        await open(tester, hockey, size: size);

        final status = tester.getRect(_key('lineup-status'));
        for (var a = 0; a < hockey.length; a++) {
          final dot = part(tester, 100 + a, PlayerDot);
          expect(dot.overlaps(status), isFalse, reason: 'status over $a');
          // The shirt number sits in the top left corner of the dot.
          final number = dot.topLeft & const Size(20, 20);
          final name = part(tester, 100 + a, NamePill);
          for (var b = 0; b < hockey.length; b++) {
            if (a == b) continue;
            final other = part(tester, 100 + b, PlayerDot).deflate(4);
            expect(number.overlaps(other), isFalse, reason: '$b over nr $a');
            expect(name.overlaps(other), isFalse, reason: '$b over naam $a');
          }
        }
      });
    }

    testWidgets('midden op het doel tikken zet de speler op doel', (
      tester,
    ) async {
      final http = await open(tester, hockey, keeper: false);
      await tester.ensureVisible(_key('lineup-bench-player-100'));
      await tester.pumpAndSettle();
      await _tap(tester, _key('lineup-bench-player-100'));
      final goal = find.descendant(
        of: _key('lineup-slot-GK'),
        matching: _key('lineup-empty-slot-ring'),
      );
      await tester.ensureVisible(goal);
      await tester.pumpAndSettle();
      await _tap(tester, goal);
      expect(_patchSlots(http), contains('GK:100'));
    });

    testWidgets('een tik op de naam van een bedekte speler opent zijn lijst', (
      tester,
    ) async {
      final http = await open(tester, crowded);
      // The name of the keeper stays free, whoever lies on top of him.
      await tester.ensureVisible(_key('lineup-slot-GK'));
      await tester.pumpAndSettle();
      await tester.tapAt(
        tester.getRect(_key('lineup-slot-GK')).bottomCenter -
            const Offset(0, 6),
      );
      await tester.pumpAndSettle();
      expect(find.text('Wie staat er op GK?'), findsOneWidget);
      await _tap(tester, _key('lineup-sheet-remove'));
      expect(_patchSlots(http), ['CB:101', 'CM:102']);
    });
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

    testWidgets('de grond schijnt door: Scaffold doorzichtig', (tester) async {
      await _open(tester);
      expect(
        tester.widget<Scaffold>(_key('lineup-screen')).backgroundColor,
        isNull,
      );
    });

    testWidgets('veld als sticker: rand 1,5, ronding 18, zonder schaduw, '
        'verhouding van het bord', (tester) async {
      await _open(tester);
      final sticker = _key('lineup-field-sticker');
      final box =
          tester.widget<Container>(sticker).decoration! as BoxDecoration;
      expect((box.border! as Border).top.width, AssistjeDesign.stickerBorder);
      expect((box.border! as Border).top.color, AssistjeDesign.ink);
      expect(box.borderRadius, BorderRadius.circular(18));
      expect(box.boxShadow ?? const <BoxShadow>[], isEmpty);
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

    testWidgets('speler: rondje 50 met schaduw 2, wit rugnummer, '
        'naamplaatje; C in het geel van het bord', (tester) async {
      await _open(tester);
      final player = _key('lineup-player-37');
      final dot = dotOf(tester, player);
      expect(dot.boxShadow!.single.offset, const Offset(0, 1));
      expect((dot.border! as Border).top.color, AssistjeDesign.ink);
      final initials = tester.widget<Text>(
        find.descendant(of: player, matching: find.text('SS')),
      );
      expect(initials.style!.fontFamily, 'ArchivoBlack');
      expect(initials.style!.fontSize, 15);
      final number = tester.widget<Text>(
        find.descendant(of: player, matching: find.text('9')),
      );
      expect(number.style!.color, AssistjeDesign.ink);
      // Alleen de voornaam op het naambordje.
      expect(
        find.descendant(of: player, matching: find.text('SAM')),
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

    testWidgets('bank: Daan als trainer in de kop, stickergroep zonder '
        'plank en dezelfde rondjes', (tester) async {
      await _open(tester);
      final bench = _key('lineup-bench');
      final daan = tester.widget<PresenterAvatar>(
        find.descendant(of: bench, matching: find.byType(PresenterAvatar)),
      );
      expect(daan.presenter, Presenter.daanTrainer);
      expect(daan.size, 45);
      expect(
        find.descendant(of: bench, matching: find.byType(PresenterFace)),
        findsNothing,
      );
      expect(find.textContaining('BIJ DAAN OP DE BANK'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('lineup-bench-count')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      // Zonder opgepakte speler geen uitleg in de kop.
      expect(_key('lineup-hint'), findsNothing);

      // Witte sticker, plat met inkrand (alleen knoppen hebben schaduw).
      expectFlatCard(tester, _key('lineup-bench-card'));
      // Bankspeler: hetzelfde rondje met schaduw 2.
      final dot = dotOf(tester, _key('lineup-bench-player-60'));
      expect(dot.boxShadow!.single.offset, const Offset(0, 1));
      expect(
        find.descendant(
          of: _key('lineup-bench-player-60'),
          matching: find.text('BRAM'),
        ),
        findsOneWidget,
      );
      // Geen plank meer achter de wissels.
      final plank = tester
          .widgetList<DecoratedBox>(
            find.descendant(of: bench, matching: find.byType(DecoratedBox)),
          )
          .map((b) => b.decoration)
          .whereType<BoxDecoration>()
          .where((d) => d.color == AssistjeDesign.peach);
      expect(plank, isEmpty);
    });

    testWidgets('kijkstand: veld en bank plat met inkrand', (tester) async {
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
      expect(box.boxShadow ?? const <BoxShadow>[], isEmpty);
      expect((box.border! as Border).top.color, AssistjeDesign.ink);
      expect((box.border! as Border).top.width, AssistjeDesign.stickerBorder);
      expectFlatCard(tester, _key('lineup-bench-card'));
    });
  });
}
