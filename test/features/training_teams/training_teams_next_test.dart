import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/widgets/widgets.dart';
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

Map<String, dynamic> _trainer() => {
  ...ApiFixtures.membership(role: 'trainer'),
  'sport': {
    'key': 'football',
    'positions': {'K': 'Keeper', 'MF': 'Middenvelder'},
  },
};

/// Opent de partijvorm.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [_trainer()],
    setup: setup,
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

/// Het getekende icoon [name] binnen [of].
Finder _glyph(Finder of, GlyphName name, {double? size}) => find.descendant(
  of: of,
  matching: find.byWidgetPredicate(
    (w) => w is Glyph && w.name == name && (size == null || w.size == size),
  ),
);

/// Is [key] een stickerknop?
Finder _sticker(String key) => find.descendant(
  of: find.byKey(ValueKey(key)),
  matching: find.byType(AppButtonBase),
);

void main() {
  testWidgets('indeling: getekende iconen en stickerknoppen', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on(_index, 200, TrainingTeamsFixtures.screen())
        ..on('POST $_base/draw', 200, TrainingTeamsFixtures.screen())
        ..on('POST $_base/draw-points', 200, TrainingTeamsFixtures.screen()),
    );

    final board = find.byKey(const ValueKey('training-board'));
    expect(_glyph(board, GlyphName.shuffle, size: 24), findsOneWidget);
    expect(
      _glyph(
        find.byKey(const ValueKey('training-result')),
        GlyphName.trophy,
        size: 18,
      ),
      findsOneWidget,
    );
    final scoring = find.byKey(const ValueKey('training-scoring'));
    expect(_glyph(scoring, GlyphName.chart, size: 18), findsOneWidget);
    expect(
      _glyph(
        find.byKey(const ValueKey('training-draw-points')),
        GlyphName.handshake,
        size: 17,
      ),
      findsOneWidget,
    );

    for (final key in [
      'training-redraw',
      'training-open-strengths',
      'training-open-setup',
      'training-copy',
      'training-draw-points',
    ]) {
      expect(_sticker(key), findsOneWidget, reason: key);
    }
    // De uitslagknoppen per ploeg blijven zacht, zoals op het web.
    expect(_sticker('training-won-a'), findsNothing);

    await _tap(tester, find.byKey(const ValueKey('training-redraw')));
    await _tap(tester, find.byKey(const ValueKey('training-teams-confirm-ok')));
    expect(http.requestsTo('POST $_base/draw'), hasLength(1));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await _tap(tester, find.byKey(const ValueKey('training-draw-points')));
    expect(http.requestsTo('POST $_base/draw-points'), hasLength(1));
  });

  testWidgets('geen indeling: Daan zegt het en indelen via de sheet', (
    tester,
  ) async {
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

    // Licht: Daan in plaats van het schudicoon (stickervel, regel 6); de
    // donkere vorm staat in `training_teams_board_test.dart`.
    final prompt = find.byKey(const ValueKey('training-draw-prompt'));
    expect(
      find.descendant(of: prompt, matching: find.byType(DaanBubble)),
      findsOneWidget,
    );
    expect(_glyph(prompt, GlyphName.shuffle, size: 40), findsNothing);
    expect(_sticker('training-open-setup'), findsOneWidget);
    expect(_sticker('training-open-strengths'), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('training-open-setup')));
    expect(find.byKey(const ValueKey('training-setup-sheet')), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('training-setup-count-3')));
    await _tap(tester, find.byKey(const ValueKey('training-setup-draw')));

    expect(http.requestsTo('POST $_base/draw').single.body, {'teams': 3});
    expect(find.byKey(const ValueKey('training-board')), findsOneWidget);
  });
}
