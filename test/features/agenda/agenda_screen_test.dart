import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/agenda/data/models/agenda_models.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_b4.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/shell.dart';

const _agendaRoute = 'GET /teams/3/agenda';
const _rsvpRoute = 'PATCH /teams/3/events/412/attendance';

Finder _row(int id) => find.byKey(ValueKey('e-$id'));

Finder _in(int id, Finder finder) =>
    find.descendant(of: _row(id), matching: finder);

/// Het RSVP-rondje [status] in de rij van event [id].
Finder _dot(String status, {int id = 412}) =>
    _in(id, find.byKey(ValueKey('b4-rsvp-$status')));

/// Je eigen antwoord zoals de rondjes het tonen.
AttendanceStatus? _selected(WidgetTester tester, {int id = 412}) =>
    tester.widget<B4RsvpDots>(_in(id, find.byType(B4RsvpDots))).selected;

/// Is het rondje [status] aan te tikken?
bool _tappable(WidgetTester tester, String status, {int id = 412}) =>
    tester.widget<TapArea>(_dot(status, id: id)).onTap != null;

/// De stand in de opkomstbalk.
AttendanceCounts _counts(WidgetTester tester, {int id = 412}) =>
    tester.widget<B4TurnoutBar>(_in(id, find.byType(B4TurnoutBar))).counts;

Future<void> _tapRsvp(
  WidgetTester tester,
  String status, {
  int id = 412,
}) async {
  await tester.tap(_dot(status, id: id));
  await tester.pumpAndSettle();
}

void main() {
  final player = ApiFixtures.membership();

  testWidgets('toont aankomend: event, gevouwen dienst, jarige, tellers', (
    tester,
  ) async {
    await pumpSignedIn(
      tester,
      teams: [player],
      agenda: ApiFixtures.agendaResponse(),
    );
    await tester.pumpAndSettle();

    expect(_row(412), findsOneWidget);
    expect(_in(412, find.byType(B4MatchField)), findsOneWidget);
    expect(_in(412, find.text('ARNHEMIA 2')), findsOneWidget);
    // De wasdienst hangt onder de wedstrijd, met voornaam.
    expect(_in(412, find.byType(B4InfoItem)), findsWidgets);
    expect(find.textContaining('Sam'), findsOneWidget);
    expect(find.byType(B4BirthdayRow), findsOneWidget);
    // Players only, the same people as "8 ERBIJ"; the trainer is apart.
    final counts = _counts(tester);
    expect(
      (counts.present, counts.absent, counts.nonplay, counts.pending),
      (8, 2, 0, 5),
    );
    // "N ER": spelers plus gasten.
    expect(_in(412, find.text('8 ERBIJ')), findsOneWidget);
    expect(_selected(tester), AttendanceStatus.pending);
    expect(_tappable(tester, 'present'), isTrue);
  });

  testWidgets('Verleden en Mijn diensten', (tester) async {
    await pumpSignedIn(
      tester,
      teams: [player],
      agenda: ApiFixtures.agendaResponse(
        past: [
          ApiFixtures.agendaEvent(
            id: 300,
            type: 'training',
            title: 'Training',
            year: 2025,
            myStatus: 'present',
          ),
        ],
        myTasks: [
          ApiFixtures.agendaDuty(
            dutyId: 77,
            eventId: null,
            matchBound: false,
            title: 'Kantinedienst',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('VERLEDEN'));
    await tester.pumpAndSettle();
    expect(_row(300), findsOneWidget);
    expect(_row(412), findsNothing);
    // In Verleden valt er niets meer te kiezen: geen rondjes.
    expect(_in(300, find.byType(B4RsvpDots)), findsNothing);

    await tester.tap(find.text('MIJN DIENSTEN'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('task-duty-77')), findsOneWidget);
    // Licht: de perzik sticker, de datum in een dagkop erboven.
    expect(find.text('Kantinedienst'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('task-day-2099-10-11T00:00:00.000')),
      findsOneWidget,
    );
  });

  testWidgets('afgelast en live krijgen hun badge; geen RSVP-knoppen', (
    tester,
  ) async {
    await pumpSignedIn(
      tester,
      teams: [player],
      agenda: ApiFixtures.agendaResponse(
        upcoming: [
          ApiFixtures.agendaEvent(isLive: true),
          ApiFixtures.agendaEvent(
            id: 413,
            type: 'training',
            title: 'Training',
            cancelledAt: '2099-10-01T10:00:00+02:00',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    // Live: de stand op het veld en "Volg live" in plaats van de rondjes.
    final field = tester.widget<B4MatchField>(
      _in(412, find.byType(B4MatchField)),
    );
    expect(field.score, (1, 0));
    expect(field.above, isNotNull);
    expect(_in(412, find.text('Volg live')), findsOneWidget);
    // Live = aanwezigheid staat vast.
    expect(_dot('present'), findsNothing);
    // Afgelast: de regel, en geen rondjes.
    expect(_in(413, find.text('Afgelast')), findsOneWidget);
    expect(_dot('present', id: 413), findsNothing);

    await tester.tap(find.text('Volg live'));
    await tester.pumpAndSettle();
    expect(
      ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      ).read(routerProvider).state.uri.path,
      '/events/412/live',
    );
  });

  testWidgets('RSVP: tik stuurt PATCH en zet de stand meteen', (tester) async {
    final (_, backend) = await pumpSignedIn(
      tester,
      teams: [player],
      agenda: ApiFixtures.agendaResponse(),
      setup: (http) => http.on(
        _rsvpRoute,
        200,
        ApiFixtures.attendanceResponse(status: 'present', reason: null),
      ),
    );
    await tester.pumpAndSettle();
    // Only the tap counts here: the quiet refresh after it gets nothing.
    backend.http.on('GET /teams/3/agenda', 500);

    await _tapRsvp(tester, 'present');

    expect(_selected(tester), AttendanceStatus.present);
    expect(_in(412, find.text('9 ERBIJ')), findsOneWidget);
    expect(_counts(tester).pending, 4);
  });

  testWidgets('RSVP: nog een keer op je eigen antwoord doet niets, ook niet '
      'tijdens het opslaan; wisselen werkt', (tester) async {
    late FakeHttpAdapter api;
    final (_, backend) = await pumpSignedIn(
      tester,
      teams: [player],
      agenda: ApiFixtures.agendaResponse(),
      setup: (http) {
        api = http;
        http.on(
          _rsvpRoute,
          200,
          ApiFixtures.attendanceResponse(status: 'present', reason: null),
        );
      },
    );
    await tester.pumpAndSettle();
    // Only the tap counts here: the quiet refresh after it gets nothing.
    backend.http.on('GET /teams/3/agenda', 500);
    List<Object?> bodies() => [
      for (final r in api.requestsTo(_rsvpRoute)) r.body,
    ];

    // Two quick taps: the second lands while the first is still saving.
    final present = _in(412, find.byKey(const ValueKey('b4-rsvp-present')));
    await tester.tap(present);
    await tester.tap(present);
    await tester.pumpAndSettle();
    expect(bodies(), [
      {'status': 'present'},
    ]);
    expect(_selected(tester), AttendanceStatus.present);
    expect(_in(412, find.text('9 ERBIJ')), findsOneWidget);

    await _tapRsvp(tester, 'present');
    expect(bodies(), hasLength(1));
    expect(_selected(tester), AttendanceStatus.present);

    await _tapRsvp(tester, 'absent');
    expect(bodies(), [
      {'status': 'present'},
      {'status': 'absent'},
    ]);
    expect(_selected(tester), AttendanceStatus.absent);
  });

  testWidgets('RSVP mislukt: terugdraaien en een toast', (tester) async {
    await pumpSignedIn(
      tester,
      teams: [player],
      agenda: ApiFixtures.agendaResponse(),
      setup: (http) => http.on(_rsvpRoute, 500, {'message': 'Server Error'}),
    );
    await tester.pumpAndSettle();

    await _tapRsvp(tester, 'present');

    expect(_selected(tester), AttendanceStatus.pending);
    expect(_in(412, find.text('8 ERBIJ')), findsOneWidget);
    expect(find.text('Opslaan mislukt'), findsOneWidget);
    // Toast laten verlopen.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('sign-off fails: the reason is still there the next time', (
    tester,
  ) async {
    late FakeHttpAdapter api;
    await pumpSignedIn(
      tester,
      teams: [player],
      agenda: ApiFixtures.agendaResponse(),
      setup: (http) {
        api = http;
        http.routes[_rsvpRoute] = (request) =>
            (request.body! as Map)['reason'] == null
            ? const FakeResponse(422, {
                'message': 'Geef een reden op.',
                'errors': {
                  'reason': ['Geef een reden op.'],
                },
              })
            : const FakeResponse(500, {'message': 'x'});
      },
    );
    await tester.pumpAndSettle();

    await _tapRsvp(tester, 'absent');
    await tester.tap(find.byKey(const ValueKey('reason-quick-Ziek')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reason-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Opslaan mislukt'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await _tapRsvp(tester, 'absent');
    await tester.tap(find.byKey(const ValueKey('reason-submit')));
    await tester.pumpAndSettle();
    final sent = api
        .requestsTo(_rsvpRoute)
        .map((r) => (r.body! as Map)['reason']);
    expect(sent, [null, 'Ziek', null, 'Ziek']);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('422 met errors.reason: reden vragen en opnieuw versturen', (
    tester,
  ) async {
    late FakeHttpAdapter api;
    final (_, backend) = await pumpSignedIn(
      tester,
      teams: [player],
      agenda: ApiFixtures.agendaResponse(),
      setup: (http) {
        api = http;
        http.routes[_rsvpRoute] = (request) {
          final body = request.body! as Map<String, dynamic>;
          if (body['reason'] == null) {
            return const FakeResponse(422, {
              'message': 'Geef een reden op.',
              'errors': {
                'reason': ['Geef een reden op.'],
              },
            });
          }
          return FakeResponse(200, ApiFixtures.attendanceResponse());
        };
      },
    );
    await tester.pumpAndSettle();
    // Only the tap counts here: the quiet refresh after it gets nothing.
    backend.http.on('GET /teams/3/agenda', 500);

    await _tapRsvp(tester, 'absent');

    // Teruggedraaid, en de sheet vraagt waarom.
    expect(find.text('Waarom ben je er niet?'), findsOneWidget);
    expect(find.byKey(const ValueKey('reason-error')), findsOneWidget);
    expect(_selected(tester), AttendanceStatus.pending);

    // Kiezen, dan Afmelden.
    await tester.tap(find.byKey(const ValueKey('reason-quick-Ziek')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('reason-submit')));
    await tester.pumpAndSettle();

    final bodies = [for (final r in api.requestsTo(_rsvpRoute)) r.body];
    expect(bodies, [
      {'status': 'absent'},
      {'status': 'absent', 'reason': 'Ziek'},
    ]);
    expect(find.text('Waarom ben je er niet?'), findsNothing);
    expect(_selected(tester), AttendanceStatus.absent);
    expect(_counts(tester).absent, 3);
  });

  testWidgets('feature absence_reason: eerst de sheet, eigen reden typen', (
    tester,
  ) async {
    late FakeHttpAdapter api;
    final (_, backend) = await pumpSignedIn(
      tester,
      teams: [
        ApiFixtures.membership(features: {'absence_reason': true}),
      ],
      agenda: ApiFixtures.agendaResponse(),
      setup: (http) {
        api = http;
        http.on(
          _rsvpRoute,
          200,
          ApiFixtures.attendanceResponse(status: 'nonplay', reason: 'Knie'),
        );
      },
    );
    await tester.pumpAndSettle();
    // Only the tap counts here: the quiet refresh after it gets nothing.
    backend.http.on('GET /teams/3/agenda', 500);

    await _tapRsvp(tester, 'nonplay');
    expect(find.text('Waarom speel je niet mee?'), findsOneWidget);
    expect(api.requestsTo(_rsvpRoute), isEmpty);

    // Wegvegen = niets versturen.
    await tester.tapAt(const Offset(0, 20));
    await tester.pumpAndSettle();
    expect(api.requestsTo(_rsvpRoute), isEmpty);
    expect(_selected(tester), AttendanceStatus.pending);

    await _tapRsvp(tester, 'nonplay');
    await tester.enterText(find.byKey(const ValueKey('reason-input')), 'Knie');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('reason-submit')));
    await tester.pumpAndSettle();

    expect(api.requestsTo(_rsvpRoute).single.body, {
      'status': 'nonplay',
      'reason': 'Knie',
    });
    expect(_selected(tester), AttendanceStatus.nonplay);
  });

  testWidgets('lege agenda toont de lege staat', (tester) async {
    await pumpSignedIn(tester, teams: [player]);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('agenda-empty')), findsOneWidget);
    expect(find.text('Nog niets gepland'), findsOneWidget);
    expect(
      find.text(
        'Zodra je trainer wedstrijden of trainingen inplant, staan ze hier.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('fout bij laden: foutstaat met opnieuw proberen', (tester) async {
    late FakeHttpAdapter api;
    await pumpSignedIn(
      tester,
      teams: [player],
      setup: (http) {
        api = http;
        http.on(_agendaRoute, 500, {'message': 'Server Error'});
      },
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('agenda-error')), findsOneWidget);
    expect(find.text('Agenda laden mislukt'), findsOneWidget);

    api.on(_agendaRoute, 200, ApiFixtures.agendaResponse());
    await tester.tap(find.byKey(const ValueKey('agenda-retry')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('agenda-error')), findsNothing);
    expect(_row(412), findsOneWidget);
  });

  testWidgets('Nog 30 tonen haalt een groter venster op', (tester) async {
    late FakeHttpAdapter api;
    List<Map<String, dynamic>> events(int count) => [
      for (var i = 0; i < count; i++)
        ApiFixtures.agendaEvent(
          id: 1000 + i,
          startsAt:
              '2099-${(1 + i ~/ 28).toString().padLeft(2, '0')}-'
              '${(1 + i % 28).toString().padLeft(2, '0')}T19:00:00+02:00',
        ),
    ];
    await pumpSignedIn(
      tester,
      teams: [player],
      setup: (http) {
        api = http;
        http.routes[_agendaRoute] = (request) {
          final limit =
              int.tryParse(
                request.options.uri.queryParameters['limit'] ?? '',
              ) ??
              30;
          return FakeResponse(
            200,
            ApiFixtures.agendaResponse(
              upcoming: events(limit >= 60 ? 35 : 30),
              upcomingDuties: const [],
              birthdays: const [],
              upcomingTotal: 35,
              limit: limit,
            ),
          );
        };
      },
    );
    await tester.pumpAndSettle();

    final list = find.descendant(
      of: find.byKey(const ValueKey('agenda-screen')),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('e-1029')),
      600,
      scrollable: list.first,
    );
    await tester.pumpAndSettle();
    final more = find.byKey(const ValueKey('agenda-more'));
    if (more.evaluate().isNotEmpty) {
      expect(find.text('Nog 5 tonen'), findsOneWidget);
      await tester.ensureVisible(more);
      await tester.tap(more);
      await tester.pumpAndSettle();
    }

    final windows = [
      for (final r in api.requestsTo(_agendaRoute))
        r.options.uri.queryParameters['limit'],
    ];
    expect(windows, [null, '60']);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('e-1034')),
      600,
      scrollable: list.first,
    );
    expect(find.byKey(const ValueKey('agenda-more')), findsNothing);
  });

  testWidgets('trekken om te verversen laadt opnieuw', (tester) async {
    late FakeHttpAdapter api;
    await pumpSignedIn(
      tester,
      teams: [player],
      agenda: ApiFixtures.agendaResponse(),
      setup: (http) => api = http,
    );
    await tester.pumpAndSettle();
    expect(api.requestsTo(_agendaRoute), hasLength(1));

    await tester.fling(
      find.byKey(const ValueKey('agenda-title')),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();

    expect(api.requestsTo(_agendaRoute), hasLength(2));
  });

  testWidgets('tik op een event opent het event', (tester) async {
    final (container, _) = await pumpSignedIn(
      tester,
      teams: [player],
      agenda: ApiFixtures.agendaResponse(),
    );
    await tester.pumpAndSettle();

    await tester.tap(_in(412, find.byType(B4MatchField)));
    await tester.pumpAndSettle();

    expect(container.read(routerProvider).state.uri.path, '/events/412');
  });

  testWidgets('donker thema rendert zonder fouten', (tester) async {
    await pumpSignedIn(
      tester,
      teams: [player],
      prefs: {ThemeModeNotifier.storageKey: 'dark'},
      agenda: ApiFixtures.agendaResponse(
        upcoming: [
          ApiFixtures.agendaEvent(myStatus: 'absent'),
          ApiFixtures.agendaEvent(id: 500, isLive: true),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(_selected(tester), AttendanceStatus.absent);
  });

  testWidgets('trainer: plus → Zelf inplannen opent het event-formulier', (
    tester,
  ) async {
    final (container, _) = await pumpSignedIn(
      tester,
      teams: [ApiFixtures.membership(role: 'trainer')],
      setup: (http) => http.on('GET /teams/3/schedule/options', 200, {
        'data': {'team_name': 'Vogels 3'},
      }),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('agenda-new-event')));
    await tester.pumpAndSettle();
    // Eerst de keuze: zelf inplannen of het programma ophalen.
    expect(find.byKey(const ValueKey('agenda-add-sheet')), findsOneWidget);
    expect(find.text('Zelf inplannen'), findsOneWidget);
    expect(find.text('Wedstrijdprogramma ophalen'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('agenda-add-plan')));
    await tester.pumpAndSettle();

    final uri = container.read(routerProvider).state.uri;
    expect(uri.path, AppRoutes.schedule);
    expect(uri.queryParameters, isEmpty);
    expect(find.byKey(const ValueKey('schedule-form')), findsOneWidget);
  });

  testWidgets('speler ziet geen + Nieuw', (tester) async {
    await pumpSignedIn(tester, teams: [player]);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('agenda-new-event')), findsNothing);
  });

  testWidgets('demo-trainer ziet geen + Nieuw', (tester) async {
    final trainer = ApiFixtures.membership(role: 'trainer');
    await pumpSignedIn(
      tester,
      teams: [
        {
          ...trainer,
          'team': {...trainer['team'] as Map<String, dynamic>, 'is_demo': true},
        },
      ],
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('agenda-new-event')), findsNothing);
  });
}
