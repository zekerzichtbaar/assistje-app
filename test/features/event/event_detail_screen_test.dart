import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../savings/savings_fixtures.dart';
import 'event_fixtures.dart';

const _detail = 'GET /teams/3/events/412';
const _rsvp = 'PATCH /teams/3/events/412/attendance';
const _agenda = 'GET /teams/3/agenda';
const _future = '2099-10-11T14:30:00+02:00';
const _past = '2020-10-11T14:30:00+02:00';

const Map<String, bool> _features = {
  'motm': true,
  'carpool': true,
  'absence_reason': true,
};

/// Start ingelogd met [membership], zet het event-detail klaar en opent
/// `/events/412`. Geeft de backend terug.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  required Map<String, dynamic> detail,
  Map<String, dynamic>? membership,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [membership ?? ApiFixtures.membership(features: _features)],
    setup: (http) {
      http.on(_detail, 200, detail);
      setup?.call(http);
    },
  );
  unawaited(container.read(routerProvider).push(AppRoutes.event(412)));
  await pumpUntilFound(
    tester,
    find.byKey(const ValueKey('event-detail-screen')),
  );
  await tester.pumpAndSettle();
  return (container, backend.http);
}

/// De beheeracties staan in de topbar onder de ⋯.
Future<void> _openActions(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('shell-actions')));
  await tester.pumpAndSettle();
}

Finder _inScreen(Finder finder) => find.descendant(
  of: find.byKey(const ValueKey('event-detail-screen')),
  matching: finder,
);

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    300,
    scrollable: _inScreen(find.byType(Scrollable)).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('toont info, RSVP, opkomst, carpool en de lijst', (tester) async {
    await _open(
      tester,
      detail: EventFixtures.withMe({
        'starts_at': _future,
        'meet_at': '2099-10-11T13:15:00+02:00',
        'ends_at': '2099-10-11T16:15:00+02:00',
      }),
    );

    // De naam staat al in de balk en op het veld: niet nog eens in de kaart.
    expect(find.byKey(const ValueKey('event-full-title')), findsNothing);
    expect(find.text('COMPETITIE'), findsOneWidget);
    expect(find.text('UIT'), findsOneWidget);
    expect(find.text('Sportpark Arnhemia'), findsOneWidget);
    expect(find.text('Witte sokken mee.'), findsOneWidget);
    expect(find.text('Veld 2'), findsOneWidget);
    expect(find.text('Kleedkamer 4'), findsOneWidget);
    expect(find.text('J. de Vries'), findsOneWidget);
    // Eigen RSVP: afwezig gekozen, met reden.
    expect(find.byKey(const ValueKey('event-rsvp-present')), findsOneWidget);
    expect(find.byKey(const ValueKey('event-rsvp-nonplay')), findsOneWidget);
    expect(find.text('Reden: Ziek'), findsOneWidget);
    expect(find.byKey(const ValueKey('event-rsvp-locked')), findsNothing);
    // Geen trainer: geen knop naar de aanwezigheid.
    expect(find.byKey(const ValueKey('event-action-attendance')), findsNothing);
    // Wedstrijd nog niet gespeeld: geen MOTM.
    expect(find.byKey(const ValueKey('event-motm')), findsNothing);

    await _scrollTo(tester, find.byKey(const ValueKey('event-responses')));
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == '11 van 14 gereageerd',
      ),
      findsOneWidget,
    );

    await _scrollTo(tester, find.byKey(const ValueKey('event-carpool')));
    expect(find.text('Trainer Tom'), findsWidgets);
    expect(find.text('3 PLEKKEN'), findsOneWidget);
    expect(find.text('+ Ik rijd'), findsOneWidget);

    await _scrollTo(tester, find.byKey(const ValueKey('event-group-staff')));
    expect(find.byKey(const ValueKey('event-group-present')), findsOneWidget);
    // (Kees staat ook op de vlaggersregel in de dienstenkaart.)
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('event-group-present')),
        matching: find.text('Kees Jansen'),
      ),
      findsOneWidget,
    );
    // De keeper is een sticker zonder tekst; VoiceOver leest "keeper".
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'keeper',
      ),
      findsOneWidget,
    );
    expect(find.text('1/1'), findsOneWidget);
    await _scrollTo(tester, find.byKey(const ValueKey('event-group-absent')));
    // Jouw rij: je naam plus het label "Jij" (R11; de dienstenkaart heeft
    // een eigen Jij-label).
    final absent = find.byKey(const ValueKey('event-group-absent'));
    expect(
      find.descendant(of: absent, matching: find.text('Piet Bakker')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: absent, matching: find.byType(YouTag)),
      findsOneWidget,
    );
  });

  testWidgets('RSVP met reden-sheet: PATCH en de agenda ververst', (
    tester,
  ) async {
    var answered = false;
    final (container, http) = await _open(
      tester,
      detail: EventFixtures.withMe({
        'starts_at': _future,
        'my_status': 'present',
        'my_reason': null,
      }),
      setup: (http) {
        http.routes[_rsvp] = (_) {
          answered = true;
          return FakeResponse(200, ApiFixtures.attendanceResponse());
        };
        http.routes[_detail] = (_) => FakeResponse(
          200,
          EventFixtures.withMe({
            'starts_at': _future,
            'my_status': answered ? 'absent' : 'present',
            'my_reason': answered ? 'Ziek' : null,
          }),
        );
      },
    );
    final agendaBefore = http.requestsTo(_agenda).length;

    await tester.tap(find.byKey(const ValueKey('event-rsvp-absent')));
    await tester.pumpAndSettle();
    // Team vraagt een reden: eerst de sheet, nog niets verstuurd.
    expect(find.byKey(const ValueKey('reason-input')), findsOneWidget);
    expect(http.requestsTo(_rsvp), isEmpty);

    // Kiezen, dan Afmelden.
    await tester.tap(find.byKey(const ValueKey('reason-quick-Ziek')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('reason-submit')));
    await tester.pumpAndSettle();

    expect(http.requestsTo(_rsvp).single.body, {
      'status': 'absent',
      'reason': 'Ziek',
    });
    expect(find.text('Reden: Ziek'), findsOneWidget);

    // Terug naar de agenda: die haalt het nieuwe antwoord op.
    container.read(routerProvider).pop();
    await tester.pumpAndSettle();
    expect(http.requestsTo(_agenda).length, greaterThan(agendaBefore));
  });

  testWidgets('deadline en boete onder de knoppen tot je antwoordt', (
    tester,
  ) async {
    const warning = {
      'deadline': '2099-10-09T14:30:00+02:00',
      'amount_cents': 500,
    };
    final line = find.byKey(const ValueKey('event-fine-warning'));
    Map<String, dynamic> detail(Map<String, dynamic> overrides) =>
        EventFixtures.withMe({
          'starts_at': _future,
          'my_reason': null,
          'fine_warning': warning,
          ...overrides,
        });

    final (_, http) = await _open(
      tester,
      detail: detail({'my_status': 'pending'}),
    );
    expect(line, findsOneWidget);
    // Far away, so with the date; the time as the device shows it (CI runs
    // in UTC).
    final at = DateTime.parse(warning['deadline']! as String).toLocal();
    final time = DateFormat('HH:mm').format(at);
    expect(
      find.descendant(
        of: line,
        matching: find.text('UITERLIJK VR 9 OKT $time · €\u00a05 BOETE'),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Reageer uiterlijk vrijdag 9 oktober $time, anders €\u00a05 boete',
      ),
      findsOneWidget,
    );

    // Answered: gone at once, also when the server still sends it along.
    http.on(
      'PATCH /teams/3/events/412/attendance',
      200,
      ApiFixtures.attendanceResponse(status: 'present', reason: null),
    );
    http.on(_detail, 200, detail({'my_status': 'present'}));
    await tester.tap(find.byKey(const ValueKey('event-rsvp-present')));
    await tester.pumpAndSettle();
    expect(line, findsNothing);
  });

  testWidgets('RSVP vast als can_change uit staat', (tester) async {
    final (_, http) = await _open(
      tester,
      detail: EventFixtures.withMe({
        'starts_at': _past,
        'can_change': false,
        'my_status': 'pending',
        'fine_warning': {
          'deadline': '2099-10-09T14:30:00+02:00',
          'amount_cents': 500,
        },
      }),
    );

    expect(find.byKey(const ValueKey('event-rsvp-locked')), findsOneWidget);
    expect(find.byKey(const ValueKey('event-fine-warning')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('event-rsvp-present')));
    await tester.pumpAndSettle();
    expect(http.requestsTo(_rsvp), isEmpty);
  });

  testWidgets('MOTM: stemmen op een ander, niet op jezelf', (tester) async {
    final (_, http) = await _open(
      tester,
      detail: EventFixtures.withMe({
        'starts_at': _past,
        'can_change': false,
        'motm': EventFixtures.openMotm(),
      }),
      setup: (http) => http.on(
        'POST /teams/3/events/412/motm',
        200,
        EventFixtures.motmVote(),
      ),
    );

    expect(find.byKey(const ValueKey('event-motm')), findsOneWidget);
    expect(find.text('Stem op je uitblinker (niet jezelf):'), findsOneWidget);
    expect(find.byKey(const ValueKey('motm-candidate-42')), findsNothing);
    expect(find.byKey(const ValueKey('motm-my-vote')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('motm-candidate-37')));
    await tester.pumpAndSettle();

    expect(http.requestsTo('POST /teams/3/events/412/motm').single.body, {
      'voted_player_id': 37,
    });
    expect(find.byKey(const ValueKey('motm-my-vote')), findsOneWidget);
  });

  testWidgets('MOTM dicht: winnaar en stand', (tester) async {
    await _open(
      tester,
      detail: EventFixtures.eventDetail({
        'starts_at': _past,
        'can_change': false,
        'motm': {
          ...EventFixtures.openMotm(),
          'is_open': false,
          'tally': [
            {'player_id': 44, 'votes': 3},
            {'player_id': 37, 'votes': 1},
          ],
        },
      }),
    );

    expect(find.byKey(const ValueKey('motm-winner')), findsOneWidget);
    expect(find.text('Joris Smit'), findsWidgets);
    expect(find.text('3 STEMMEN'), findsOneWidget);
  });

  testWidgets('carpool: aanmelden met plekken', (tester) async {
    final (_, http) = await _open(
      tester,
      detail: EventFixtures.eventDetail({'starts_at': _future}),
      setup: (http) => http.on(
        'POST /teams/3/events/412/carpool',
        201,
        EventFixtures.carpoolOffer(),
      ),
    );

    await _scrollTo(tester, find.byKey(const ValueKey('carpool-open')));
    await tester.tap(find.byKey(const ValueKey('carpool-open')));
    await tester.pumpAndSettle();
    expect(find.text('Hoe ga je naar de wedstrijd?'), findsOneWidget);
    expect(find.byKey(const ValueKey('carpool-seats')), findsOneWidget);
    // De hoofdknop over de volle breedte: 52 hoog.
    expect(
      tester.getSize(find.byKey(const ValueKey('carpool-submit'))).height,
      52,
    );

    await tester.tap(find.byKey(const ValueKey('carpool-seats-less')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('carpool-submit')));
    await tester.pumpAndSettle();

    expect(http.requestsTo('POST /teams/3/events/412/carpool').single.body, {
      'mode': 'from_club',
      'seats': 3,
    });
    expect(find.text('Ruud de Rijder'), findsOneWidget);
    expect(find.text('Mijn rit bewerken'), findsOneWidget);
  });

  testWidgets('carpool alleen met de feature', (tester) async {
    await _open(
      tester,
      membership: ApiFixtures.membership(),
      detail: EventFixtures.eventDetail({'starts_at': _future}),
    );

    expect(find.byKey(const ValueKey('event-carpool')), findsNothing);
  });

  testWidgets('trainer ziet de knop naar de aanwezigheid', (tester) async {
    await _open(
      tester,
      membership: ApiFixtures.membership(role: 'trainer', features: _features),
      detail: EventFixtures.eventDetail({
        'starts_at': _future,
        'is_trainer': true,
      }),
    );

    expect(find.byKey(const ValueKey('event-action-lineup')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('event-action-attendance')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('event-action-attendance')));
    await tester.pumpAndSettle();
    expect(currentTitle(tester), 'Aanwezigheid');
    // Het echte aanwezigheidsscherm, geen placeholder meer.
    expect(find.byKey(const ValueKey('attendance-screen')), findsOneWidget);
  });

  testWidgets('trainer: Daan port wie nog open staat', (tester) async {
    final (_, http) = await _open(
      tester,
      membership: ApiFixtures.membership(role: 'trainer', features: _features),
      detail: EventFixtures.eventDetail({
        'starts_at': _future,
        'is_trainer': true,
      }),
      setup: (http) =>
          http.on('POST /teams/3/events/412/attendance/nudge', 200, {
            'data': {'sent': 3, 'next_at': '2099-01-01T08:00:00+01:00'},
          }),
    );

    final button = find.byKey(const ValueKey('event-nudge'));
    await _scrollTo(tester, button);
    expect(find.text('Daan port ze (3 open)'), findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(
      http.requestsTo('POST /teams/3/events/412/attendance/nudge'),
      hasLength(1),
    );
    expect(find.byKey(const ValueKey('event-nudge-done')), findsOneWidget);
    expect(
      find.text('Gedaan: 3 mensen kregen een duwtje van me.'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('speler: geen porknop', (tester) async {
    await _open(
      tester,
      detail: EventFixtures.eventDetail({'starts_at': _future}),
    );
    expect(find.byKey(const ValueKey('event-nudge')), findsNothing);
  });

  testWidgets('toeschouwer: geen RSVP en geen beheerknoppen', (tester) async {
    await _open(
      tester,
      membership: ApiFixtures.membership(
        role: 'spectator',
        features: _features,
      ),
      detail: EventFixtures.eventDetail({
        'starts_at': _future,
        'my_status': null,
        'my_reason': null,
        'can_rsvp': false,
        'can_change': false,
      }),
    );

    expect(find.byKey(const ValueKey('event-info')), findsOneWidget);
    expect(find.byKey(const ValueKey('event-rsvp')), findsNothing);
    expect(find.byKey(const ValueKey('event-actions')), findsNothing);
  });

  testWidgets('afgelast: melding en geen RSVP', (tester) async {
    await _open(
      tester,
      detail: EventFixtures.withMe({
        'starts_at': _future,
        'cancelled_at': '2099-10-01T10:00:00+02:00',
      }),
    );

    expect(find.byKey(const ValueKey('event-cancelled')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('event-cancelled-notice')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('event-rsvp')), findsNothing);
  });

  testWidgets('weggehaald: dat staat er, met een weg naar de agenda', (
    tester,
  ) async {
    final (container, _) = await _open(
      tester,
      detail: EventFixtures.eventDetail(),
      setup: (http) => http.on(_detail, 404, {'message': 'Niet gevonden.'}),
    );
    expect(find.text('Dit staat niet meer in de agenda'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('event-to-agenda')));
    await tester.pumpAndSettle();
    expect(container.read(routerProvider).state.uri.path, AppRoutes.agenda);
  });

  testWidgets('fout bij laden: melding en opnieuw proberen', (tester) async {
    final (_, http) = await _open(
      tester,
      detail: EventFixtures.eventDetail(),
      setup: (http) => http.on(_detail, 500, {'message': 'Server Error'}),
    );

    expect(find.byKey(const ValueKey('event-error')), findsOneWidget);
    expect(find.textContaining('Server Error'), findsNothing);
    // De kop zegt wat er niet laadt (het soort is dan nog niet bekend).
    expect(find.text('Agenda-item laden mislukt'), findsOneWidget);
    expect(currentTitle(tester), 'Activiteit');

    http.on(_detail, 200, EventFixtures.eventDetail({'starts_at': _future}));
    await tester.tap(find.byKey(const ValueKey('event-retry')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('event-error')), findsNothing);
    expect(find.byKey(const ValueKey('event-info')), findsOneWidget);
  });

  group('wedstrijd: eerst je antwoord (scherm 1)', () {
    Finder inCard(String card, Finder finder) =>
        find.descendant(of: find.byKey(ValueKey(card)), matching: finder);

    testWidgets('je antwoord en de knoppen direct onder het veld, het '
        'praktische eronder, de tijd één keer', (tester) async {
      await _open(
        tester,
        membership: ApiFixtures.membership(
          role: 'trainer',
          features: _features,
        ),
        detail: EventFixtures.withMe({
          'starts_at': _future,
          'meet_at': '2099-10-11T13:15:00+02:00',
          'ends_at': '2099-10-11T16:15:00+02:00',
          'is_trainer': true,
        }),
      );

      Rect rect(String key) => tester.getRect(find.byKey(ValueKey(key)));
      // Veld, dan je antwoord, dan het praktische.
      expect(
        rect('event-answer').top,
        greaterThan(rect('event-match-hero').bottom),
      );
      expect(rect('event-info').top, greaterThan(rect('event-answer').bottom));
      for (final option in ['present', 'absent', 'nonplay']) {
        expect(
          inCard('event-answer', find.byKey(ValueKey('event-rsvp-$option'))),
          findsOneWidget,
        );
      }
      expect(inCard('event-answer', find.text('Reden: Ziek')), findsOneWidget);
      expect(
        inCard('event-answer', find.byKey(const ValueKey('event-actions'))),
        findsOneWidget,
      );
      // Plaats, opmerking en bondsgegevens zakken één kaart.
      expect(inCard('event-info', find.text('Sportpark Arnhemia')), findsOne);
      expect(inCard('event-info', find.text('Witte sokken mee.')), findsOne);
      expect(inCard('event-info', find.text('Kleedkamer 4')), findsOne);
      expect(
        inCard('event-info', find.byKey(const ValueKey('event-rsvp'))),
        findsNothing,
      );
      // De aftrap staat op het bordje; de kaart noemt alleen het einde.
      // Tijden in de tijdzone van het toestel (CI draait op UTC).
      String hm(String iso) {
        final d = DateTime.parse(iso).toLocal();
        return '${d.hour.toString().padLeft(2, '0')}:'
            '${d.minute.toString().padLeft(2, '0')}';
      }

      expect(find.text(hm(_future)), findsOneWidget);
      final times = tester.widget<Text>(
        find.byKey(const ValueKey('event-times')),
      );
      expect(
        times.textSpan!.toPlainText(),
        'EIND\u00A0${hm('2099-10-11T16:15:00+02:00')}',
      );
    });

    testWidgets('een lange naam staat wel voluit in de kaart', (tester) async {
      await _open(
        tester,
        detail: EventFixtures.withMe({
          'starts_at': _future,
          'home_team': 'Sportvereniging Arnhemia 2',
          'away_team': 'Vogels 3',
        }),
      );
      expect(
        inCard('event-info', find.byKey(const ValueKey('event-full-title'))),
        findsOneWidget,
      );
    });

    testWidgets('een training houdt de oude volgorde', (tester) async {
      await _open(
        tester,
        detail: EventFixtures.withMe({
          'type': 'training',
          'title': 'Training',
          'starts_at': _future,
        }),
      );
      expect(find.byKey(const ValueKey('event-answer')), findsNothing);
      expect(
        inCard('event-info', find.byKey(const ValueKey('event-rsvp-present'))),
        findsOneWidget,
      );
      // Zonder veld staat de begintijd gewoon in de kaart.
      expect(find.textContaining('START'), findsOneWidget);
    });
  });

  group('trainer: bewerken, afgelasten, verwijderen', () {
    final trainer = ApiFixtures.membership(
      role: 'trainer',
      features: _features,
    );
    final detail = EventFixtures.eventDetail({
      'starts_at': _future,
      'is_trainer': true,
      'can_cancel': true,
    });

    testWidgets('trainer ziet bewerken, afgelasten en verwijderen', (
      tester,
    ) async {
      await _open(tester, membership: trainer, detail: detail);
      await _openActions(tester);
      expect(find.byKey(const ValueKey('event-trainer-edit')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('event-trainer-cancel')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('event-trainer-delete')),
        findsOneWidget,
      );
    });

    testWidgets('bondsevent: geen afgelasten-knop', (tester) async {
      await _open(
        tester,
        membership: trainer,
        detail: EventFixtures.eventDetail({
          'starts_at': _future,
          'is_trainer': true,
        }),
      );
      await _openActions(tester);
      expect(find.byKey(const ValueKey('event-trainer-edit')), findsOneWidget);
      expect(find.byKey(const ValueKey('event-trainer-cancel')), findsNothing);
    });

    testWidgets('speler ziet geen beheerknoppen', (tester) async {
      await _open(tester, detail: detail);
      expect(find.byKey(const Key('shell-actions')), findsNothing);
    });

    testWidgets('demo-trainer ziet geen beheerknoppen', (tester) async {
      final demo = {
        ...trainer,
        'team': {...trainer['team'] as Map<String, dynamic>, 'is_demo': true},
      };
      await _open(tester, membership: demo, detail: detail);
      expect(find.byKey(const Key('shell-actions')), findsNothing);
    });

    testWidgets('afgelasten: eerst bevestigen, dan POST en verversen', (
      tester,
    ) async {
      const cancel = 'POST /teams/3/schedule/412/cancel';
      final (_, http) = await _open(
        tester,
        membership: trainer,
        detail: detail,
        setup: (http) => http.on(
          cancel,
          200,
          EventFixtures.eventDetail({
            'starts_at': _future,
            'can_cancel': true,
            'cancelled_at': '2099-10-01T10:00:00+02:00',
          }),
        ),
      );

      await _openActions(tester);

      await tester.tap(find.byKey(const ValueKey('event-trainer-cancel')));
      await tester.pumpAndSettle();
      expect(find.text('Afgelasten?'), findsOneWidget);
      expect(find.textContaining('boete'), findsNothing);

      // Terug: er gebeurt niets.
      await tester.tap(find.byKey(const ValueKey('schedule-confirm-back')));
      await tester.pumpAndSettle();
      expect(http.requestsTo(cancel), isEmpty);

      final detailsBefore = http.requestsTo(_detail).length;
      // Het detail komt na het afgelasten terug als afgelast.
      http.on(
        _detail,
        200,
        EventFixtures.eventDetail({
          'starts_at': _future,
          'is_trainer': true,
          'can_cancel': true,
          'cancelled_at': '2099-10-01T10:00:00+02:00',
        }),
      );
      await _openActions(tester);
      await tester.tap(find.byKey(const ValueKey('event-trainer-cancel')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('schedule-confirm-ok')));
      await tester.pumpAndSettle();

      expect(http.requestsTo(cancel), hasLength(1));
      expect(http.requestsTo(_detail).length, greaterThan(detailsBefore));
      expect(
        find.byKey(const ValueKey('event-cancelled-notice')),
        findsOneWidget,
      );
      await _openActions(tester);
      expect(
        find.byKey(const ValueKey('event-trainer-uncancel')),
        findsOneWidget,
      );
    });

    for (final type in ['match', 'training']) {
      testWidgets(
        'afgelasten ($type): zegt welke boetes vervallen, als de server dat zegt',
        (tester) async {
          await _open(
            tester,
            membership: trainer,
            detail: EventFixtures.eventDetail({
              'type': type,
              'starts_at': _future,
              'is_trainer': true,
              'can_cancel': true,
              'fines_lapsing_on_cancel': 2,
            }),
          );
          await _openActions(tester);
          await tester.tap(find.byKey(const ValueKey('event-trainer-cancel')));
          await tester.pumpAndSettle();

          expect(
            find.textContaining(
              'De 2 open boetes voor niet reageren vervallen.',
            ),
            findsOneWidget,
          );
        },
      );
    }

    testWidgets('gaat toch door: DELETE …/cancel', (tester) async {
      const uncancel = 'DELETE /teams/3/schedule/412/cancel';
      final (_, http) = await _open(
        tester,
        membership: trainer,
        detail: EventFixtures.eventDetail({
          'starts_at': _future,
          'is_trainer': true,
          'can_cancel': true,
          'cancelled_at': '2099-10-01T10:00:00+02:00',
        }),
        setup: (http) => http.on(
          uncancel,
          200,
          EventFixtures.eventDetail({'starts_at': _future}),
        ),
      );

      await _openActions(tester);

      await tester.tap(find.byKey(const ValueKey('event-trainer-uncancel')));
      await tester.pumpAndSettle();
      expect(find.text('Gaat het toch door?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('schedule-confirm-ok')));
      await tester.pumpAndSettle();

      expect(http.requestsTo(uncancel), hasLength(1));
    });

    testWidgets('verwijderen: bevestigen, DELETE en terug naar de agenda', (
      tester,
    ) async {
      const delete = 'DELETE /teams/3/schedule/412';
      final (container, http) = await _open(
        tester,
        membership: trainer,
        detail: detail,
        setup: (http) => http.on(delete, 204),
      );
      final agendaBefore = http.requestsTo(_agenda).length;

      await _openActions(tester);

      await tester.tap(find.byKey(const ValueKey('event-trainer-delete')));
      await tester.pumpAndSettle();
      expect(find.text('Uit de agenda halen?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('schedule-confirm-ok')));
      await tester.pumpAndSettle();

      expect(http.requestsTo(delete), hasLength(1));
      expect(container.read(routerProvider).state.uri.path, AppRoutes.agenda);
      expect(http.requestsTo(_agenda).length, greaterThan(agendaBefore));
      expect(find.text('Uit de agenda gehaald'), findsOneWidget);
    });

    testWidgets('a training from a series: the later ones can go along', (
      tester,
    ) async {
      const delete = 'DELETE /teams/3/schedule/412';
      final (container, http) = await _open(
        tester,
        membership: trainer,
        detail: EventFixtures.eventDetail({
          'type': 'training',
          'starts_at': '2099-10-13T20:00:00+02:00',
          'following_count': 6,
        }),
        setup: (http) => http.on(delete, 204),
      );
      await _openActions(tester);
      await tester.tap(find.byKey(const ValueKey('event-trainer-delete')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('nog 6 trainingen op dinsdag'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('schedule-delete-following')));
      await tester.pumpAndSettle();

      expect(
        http.requestsTo(delete).single.options.uri.queryParameters['following'],
        '1',
      );
      expect(find.text('7 trainingen uit de agenda gehaald'), findsOneWidget);
      expect(container.read(routerProvider).state.uri.path, AppRoutes.agenda);
    });

    testWidgets('verwijderen mislukt: toast, blijft staan', (tester) async {
      final (container, _) = await _open(
        tester,
        membership: trainer,
        detail: detail,
        setup: (http) => http.on('DELETE /teams/3/schedule/412', 403, {
          'message': 'Dit kan niet in het demoteam.',
        }),
      );

      await _openActions(tester);

      await tester.tap(find.byKey(const ValueKey('event-trainer-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('schedule-confirm-ok')));
      await tester.pumpAndSettle();

      expect(find.text('Verwijderen mislukt'), findsOneWidget);
      expect(find.text('Dit kan niet in het demoteam.'), findsOneWidget);
      expect(container.read(routerProvider).state.uri.path, '/events/412');
    });

    testWidgets('bewerken opent het formulier met dit event', (tester) async {
      final (container, _) = await _open(
        tester,
        membership: trainer,
        detail: detail,
        setup: (http) => http.on('GET /teams/3/schedule/options', 200, {
          'data': {'team_name': 'Vogels 3'},
        }),
      );

      await _openActions(tester);

      await tester.tap(find.byKey(const ValueKey('event-trainer-edit')));
      await pumpUntilFound(tester, find.byKey(const ValueKey('schedule-form')));

      final uri = container.read(routerProvider).state.uri;
      expect(uri.path, AppRoutes.schedule);
      expect(uri.queryParameters['event'], '412');
      expect(currentTitle(tester), 'match bewerken');
      expect(find.text('Sportpark Arnhemia'), findsOneWidget);
    });
  });

  group('laatst gewijzigd (changed_by)', () {
    testWidgets('door de speler zelf: voornaam + zelf', (tester) async {
      await _open(
        tester,
        detail: EventFixtures.eventDetail({'starts_at': _future}),
      );
      final toggle = _inScreen(
        find.byKey(const ValueKey('event-player-toggle-p37')),
      );
      await _scrollTo(tester, toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          RegExp(r'Laatst gewijzigd: 08 okt 2026, \d\d:02 door Kees zelf'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('door een ander: volledige naam; zonder antwoord: —', (
      tester,
    ) async {
      final base = EventFixtures.eventDetailData();
      final players = [
        for (final p in base['players'] as List<dynamic>)
          {
            ...(p as Map<String, dynamic>),
            if (p['row_key'] == 'p37')
              'changed_by': {'name': 'Trainer Tom', 'self': false},
            if (p['row_key'] == 'u51') 'responded_at': null,
          },
      ];
      await _open(
        tester,
        detail: EventFixtures.eventDetail({
          'starts_at': _future,
          'players': players,
        }),
      );
      for (final key in ['p37', 'u51']) {
        final toggle = _inScreen(
          find.byKey(ValueKey('event-player-toggle-$key')),
        );
        await _scrollTo(tester, toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
      }
      expect(find.textContaining('door Trainer Tom'), findsOneWidget);
      expect(find.text('Laatst gewijzigd: —'), findsOneWidget);
    });
  });

  group('inleg bij een activiteit (savings_pot)', () {
    Map<String, dynamic> pot([Map<String, dynamic> overrides = const {}]) => {
      'id': 7,
      'name': 'Bowlen',
      'amount_cents': 1250,
      'one_off': true,
      'paid_count': 3,
      'participant_count': 8,
      'open_cents': 6250,
      'i_paid': false,
      'i_refund': false,
      'i_refunded': false,
      ...overrides,
    };

    testWidgets('geen pot, penningmeester: "Inleg vragen" opent het '
        'formulier met deze activiteit', (tester) async {
      final (_, http) = await _open(
        tester,
        detail: EventFixtures.eventDetail({
          'type': 'activity',
          'starts_at': _future,
          'savings_pot': null,
          'can_start_savings': true,
        }),
        setup: (http) => http.on(
          'GET /teams/3/savings/create',
          200,
          SavingsFixtures.createOptions(presetEventId: 412),
        ),
      );
      final start = _inScreen(
        find.byKey(const ValueKey('event-savings-start')),
      );
      await _scrollTo(tester, start);
      expect(
        find.text(
          'Vraag iedereen die meedoet om een bedrag, en houd bij wie betaald heeft.',
        ),
        findsOneWidget,
      );
      await tester.tap(start);
      await pumpUntilFound(
        tester,
        find.byKey(const ValueKey('savings-form-screen')),
      );
      final request = http.requestsTo('GET /teams/3/savings/create').single;
      expect(request.options.uri.queryParameters['event'], '412');
    });

    testWidgets('geen pot en geen recht: geen kaart; wedstrijd: nooit', (
      tester,
    ) async {
      await _open(
        tester,
        detail: EventFixtures.eventDetail({
          'type': 'activity',
          'starts_at': _future,
          'savings_pot': null,
          'can_start_savings': false,
        }),
      );
      expect(find.byKey(const ValueKey('event-savings')), findsNothing);
    });

    testWidgets('met pot: bedrag, betaald/open, eigen stand; tik opent pot', (
      tester,
    ) async {
      await _open(
        tester,
        detail: EventFixtures.eventDetail({
          'type': 'activity',
          'starts_at': _future,
          'savings_pot': pot(),
        }),
        setup: (http) => http.on(
          'GET /teams/3/savings/7',
          200,
          SavingsFixtures.oneOffDetail(),
        ),
      );
      final row = _inScreen(find.byKey(const ValueKey('event-savings-pot')));
      await _scrollTo(tester, row);
      expect(find.text('€ 12,50 p.p. · Bowlen'), findsOneWidget);
      expect(find.text('3 van 8 betaald · € 62,50 open'), findsOneWidget);
      expect(find.text('Jij hebt nog niet betaald.'), findsOneWidget);
      await tester.tap(row);
      await pumpUntilFound(
        tester,
        find.byKey(const ValueKey('savings-pot-screen')),
      );
    });

    testWidgets('maandelijks en afgelast: terugbetaal-teksten', (tester) async {
      await _open(
        tester,
        detail: EventFixtures.eventDetail({
          'type': 'activity',
          'starts_at': _future,
          'cancelled_at': '2099-10-01T10:00:00+02:00',
          'savings_pot': pot({
            'one_off': false,
            'amount_cents': 500,
            'i_refund': true,
          }),
        }),
      );
      final row = _inScreen(find.byKey(const ValueKey('event-savings-pot')));
      await _scrollTo(tester, row);
      expect(find.text('€ 5 p.p. per maand · Bowlen'), findsOneWidget);
      expect(
        find.text('Afgelast — wie betaalde krijgt de inleg terug.'),
        findsOneWidget,
      );
      expect(find.text('Je krijgt je inleg terug.'), findsOneWidget);
    });

    testWidgets('zonder bedrag: afvinklijst, geen geld', (tester) async {
      await _open(
        tester,
        detail: EventFixtures.eventDetail({
          'type': 'activity',
          'starts_at': _future,
          'savings_pot': pot({
            'name': 'Krat bier',
            'amount_cents': 0,
            'open_cents': 0,
            'without_amount': true,
            'i_paid': true,
          }),
        }),
      );
      final row = _inScreen(find.byKey(const ValueKey('event-savings-pot')));
      await _scrollTo(tester, row);
      expect(find.text('AFVINKLIJST'), findsOneWidget);
      expect(find.text('INLEG'), findsNothing);
      expect(find.text('Krat bier'), findsOneWidget);
      expect(find.text('3 van 8 afgevinkt'), findsOneWidget);
      expect(find.text('Jij bent afgevinkt.'), findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.textContaining('€')),
        findsNothing,
      );
    });

    testWidgets('toeschouwer: alleen bedrag en eigen stand, geen weg naar de '
        'pot', (tester) async {
      Map<String, dynamic> own(bool? paid) => {
        'name': 'Bowlen',
        'amount_cents': 1250,
        'without_amount': false,
        'one_off': true,
        'i_paid': paid,
        'i_refund': false,
        'i_refunded': false,
      };
      await _open(
        tester,
        detail: EventFixtures.eventDetail({
          'type': 'activity',
          'starts_at': _future,
          'savings_pot': null,
          'can_start_savings': false,
          'my_savings': own(false),
        }),
      );
      final row = _inScreen(find.byKey(const ValueKey('event-savings-pot')));
      await _scrollTo(tester, row);
      expect(find.text('€ 12,50 p.p. · Bowlen'), findsOneWidget);
      expect(find.text('Jij hebt nog niet betaald.'), findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.textContaining(' van ')),
        findsNothing,
      );
      expect(tester.widget<TapInk>(row).onTap, isNull);
    });

    testWidgets('toeschouwer die nog niet is aangemeld ziet wat het kost', (
      tester,
    ) async {
      await _open(
        tester,
        detail: EventFixtures.eventDetail({
          'type': 'activity',
          'starts_at': _future,
          'savings_pot': null,
          'my_savings': {
            'name': 'Bowlen',
            'amount_cents': 1250,
            'without_amount': false,
            'one_off': true,
            'i_paid': null,
            'i_refund': false,
            'i_refunded': false,
          },
        }),
      );
      await _scrollTo(
        tester,
        _inScreen(find.byKey(const ValueKey('event-savings-pot'))),
      );
      expect(find.text('Geldt als je je aanmeldt.'), findsOneWidget);
    });
  });

  testWidgets('trainer: de porknop telt alleen wie een account heeft', (
    tester,
  ) async {
    await _open(
      tester,
      membership: ApiFixtures.membership(role: 'trainer', features: _features),
      detail: EventFixtures.eventDetail({
        'starts_at': _future,
        'is_trainer': true,
        'nudge': {'reachable': 1, 'next_at': null},
      }),
    );
    await _scrollTo(tester, find.byKey(const ValueKey('event-nudge-invite')));
    expect(find.text('Daan port 1 speler'), findsOneWidget);
    expect(find.textContaining('2 spelers hebben nog geen'), findsOneWidget);
  });

  testWidgets('trainer: niemand te bereiken, dan alleen de weg naar Spelers', (
    tester,
  ) async {
    await _open(
      tester,
      membership: ApiFixtures.membership(role: 'trainer', features: _features),
      detail: EventFixtures.eventDetail({
        'starts_at': _future,
        'is_trainer': true,
        'nudge': {'reachable': 0, 'next_at': null},
      }),
    );
    await _scrollTo(tester, find.byKey(const ValueKey('event-nudge-invite')));
    expect(find.byKey(const ValueKey('event-nudge')), findsNothing);
  });

  testWidgets('trainer: net gepord blijft staan na opnieuw openen', (
    tester,
  ) async {
    await _open(
      tester,
      membership: ApiFixtures.membership(role: 'trainer', features: _features),
      detail: EventFixtures.eventDetail({
        'starts_at': _future,
        'is_trainer': true,
        'nudge': {'reachable': 3, 'next_at': '2099-01-01T08:00:00+01:00'},
      }),
    );
    await _scrollTo(tester, find.byKey(const ValueKey('event-nudge-done')));
    expect(find.byKey(const ValueKey('event-nudge')), findsNothing);
  });

  testWidgets('grote letters: Aanwezig, Afwezig en Kijken onder elkaar', (
    tester,
  ) async {
    Rect button(String name) =>
        tester.getRect(find.byKey(ValueKey('event-rsvp-$name')));
    await _open(tester, detail: EventFixtures.withMe({'starts_at': _future}));
    expect(button('present').top, button('absent').top);

    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    final names = ['present', 'absent', 'nonplay'];
    expect({for (final n in names) button(n).left}, hasLength(1));
    expect({for (final n in names) button(n).top}, hasLength(3));
  });
}
