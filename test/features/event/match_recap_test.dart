import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/features/event/application/match_recap.dart';
import 'package:assistje/features/event/data/models/event_detail_models.dart';
import 'package:assistje/features/event/presentation/widgets/daan_chat.dart';
import 'package:assistje/features/event/presentation/widgets/event_recap_card.dart';
import 'package:assistje/features/wrapped/data/wrapped_share.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:assistje/l10n/generated/app_localizations_nl.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import 'event_fixtures.dart';

EventDetail _event(Map<String, dynamic> overrides) => EventDetail.fromJson({
  ...(EventFixtures.eventDetail(overrides)['data'] as Map<String, dynamic>),
});

void main() {
  final l10n = AppLocalizationsNl();

  Map<String, dynamic> played({
    bool isHome = false,
    int home = 1,
    int away = 3,
    List<Map<String, dynamic>> goals = const [],
    Map<String, dynamic>? motm,
  }) => {
    'type': 'match',
    'starts_at': '2026-12-05T11:30:00+01:00',
    'is_home': isHome,
    'home_team': 'Candia \'66 2',
    'away_team': 'Valleivogels 3',
    'home_score': home,
    'away_score': away,
    'cancelled_at': null,
    'goals': goals,
    'motm': motm,
  };

  test('de stand vanuit ons, scorers met assists, en de winnaar', () {
    final recap = MatchRecap.of(
      _event(
        played(
          goals: [
            {'minute': 70, 'type': 'goal', 'scorer': 'Joost Grootendorst'},
            {
              'minute': 12,
              'type': 'goal',
              'scorer': 'Joost Grootendorst',
              'assist': 'Bart den Hartog',
            },
            {'minute': 30, 'type': 'opponent_goal'},
            {'minute': 50, 'type': 'goal', 'scorer': 'Bart den Hartog'},
          ],
          motm: {
            'is_open': false,
            'opens_after': false,
            'eligible': [
              {'id': 1, 'name': 'Joost Grootendorst'},
              {'id': 2, 'name': 'Bart den Hartog'},
            ],
            'tally': [
              {'player_id': 1, 'votes': 4},
              {'player_id': 2, 'votes': 2},
            ],
          },
        ),
      ),
      teamName: 'Valleivogels 3',
    )!;

    expect((recap.ours, recap.theirs), (3, 1));
    expect(recap.result, RecapResult.win);
    expect(recap.scorersLine(), 'Joost 2×, Bart');
    expect(recap.scorers.first.assists, ['Bart']);
    expect(recap.motm.map((m) => m.name), ['Joost Grootendorst']);
    expect(recap.motmVotes, 4);
    expect(
      recap.shareText(l10n),
      'Valleivogels 3 3 – 1 Candia \'66 2\n'
      'Gewonnen! Zo zie ik het graag.\n'
      'Gescoord door Joost 2×, Bart\n'
      '🏆 Joost Grootendorst',
    );
  });

  test('na strafschoppen telt wie de serie won, niet de gelijke stand', () {
    // Wij spelen uit: 3–4 in de serie is voor ons.
    MatchRecap recap(String suffix, {String sport = ''}) => MatchRecap.of(
      _event({
        ...played(home: 2, away: 2),
        'competition': 'cup',
        'live': {
          'ended_at': DateTime.now().toIso8601String(),
          'result_suffix': suffix,
        },
      }),
      teamName: 'V',
      sport: sport,
    )!;
    final won = recap('3–4 n.s.');
    expect(won.result, RecapResult.win);
    expect(won.daanLine(l10n), l10n.recapDaanShootoutWin);
    expect(won.shootoutLine(l10n), '4–3 na strafschoppen');
    expect(won.shareText(l10n), contains('4–3 na strafschoppen'));
    expect(recap('4–3 n.s.').result, RecapResult.loss);
    expect(recap('4–3 n.s.').daanLine(l10n), l10n.recapDaanShootoutLoss);
    expect(
      recap('3–4 n.s.', sport: 'hockey').shootoutLine(l10n),
      '4–3 na shoot-outs',
    );
  });

  test('geen nabeschouwing zolang er nog gespeeld kan worden', () {
    MatchRecap? recap(Map<String, dynamic> live, {String cup = 'cup'}) =>
        MatchRecap.of(
          _event({...played(away: 1), 'competition': cup, 'live': live}),
          teamName: 'V',
        );
    final now = DateTime.now();
    String ago(Duration d) => now.subtract(d).toUtc().toIso8601String();

    expect(recap({'is_live': true}), isNull, reason: 'nog bezig');
    final justEnded = {'ended_at': ago(const Duration(minutes: 5))};
    expect(recap(justEnded), isNull, reason: 'verlenging kan nog');
    expect(recap(justEnded, cup: 'league'), isNotNull);
    expect(recap({'ended_at': ago(const Duration(hours: 2))}), isNotNull);
  });

  test('scorers: geen eigen doelpunt van hen, twee Tims voluit', () {
    final recap = MatchRecap.of(
      _event(
        played(
          goals: [
            {
              'minute': 1,
              'type': 'goal',
              'scorer': 'Eigen doelpunt Candia',
              'opponent_own_goal': true,
            },
            {'minute': 2, 'type': 'goal', 'scorer': 'Tim Bos'},
            {'minute': 3, 'type': 'goal', 'scorer': 'Tim Smit'},
            {'minute': 4, 'type': 'goal', 'scorer': 'Bram Vos'},
          ],
        ),
      ),
      teamName: 'V',
    )!;
    expect(recap.scorersLine(), 'Tim Bos, Tim Smit, Bram');
  });

  test('zonder stand geen nabeschouwing', () {
    expect(
      MatchRecap.of(_event({...played(), 'home_score': null}), teamName: 'V'),
      isNull,
    );
  });

  testWidgets('Daan typt: de kaart groeit niet mee', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: DaanChat(lines: [ChatLine('Eerste'), ChatLine('Tweede')]),
          ),
        ),
      ),
    );
    double height() => tester.getSize(find.byType(DaanChat)).height;
    final first = height();
    await tester.pump(const Duration(milliseconds: 1000));
    expect(height(), first);
    await tester.pumpAndSettle();
    expect(height(), first);
  });

  testWidgets('de kaart', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 760));
    final recap = MatchRecap.of(
      _event(
        played(
          goals: [
            {
              'minute': 12,
              'type': 'goal',
              'scorer': 'Joost Grootendorst',
              'assist': 'Bart den Hartog',
            },
            {'minute': 50, 'type': 'goal', 'scorer': 'Bart den Hartog'},
            {'minute': 70, 'type': 'goal', 'scorer': 'Joost Grootendorst'},
          ],
          motm: {
            'is_open': false,
            'opens_after': false,
            'eligible': [
              {'id': 1, 'name': 'Peter Lagerweij'},
              {'id': 2, 'name': 'Tim van de Weerdhof'},
              {'id': 3, 'name': 'Erwin van de Brink'},
            ],
            'tally': [
              {'player_id': 1, 'votes': 2},
              {'player_id': 2, 'votes': 2},
              {'player_id': 3, 'votes': 2},
            ],
          },
        ),
      ),
      teamName: 'Valleivogels 3',
    )!;
    final shared = <WrappedShareRequest>[];
    Widget app(Widget child) => ProviderScope(
      overrides: [wrappedSharerProvider.overrideWithValue(_FakeSharer(shared))],
      child: MaterialApp(
        locale: const Locale('nl'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light('#006837'),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ),
      ),
    );

    // Het plaatje.
    await tester.pumpWidget(
      app(
        SizedBox(
          width: MatchRecapImage.width,
          child: MatchRecapImage(recap: recap),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Peter, Tim en Erwin', findRichText: true),
      findsOneWidget,
    );
    if (const bool.fromEnvironment('SHOT')) {
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile(
          '/private/tmp/claude-501/s/761613956766/scratchpad/recap.png',
        ),
      );
    }

    // In de kaart op de pagina: titel, Daan en de speler van de wedstrijd;
    // delen tekent het plaatje en geeft het door.
    await tester.pumpWidget(app(EventRecapSection(recap: recap)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      // The hidden copy that keeps the room free cannot be tapped.
      find.textContaining('Gescoord door', findRichText: true).hitTestable(),
      findsNothing,
    );
    await tester.pumpAndSettle();
    expect(find.text('DAANS NABESCHOUWING'), findsOneWidget);
    // Het gesprekje: eerst typt Daan, dan komen de ballonnen na elkaar.
    final chat = find.byKey(const ValueKey('event-recap-chat'));
    expect(chat, findsOneWidget);
    expect(
      find.textContaining('Gescoord door', findRichText: true),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(chat).label,
      contains('Speler van de wedstrijd is gedeeld: Peter, Tim en Erwin.'),
    );
    // R7: delen is overal de drie verbonden bolletjes.
    expect(find.byIcon(PhosphorIconsBold.shareNetwork), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('Delen in de groepsapp'));
      for (var i = 0; i < 20 && shared.isEmpty; i++) {
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(shared, hasLength(1));
    expect(shared.single.bytes, isNotEmpty);
    expect(shared.single.title, startsWith('Valleivogels 3 3 – 1'));
  });
}

class _FakeSharer extends WrappedSharer {
  _FakeSharer(this.shared);

  final List<WrappedShareRequest> shared;

  @override
  Future<void> share(WrappedShareRequest request, {Rect? origin}) async =>
      shared.add(request);
}
