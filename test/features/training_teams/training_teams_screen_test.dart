import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/features/player_management/application/share_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'training_teams_fixtures.dart';

const _base = '/teams/3/events/512/teams';
const _index = 'GET $_base';

/// Trainer met posities in het sportprofiel (nooit een sport hardcoden).
Map<String, dynamic> _trainer() => {
  ...ApiFixtures.membership(role: 'trainer'),
  'sport': {
    'key': 'football',
    'positions': {'K': 'Keeper', 'MF': 'Middenvelder'},
  },
};

/// Het deelmenu, nagedaan: onthoudt wat er gedeeld werd.
class _FakeShare extends ShareService {
  String? text;
  String? subject;

  @override
  Future<bool> share(String text, {String? subject, Rect? origin}) async {
    this.text = text;
    this.subject = subject;
    return true;
  }
}

class _FailingShare extends ShareService {
  @override
  Future<bool> share(String text, {String? subject, Rect? origin}) =>
      Future.error(Exception('geen deelmenu'));
}

Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  void Function(FakeHttpAdapter http)? setup,
  List<Map<String, dynamic>>? teams,
  ShareService? share,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: teams ?? [_trainer()],
    setup: setup,
    overrides: [
      if (share != null) shareServiceProvider.overrideWithValue(share),
    ],
  );
  unawaited(
    container.read(routerProvider).push('${AppRoutes.event(512)}/teams'),
  );
  await pumpUntilFound(
    tester,
    find.byKey(const ValueKey('training-teams-screen')),
  );
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Laat de wachttijd van de uitslag verstrijken.
Future<void> _flushScores(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('toont indeling, bank, uitslag en puntenlijst', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on(_index, 200, TrainingTeamsFixtures.screen()),
    );

    expect(currentTitle(tester), 'Trainingsteams');
    expect(
      find.byKey(const ValueKey('training-teams-event-title')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('training-side-a')), findsOneWidget);
    expect(find.byKey(const ValueKey('training-side-b')), findsOneWidget);
    expect(find.byKey(const ValueKey('training-side-c')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('training-bench')),
        matching: find.text('Tim Bakker'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('training-result')), findsOneWidget);
    expect(find.byKey(const ValueKey('training-result-saved')), findsOneWidget);
    expect(find.byKey(const ValueKey('training-scoring')), findsOneWidget);
    expect(find.byKey(const ValueKey('training-include-60')), findsOneWidget);
    expect(find.text('4 pt'), findsOneWidget);
  });

  testWidgets('geen indeling: uitleg en indelen via de sheet', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on(
          _index,
          200,
          TrainingTeamsFixtures.screen(
            players: TrainingTeamsFixtures.benchPlayers(),
            scores: {},
          ),
        )
        ..on('POST $_base/draw', 200, TrainingTeamsFixtures.screen()),
    );

    expect(find.byKey(const ValueKey('training-draw-prompt')), findsOneWidget);
    expect(find.byKey(const ValueKey('training-board')), findsNothing);
    // Zonder ploegen geen uitslag, wel de puntenlijst.
    expect(find.byKey(const ValueKey('training-result')), findsNothing);

    await _tap(tester, find.byKey(const ValueKey('training-open-setup')));
    expect(find.byKey(const ValueKey('training-setup-sheet')), findsOneWidget);
    // Drie aanwezigen: vier ploegen kan niet. (Licht is de knop een
    // sticker zonder InkWell: kijk naar de tik zelf.)
    final four = tester.widget<GestureDetector>(
      find
          .descendant(
            of: find.byKey(const ValueKey('training-setup-count-4')),
            matching: find.byType(GestureDetector),
          )
          .first,
    );
    expect(four.onTap, isNull);
    await _tap(tester, find.byKey(const ValueKey('training-setup-count-3')));
    await _tap(tester, find.byKey(const ValueKey('training-setup-draw')));

    expect(http.requestsTo('POST $_base/draw').single.body, {'teams': 3});
    expect(find.byKey(const ValueKey('training-board')), findsOneWidget);
  });

  testWidgets('tik-tik ruilt twee spelers', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on(_index, 200, TrainingTeamsFixtures.screen())
        ..on('POST $_base/swap', 200, TrainingTeamsFixtures.screen()),
    );

    await _tap(tester, find.byKey(const ValueKey('training-player-37')));
    expect(
      find.text(
        'Tik nu degene aan met wie hij ruilt, of een kop om hem '
        'daar neer te zetten.',
      ),
      findsOneWidget,
    );
    await _tap(tester, find.byKey(const ValueKey('training-player-41')));

    expect(http.requestsTo('POST $_base/swap').single.body, {'a': 37, 'b': 41});
  });

  testWidgets('kop of bank aantikken verplaatst zonder ruilen', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on(_index, 200, TrainingTeamsFixtures.screen())
        ..on('PATCH $_base/52', 200, TrainingTeamsFixtures.screen())
        ..on('PATCH $_base/41', 200, TrainingTeamsFixtures.screen()),
    );

    await _tap(tester, find.byKey(const ValueKey('training-player-52')));
    await _tap(tester, find.byKey(const ValueKey('training-side-header-b')));
    expect(http.requestsTo('PATCH $_base/52').single.body, {'side': 'b'});

    await _tap(tester, find.byKey(const ValueKey('training-player-41')));
    await _tap(tester, find.byKey(const ValueKey('training-bench-header')));
    expect(http.requestsTo('PATCH $_base/41').single.body, {'side': null});
  });

  testWidgets('mislukt ruilen: terug op de oude plek en een fouttoast', (
    tester,
  ) async {
    await _open(
      tester,
      setup: (http) => http
        ..on(_index, 200, TrainingTeamsFixtures.screen())
        ..on('POST $_base/swap', 404, {'message': 'Niets te ruilen.'}),
    );

    await _tap(tester, find.byKey(const ValueKey('training-player-37')));
    await _tap(tester, find.byKey(const ValueKey('training-player-52')));

    expect(find.text('Niets te ruilen.'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('training-side-a')),
        matching: find.text('Kees Jansen'),
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('opnieuw indelen en wissen (met bevestiging)', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on(_index, 200, TrainingTeamsFixtures.screen())
        ..on('POST $_base/draw', 200, TrainingTeamsFixtures.screen())
        ..on(
          'DELETE $_base',
          200,
          TrainingTeamsFixtures.screen(
            players: TrainingTeamsFixtures.benchPlayers(),
          ),
        ),
    );

    // There is a result: say that it goes, and do nothing on "Annuleren".
    await _tap(tester, find.byKey(const ValueKey('training-redraw')));
    await _tap(tester, find.byKey(const ValueKey('training-setup-draw')));
    expect(find.textContaining('Die vervalt'), findsOneWidget);
    await _tap(
      tester,
      find.byKey(const ValueKey('training-teams-confirm-cancel')),
    );
    expect(http.requestsTo('POST $_base/draw'), isEmpty);

    await _tap(tester, find.byKey(const ValueKey('training-redraw')));
    await _tap(tester, find.byKey(const ValueKey('training-setup-draw')));
    await _tap(tester, find.byKey(const ValueKey('training-teams-confirm-ok')));
    expect(http.requestsTo('POST $_base/draw'), hasLength(1));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Wissen zit in de balk (de enige actie, dus als eigen knop i.p.v. ⋯).
    await _tap(tester, find.byKey(const Key('shell-actions')));
    expect(find.text('Indeling wissen?'), findsOneWidget);
    await _tap(
      tester,
      find.byKey(const ValueKey('training-teams-confirm-cancel')),
    );
    expect(http.requestsTo('DELETE $_base'), isEmpty);

    await _tap(tester, find.byKey(const ValueKey('training-clear')));
    await _tap(tester, find.byKey(const ValueKey('training-teams-confirm-ok')));
    expect(http.requestsTo('DELETE $_base'), hasLength(1));
    expect(find.byKey(const ValueKey('training-draw-prompt')), findsOneWidget);
  });

  testWidgets('uitslag: snelknop en stepper gaan samen in één verzoek', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on(_index, 200, TrainingTeamsFixtures.screen(scores: {}))
        ..on(
          'POST $_base/points',
          200,
          TrainingTeamsFixtures.screen(scores: {'a': 3, 'b': 0}),
        ),
    );

    // Eerst in beeld scrollen; daarna snel achter elkaar tikken (binnen de
    // wachttijd van de uitslag).
    await tester.ensureVisible(find.byKey(const ValueKey('training-score-b')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('training-won-a')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('training-score-a-up')));
    await tester.pump();
    expect(http.requestsTo('POST $_base/points'), isEmpty);
    final value = tester.widget<Text>(
      find.byKey(const ValueKey('training-score-a-value')),
    );
    expect(value.data, '3');
    await _flushScores(tester);

    expect(http.requestsTo('POST $_base/points').single.body, {
      'points': {'a': 3, 'b': 0},
    });
  });

  testWidgets('puntenlijst: bijstellen, iedereen gelijk, uit en terug', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on(_index, 200, TrainingTeamsFixtures.screen())
        ..on('PATCH $_base/41/points', 200, TrainingTeamsFixtures.screen())
        ..on('POST $_base/draw-points', 200, TrainingTeamsFixtures.screen())
        ..on('DELETE $_base/41', 200, TrainingTeamsFixtures.screen())
        ..on('POST $_base/60/include', 200, TrainingTeamsFixtures.screen()),
    );

    await _tap(tester, find.byKey(const ValueKey('training-scoring-41-up')));
    expect(http.requestsTo('PATCH $_base/41/points').single.body, {
      'points': 1,
    });
    await _tap(tester, find.byKey(const ValueKey('training-draw-points')));
    expect(http.requestsTo('POST $_base/draw-points'), hasLength(1));
    await _tap(tester, find.byKey(const ValueKey('training-exclude-41')));
    expect(http.requestsTo('DELETE $_base/41'), hasLength(1));
    await _tap(tester, find.byKey(const ValueKey('training-include-60')));
    expect(http.requestsTo('POST $_base/60/include'), hasLength(1));
  });

  testWidgets('sterktes: tik zet het cijfer, nog eens tikken haalt het weg', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on(_index, 200, TrainingTeamsFixtures.screen())
        ..on('PATCH /teams/3/players/41/strength', 200, {
          'data': {'player_id': 41, 'strength': 3},
        })
        ..on('PATCH /teams/3/players/37/strength', 200, {
          'data': {'player_id': 37, 'strength': null},
        }),
    );

    // Sterktes zit in het venster Opnieuw indelen, onder Speelsterkte.
    await _tap(tester, find.byKey(const ValueKey('training-redraw')));
    await _tap(tester, find.byKey(const ValueKey('training-setup-strengths')));
    expect(
      find.byKey(const ValueKey('training-strength-sheet')),
      findsOneWidget,
    );
    // Daans lange uitleg heeft een kort vet kopje (vormgeving R12).
    expect(find.text('Hoe sterk is iedereen?'), findsOneWidget);
    // Positie uit het sportprofiel.
    expect(find.textContaining('Middenvelder'), findsOneWidget);
    // Piet heeft geen cijfer: het afgeleide staat ernaast.
    expect(find.text('uit de historie: 2'), findsOneWidget);

    // Met de tikactie van de schermlezer, net zo goed als met een tik.
    final three = tester.getSemantics(
      find.byKey(const ValueKey('training-strength-41-3')),
    );
    expect(three, isSemantics(isButton: true, hasTapAction: true));
    tester.semantics.tap(find.semantics.byLabel(three.label));
    await tester.pumpAndSettle();
    expect(http.requestsTo('PATCH /teams/3/players/41/strength').single.body, {
      'strength': 3,
    });
    await _tap(tester, find.byKey(const ValueKey('training-strength-37-4')));
    expect(http.requestsTo('PATCH /teams/3/players/37/strength').single.body, {
      'strength': null,
    });
  });

  testWidgets('basis kiezen in de instel-sheet', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on(_index, 200, TrainingTeamsFixtures.screen())
        ..on('PATCH /teams/3/training-basis', 200, {
          'data': {'basis': 'random'},
        }),
    );

    await _tap(tester, find.byKey(const ValueKey('training-redraw')));
    expect(find.byKey(const ValueKey('training-basis-points')), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('training-basis-random')));
    expect(http.requestsTo('PATCH /teams/3/training-basis').single.body, {
      'basis': 'random',
    });
  });

  testWidgets('zonder trainingspunten geen klassement, uitslag of punten', (
    tester,
  ) async {
    await _open(
      tester,
      setup: (http) => http.on(
        _index,
        200,
        TrainingTeamsFixtures.screen(tracksPoints: false),
      ),
    );

    expect(find.byKey(const ValueKey('training-result')), findsNothing);
    expect(find.byKey(const ValueKey('training-scoring')), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('training-redraw')));
    expect(find.byKey(const ValueKey('training-basis-points')), findsNothing);
    expect(find.byKey(const ValueKey('training-basis-random')), findsOneWidget);
  });

  testWidgets('delen opent het deelmenu met de indeling als tekst', (
    tester,
  ) async {
    final share = _FakeShare();
    await _open(
      tester,
      share: share,
      setup: (http) => http.on(_index, 200, TrainingTeamsFixtures.screen()),
    );

    await _tap(tester, find.byKey(const ValueKey('training-share')));

    expect(share.text, startsWith('Teams voor Training'));
    expect(share.subject, startsWith('Teams voor Training'));
    expect(share.text, contains('Team 1\n· Kees Jansen'));
    expect(share.text, contains('Team 2\n· Piet de Vries'));
    expect(share.text, isNot(contains('Tim Bakker')));
  });

  testWidgets('delen mislukt: een fouttoast', (tester) async {
    await _open(
      tester,
      share: _FailingShare(),
      setup: (http) => http.on(_index, 200, TrainingTeamsFixtures.screen()),
    );

    await _tap(tester, find.byKey(const ValueKey('training-share')));
    expect(find.text('Delen mislukt'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('twee knoppen onder de indeling: Delen en Opnieuw indelen', (
    tester,
  ) async {
    await _open(
      tester,
      setup: (http) => http.on(_index, 200, TrainingTeamsFixtures.screen()),
    );

    final board = find.byKey(const ValueKey('training-board'));
    Finder inBoard(Finder f) => find.descendant(of: board, matching: f);
    expect(inBoard(find.byKey(const ValueKey('training-share'))), findsOne);
    expect(inBoard(find.text('Delen')), findsOne);
    expect(inBoard(find.byKey(const ValueKey('training-redraw'))), findsOne);
    expect(inBoard(find.text('Opnieuw indelen')), findsOne);
    // Sterktes, Instellen, Kopiëren en Wissen zijn geen losse knop meer.
    for (final gone in [
      'training-open-strengths',
      'training-open-setup',
      'training-copy',
    ]) {
      expect(find.byKey(ValueKey(gone)), findsNothing, reason: gone);
    }
    for (final gone in ['Sterktes', 'Instellen', 'Kopiëren', 'Wissen']) {
      expect(inBoard(find.text(gone)), findsNothing, reason: gone);
    }
    expect(inBoard(find.byKey(const ValueKey('training-clear'))), findsNothing);
    // Wissen staat in de balk.
    expect(find.byKey(const ValueKey('training-clear')), findsOneWidget);
  });

  testWidgets('opnieuw indelen opent het venster met de regel Sterktes', (
    tester,
  ) async {
    await _open(
      tester,
      setup: (http) => http.on(_index, 200, TrainingTeamsFixtures.screen()),
    );

    await _tap(tester, find.byKey(const ValueKey('training-redraw')));
    expect(find.byKey(const ValueKey('training-setup-sheet')), findsOneWidget);
    expect(find.text('Teams indelen'), findsOneWidget);
    // De regel Sterktes staat direct onder Speelsterkte.
    final strength = tester.getRect(
      find.byKey(const ValueKey('training-basis-strength')),
    );
    final row = tester.getRect(
      find.byKey(const ValueKey('training-setup-strengths')),
    );
    final points = tester.getRect(
      find.byKey(const ValueKey('training-basis-points')),
    );
    expect(row.top, greaterThanOrEqualTo(strength.bottom));
    expect(row.bottom, lessThanOrEqualTo(points.top));
    expect(
      tester.getSemantics(
        find.byKey(const ValueKey('training-setup-strengths')),
      ),
      isSemantics(isButton: true, hasTapAction: true),
    );

    // Sterktes gaat over het venster heen; terug is weer bij Indelen.
    await _tap(tester, find.byKey(const ValueKey('training-setup-strengths')));
    expect(
      find.byKey(const ValueKey('training-strength-sheet')),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('training-strength-sheet')), findsNothing);
    expect(find.byKey(const ValueKey('training-setup-sheet')), findsOneWidget);
  });

  group('vraag vooraf bij opnieuw indelen', () {
    // Na de ruil staan Kees en Piet omgedraaid.
    Map<String, dynamic> swapped({
      Object? scores,
    }) => TrainingTeamsFixtures.screen(
      scores: scores,
      players: [
        TrainingTeamsFixtures.player(id: 37, name: 'Kees Jansen', side: 'b'),
        TrainingTeamsFixtures.player(id: 41, name: 'Piet de Vries', side: 'a'),
        TrainingTeamsFixtures.player(id: 52, name: 'Tim Bakker'),
      ],
    );

    Future<FakeHttpAdapter> openAndSwap(
      WidgetTester tester, {
      Object? scores,
    }) async {
      final (_, http) = await _open(
        tester,
        setup: (http) => http
          ..on(_index, 200, TrainingTeamsFixtures.screen(scores: scores))
          ..on('POST $_base/swap', 200, swapped(scores: scores))
          ..on(
            'POST $_base/draw',
            200,
            TrainingTeamsFixtures.screen(scores: <String, int>{}),
          ),
      );
      await _tap(tester, find.byKey(const ValueKey('training-player-37')));
      await _tap(tester, find.byKey(const ValueKey('training-player-41')));
      expect(http.requestsTo('POST $_base/swap'), hasLength(1));
      return http;
    }

    Future<void> redraw(WidgetTester tester) async {
      await _tap(tester, find.byKey(const ValueKey('training-redraw')));
      await _tap(tester, find.byKey(const ValueKey('training-setup-draw')));
    }

    testWidgets('zonder ruil en zonder uitslag: meteen indelen', (
      tester,
    ) async {
      final (_, http) = await _open(
        tester,
        setup: (http) => http
          ..on(
            _index,
            200,
            TrainingTeamsFixtures.screen(scores: <String, int>{}),
          )
          ..on(
            'POST $_base/draw',
            200,
            TrainingTeamsFixtures.screen(scores: <String, int>{}),
          ),
      );

      await redraw(tester);
      expect(
        find.byKey(const ValueKey('training-teams-confirm-ok')),
        findsNothing,
      );
      expect(http.requestsTo('POST $_base/draw').single.body, {'teams': 2});
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    testWidgets('na met de hand ruilen: eerst vragen, Annuleren laat staan', (
      tester,
    ) async {
      final http = await openAndSwap(tester, scores: <String, int>{});

      await redraw(tester);
      expect(find.text('Opnieuw indelen?'), findsOneWidget);
      expect(find.textContaining('met de hand geruild'), findsOneWidget);
      expect(find.textContaining('Die vervalt'), findsNothing);
      await _tap(
        tester,
        find.byKey(const ValueKey('training-teams-confirm-cancel')),
      );
      expect(http.requestsTo('POST $_base/draw'), isEmpty);

      // Bevestigen deelt in; daarna is er niets meer met de hand geruild.
      await redraw(tester);
      await _tap(
        tester,
        find.byKey(const ValueKey('training-teams-confirm-ok')),
      );
      expect(http.requestsTo('POST $_base/draw'), hasLength(1));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await redraw(tester);
      expect(
        find.byKey(const ValueKey('training-teams-confirm-ok')),
        findsNothing,
      );
      expect(http.requestsTo('POST $_base/draw'), hasLength(2));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    testWidgets('ruil en uitslag: één vraag die allebei noemt', (tester) async {
      await openAndSwap(tester);

      await redraw(tester);
      expect(find.textContaining('met de hand geruild'), findsOneWidget);
      expect(find.textContaining('uitslag vervalt'), findsOneWidget);
      await _tap(
        tester,
        find.byKey(const ValueKey('training-teams-confirm-cancel')),
      );
    });
  });

  testWidgets('403 en 404 tonen een eigen lege staat', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on(_index, 403, {'message': 'Nee.'}),
    );
    expect(
      find.byKey(const ValueKey('training-teams-forbidden')),
      findsOneWidget,
    );
  });

  testWidgets('404: geen partijvorm', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on(_index, 404, {'message': 'Weg.'}),
    );
    expect(
      find.byKey(const ValueKey('training-teams-not-found')),
      findsOneWidget,
    );
  });

  testWidgets('serverfout: opnieuw proberen laadt alsnog', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(_index, 500, {'message': 'Kapot.'}),
    );
    expect(find.byKey(const ValueKey('training-teams-error')), findsOneWidget);

    http.on(_index, 200, TrainingTeamsFixtures.screen());
    await _tap(tester, find.byKey(const ValueKey('training-teams-retry')));
    expect(find.byKey(const ValueKey('training-board')), findsOneWidget);
  });

  testWidgets('wie niet mag indelen ziet de ploegen alleen', (tester) async {
    await _open(
      tester,
      teams: [
        {
          ...ApiFixtures.membership(abilities: ['training_points']),
        },
      ],
      setup: (http) =>
          http.on(_index, 200, TrainingTeamsFixtures.screen(mayAssign: false)),
    );

    expect(find.byKey(const ValueKey('training-board')), findsOneWidget);
    expect(find.byKey(const ValueKey('training-redraw')), findsNothing);
    expect(find.byKey(const ValueKey('training-clear')), findsNothing);
    expect(find.byKey(const Key('shell-actions')), findsNothing);
    // Delen mag wel.
    expect(find.byKey(const ValueKey('training-share')), findsOneWidget);
    expect(find.byKey(const ValueKey('training-pick-hint')), findsNothing);
    expect(find.byKey(const ValueKey('training-scoring')), findsOneWidget);
  });
}
