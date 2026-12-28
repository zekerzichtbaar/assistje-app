// Demoteam voor de storebeelden: de openbare demo (demo-voetbal.assistje.nl,
// vogels3 `DemoTeamSeeder`) zoals die er echt uitziet. Selectie, rugnummers,
// posities, tellers, boetes, statistieken, Hall of Fame, opstelling en de
// livewedstrijd komen uit een momentopname van die demo; alleen de datums
// schuiven mee met vandaag (de app vergelijkt met DateTime.now()).
//
// Ingelogd ben je Joep Nagelhout (#8, in de demo met opstel- en
// trainingspuntenrechten). De demo zelf logt in als het reviewaccount; dat
// stafaccount laten we weg, dus de tellers hebben er één "open" minder.
//
// Het ritme van de demo: dinsdag en donderdag om 20:00 training, zondag om
// 14:00 de wedstrijd (verzamelen 13:15), zaterdag Kantine en Terrein per
// groep (12:00 – 17:00), en vandaag een wedstrijd die live loopt.
import 'dart:convert';
import 'dart:io';

import '../features/attendance/attendance_fixtures.dart';
import '../features/event/event_fixtures.dart';
import '../features/fines/fines_fixtures.dart';
import '../features/live/live_fixtures.dart';
import '../features/poule/poule_fixtures.dart';
import '../features/stats/stats_fixtures.dart';
import '../helpers/api_fixtures.dart';
import '../helpers/fake_http_adapter.dart';

/// De momentopname van de demo (`demo_snapshot.json`, gemaakt uit de
/// Inertia-props van demo-voetbal.assistje.nl; speler-id = 100 + rugnummer,
/// staf 201/202). `flutter test` draait vanuit de pakketmap.
final Map<String, dynamic> _snap =
    jsonDecode(File('test/store/demo_snapshot.json').readAsStringSync())
        as Map<String, dynamic>;

List<Map<String, dynamic>> _rows(String key) =>
    (_snap[key] as List).cast<Map<String, dynamic>>();

/// Tellers, titel of locatie van een agenda-item uit de demo.
dynamic _agenda(String event, String key) =>
    ((_snap['agenda'] as Map<String, dynamic>)[event]
        as Map<String, dynamic>)[key];

const demoTeam = 'Assistje';

/// De tegenstander van de wedstrijd die nu live loopt (thuis).
const demoOpponent = 'De Kwikstaarten 2';

/// Zondag thuis tegen VV Beukendal 2.
const demoNextOpponent = 'VV Beukendal 2';
const demoColor = '#0F9D58';
const demoVenue = 'Sportpark De Vogelweide';

String _matchTitle(String home, String away) => 'Wedstrijd — $home vs $away';

/// (id, naam, rugnummer, positie) zoals `ROSTER` in de seeder; id = 100 +
/// rugnummer. #16 en #21 zijn geblesseerd.
const demoSquad = [
  (101, 'Sem Verlaan', 1, 'K'),
  (102, 'Jesse Hoogendam', 2, 'RB'),
  (103, 'Teun Aalbers', 3, 'CB'),
  (104, 'Lars Doornbos', 4, 'CB'),
  (105, 'Guus Ravensberg', 5, 'LB'),
  (106, 'Stijn Verkerk', 6, 'CM'),
  (107, 'Mees Kolthoff', 7, 'RW'),
  (108, 'Joep Nagelhout', 8, 'CM'),
  (109, 'Bram Steenbergen', 9, 'ST'),
  (110, 'Daan Wielinga', 10, 'AM'),
  (111, 'Ruben Oosterveld', 11, 'LW'),
  (112, 'Thijs Kruithof', 12, 'GK'),
  (114, 'Niels Vogelaar', 14, 'DM'),
  (115, 'Koen Bloemendaal', 15, 'CB'),
  (116, 'Sven Rademaker', 16, 'CB'),
  (117, 'Tim Broekhuizen', 17, 'ST'),
  (118, 'Jelle Poortvliet', 18, 'LB'),
  (119, 'Rick van Zutphen', 19, 'RW'),
  (120, 'Wouter Meeuwsen', 20, 'CM'),
  (121, 'Bas Terlouw', 21, 'RB'),
];

/// De ingelogde speler (Joep Nagelhout); `GET /me` draagt zijn naam.
const _me = 108;
const _meUserId = 7;

/// Staf (user-id's): trainer Ronald Kastelein en Ed Wiersma.
const _staff = {201: 'Ronald Kastelein', 202: 'Ed Wiersma'};

String _name(int id) => demoSquad.firstWhere((p) => p.$1 == id).$2;

/// Alle demo-routes op [http] zetten; [trainer] bepaalt de rol.
void demoRoutes(
  FakeHttpAdapter http, {
  bool trainer = false,
  bool onboarding = false,
}) {
  http
    ..on('GET /me', 200, _meResponse(trainer: trainer, onboarding: onboarding))
    ..on('GET /teams/3/agenda', 200, agenda())
    ..on('GET /teams/3/events/412', 200, eventDetail(trainer: trainer))
    ..on('GET /teams/3/events/412/lineup', 200, lineup())
    ..on('GET /teams/3/events/412/live', 200, live())
    // De training van donderdag over anderhalve week: het detail ligt onder
    // de aanwezigheid.
    ..on('GET /teams/3/events/402', 200, eventDetail(trainer: trainer))
    ..on('GET /teams/3/events/402/attendance', 200, trainingAttendance())
    ..on('GET /teams/3/stats', 200, stats())
    ..on('GET /teams/3/poule', 200, poule())
    ..on('GET /teams/3/fines', 200, fines())
    ..on('GET /teams/3/duty-overview', 200, dutyOverview())
    ..on('GET /teams/3/wheel', 200, wheel())
    ..on('GET /teams/3/hall-of-fame', 200, hallOfFame())
    ..on('GET /teams/3/savings', 200, savings(canManage: trainer))
    ..on('GET /teams/3/onboarding', 200, onboardingChecklist())
    ..on('GET /teams/3/teamlink', 200, teamLink())
    ..on('GET /signup', 200, signupOptions())
    ..on('GET /signup/clubs', 200, signupClubs())
    ..on('GET /signup/existing', 200, {
      'data': {'team': null},
    })
    ..on('GET /notifications/unread-count', 200, {
      'data': {'count': 0},
    });
}

Map<String, dynamic> _meResponse({
  required bool trainer,
  required bool onboarding,
}) {
  final body = ApiFixtures.meResponse(
    teams: [membership(trainer, onboarding: onboarding)],
  );
  final data = body['data'] as Map<String, dynamic>;
  data['user'] = {
    ...(data['user'] as Map<String, dynamic>),
    'id': _meUserId,
    'name': _name(_me),
    'email': 'joep.nagelhout@demo.assistje.nl',
  };
  return body;
}

Map<String, dynamic> membership(bool trainer, {bool onboarding = false}) {
  final m = ApiFixtures.membership(
    name: demoTeam,
    role: trainer ? 'trainer' : 'player',
    // Joep heeft in de demo de rechten 'lineup' en 'training_points'.
    abilities: trainer
        ? const ['lineup', 'training_points', 'fines']
        : const ['lineup', 'training_points'],
    features: const {
      'stats': true,
      'fines': true,
      'savings': true,
      'wheel': true,
      'messages': true,
      'agreements': true,
      'vacations': true,
      'live': true,
      'motm': true,
      'carpool': true,
      'training_points': true,
    },
    // De demo heeft geen poule (geen bondskoppeling); het poulescherm komt
    // er alleen bij voor de site.
    hasPoule: true,
    hasDuties: true,
    onboardingOpen: onboarding,
  );
  return {
    ...m,
    'sport': {
      'key': 'football',
      'label': 'Voetbal',
      'field_variant': 'football',
      'tracks_penalties': true,
      'positions': const {
        'K': 'Keeper',
        'RB': 'Rechtsback',
        'CB': 'Centrale verdediger',
        'LB': 'Linksback',
        'DM': 'Verdedigende middenvelder',
        'CM': 'Centrale middenvelder',
        'AM': 'Aanvallende middenvelder',
        'RW': 'Rechtsbuiten',
        'ST': 'Spits',
        'LW': 'Linksbuiten',
        'GK': 'Keeper',
      },
      'terms': const {'goal': 'Goal'},
    },
  };
}

// ── Datums ─────────────────────────────────────────────────────────────────

DateTime _day(int offset) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + offset);
}

DateTime _next(int weekday) {
  var d = _day(1);
  while (d.weekday != weekday) {
    d = d.add(const Duration(days: 1));
  }
  return d;
}

/// De eerstvolgende zondag: thuis tegen VV Beukendal 2.
DateTime get matchDay => _next(DateTime.sunday);

/// De eerstvolgende zaterdag: Kantine en Terrein (groep 4, dan 1, dan 2).
DateTime get dutyDay => _next(DateTime.saturday);

/// De aftrap van de livewedstrijd: 25 minuten geleden, op vijf minuten
/// afgerond (zoals `seedLiveMatch`).
DateTime get _kickoff {
  final t = DateTime.now().subtract(const Duration(minutes: 25));
  return DateTime(t.year, t.month, t.day, t.hour, t.minute ~/ 5 * 5);
}

String _iso(DateTime day, int hour, [int minute = 0]) {
  final t = DateTime(day.year, day.month, day.day, hour, minute);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)}T${two(t.hour)}:'
      '${two(t.minute)}:00+01:00';
}

String _at(DateTime t) => _iso(t, t.hour, t.minute);

String _date(DateTime d) => _iso(d, 0).substring(0, 10);

const _months = [
  'jan.',
  'feb.',
  'mrt.',
  'apr.',
  'mei',
  'jun.',
  'jul.',
  'aug.',
  'sep.',
  'okt.',
  'nov.',
  'dec.',
];
const _dayNames = ['ma', 'di', 'wo', 'do', 'vr', 'za', 'zo'];

// ── Agenda ─────────────────────────────────────────────────────────────────

Map<String, dynamic> _event({
  required int id,
  required String type,
  required String title,
  required DateTime start,
  required Object? counts,
  required Object? playerCounts,
  int durationMin = 105,
  String? home,
  String? away,
  String? venue,
  String status = 'present',
}) => {
  ...ApiFixtures.agendaEvent(id: id, type: type, title: title),
  'starts_at': _at(start),
  'ends_at': _at(start.add(Duration(minutes: durationMin))),
  'meet_at': type == 'match'
      ? _at(start.subtract(const Duration(minutes: 45)))
      : null,
  'home_team': home,
  'away_team': away,
  'is_home': type == 'match' ? home == demoTeam : null,
  'venue': venue,
  'my_status': status,
  'counts': counts,
  'player_counts': playerCounts,
};

Map<String, dynamic> agenda() {
  final sun = matchDay;
  final kickoff = _kickoff;
  final upcoming = [
    {
      ..._event(
        id: 412,
        type: 'match',
        title: _matchTitle(demoTeam, demoOpponent),
        start: kickoff,
        home: demoTeam,
        away: demoOpponent,
        venue: demoVenue,
        counts: _agenda('live', 'counts'),
        playerCounts: _agenda('live', 'player_counts'),
      ),
      'home_score': 2,
      'away_score': 1,
      'live': _liveClock(kickoff),
    },
    _event(
      id: 413,
      type: 'match',
      title: _matchTitle(demoTeam, demoNextOpponent),
      start: DateTime(sun.year, sun.month, sun.day, 14),
      home: demoTeam,
      away: demoNextOpponent,
      venue: demoVenue,
      counts: _agenda('sun', 'counts'),
      playerCounts: _agenda('sun', 'player_counts'),
    ),
    _event(
      id: 401,
      type: 'training',
      title: _agenda('tue', 'title') as String,
      start: DateTime(sun.year, sun.month, sun.day + 2, 20),
      durationMin: 90,
      venue: _agenda('tue', 'venue') as String,
      counts: _agenda('tue', 'counts'),
      playerCounts: _agenda('tue', 'player_counts'),
    ),
    _event(
      id: 403,
      type: 'training',
      title: _agenda('thu', 'title') as String,
      start: DateTime(sun.year, sun.month, sun.day + 4, 20),
      durationMin: 90,
      venue: _agenda('thu', 'venue') as String,
      status: 'pending',
      counts: _agenda('thu', 'counts'),
      playerCounts: _agenda('thu', 'player_counts'),
    ),
    _event(
      id: 404,
      type: 'activity',
      title: 'Teamavond — bowlen',
      start: DateTime(sun.year, sun.month, sun.day + 5, 20, 30),
      durationMin: 180,
      venue: 'Bowlingcentrum De Kegelhof',
      status: 'pending',
      counts: _agenda('fri', 'counts'),
      playerCounts: _agenda('fri', 'player_counts'),
    ),
    _event(
      id: 414,
      type: 'match',
      title: _matchTitle(demoOpponent, demoTeam),
      start: DateTime(sun.year, sun.month, sun.day + 7, 14),
      home: demoOpponent,
      away: demoTeam,
      venue: 'Sportpark De Kleiberg',
      status: 'pending',
      counts: _agenda('sun2', 'counts'),
      playerCounts: _agenda('sun2', 'player_counts'),
    ),
  ];
  // Op datum, dan op diensttype (zoals `AgendaQuery`).
  final duties = [
    for (var week = 0; week < 3; week++)
      for (final type in _dutyTypes) _dutyRow(type, week),
  ];
  final body = ApiFixtures.agendaResponse(
    upcoming: upcoming,
    upcomingDuties: duties,
    // "Mijn diensten": jouw komende, nog niet afgevinkte beurten. De demo
    // plant zes weken rond vandaag, dus voor Joep alleen Kantine en Terrein
    // met groep 2 over twee weken.
    myTasks: [
      for (final d in duties)
        if (d['mine'] == true && d['done'] == false) d,
    ],
    birthdays: [
      {
        'avatar_url': null,
        'key': 'p101',
        'player_id': 101,
        'name': _name(101),
        'date': _date(sun.add(const Duration(days: 1))),
        'turning': 34,
        'is_today': false,
      },
    ],
  );
  // De diensttypes waar Joep beurten in heeft (de knop "Zet in agenda").
  (body['data'] as Map<String, dynamic>)['duty_types'] = [
    for (final t in _dutyTypes)
      {'id': t.id, 'name': t.name, 'slug': t.slug, 'icon': t.icon},
  ];
  return body;
}

// ── Wedstrijd van vandaag (412) ────────────────────────────────────────────

Map<String, dynamic> _liveClock(DateTime kickoff) => LiveFixtures.clock(
  running: true,
  startedAt: DateTime.now().toUtc().toIso8601String(),
  seconds: DateTime.now().difference(kickoff).inMinutes * 60,
);

Map<String, dynamic> eventDetail({bool trainer = false}) {
  final kickoff = _kickoff;
  return EventFixtures.eventDetail({
    'title': _matchTitle(demoTeam, demoOpponent),
    'starts_at': _at(kickoff),
    'ends_at': _at(kickoff.add(const Duration(minutes: 105))),
    'meet_at': _at(kickoff.subtract(const Duration(minutes: 45))),
    'venue': demoVenue,
    'notes': null,
    'is_home': true,
    'we_are_home': true,
    'home_team': demoTeam,
    'away_team': demoOpponent,
    'home_score': 2,
    'away_score': 1,
    'sportlink': null,
    'my_status': 'present',
    'my_reason': null,
    'counts': _snap['event_counts'],
    'player_counts': _snap['event_player_counts'],
    'players': _snap['event_players'],
    'has_lineup': true,
    'lineup_shared': false,
    'carpool_offers': null,
    'is_trainer': trainer,
    'all_players': [
      for (final p in demoSquad)
        {'id': p.$1, 'name': p.$2, 'shirt_number': p.$3},
    ],
    'motm': {
      'is_open': false,
      'opens_after': true,
      'closes_at': null,
      'eligible': _snap['motm_eligible'],
      'tally': <Object>[],
      'my_vote': null,
      'can_vote': true,
      'self_id': _me,
    },
    // De was hangt in de demo aan zaterdagwedstrijden; vandaag staat er
    // niemand op.
    'duties': [_snap['was']],
    'flag': {
      'shifts': _snap['flag_shifts'],
      'names': _snap['flag_names'],
      'mine': false,
      'match_minutes': 90,
      'pool': <Object>[],
    },
  });
}

// ── Aanwezigheid (training, trainer) ───────────────────────────────────────

/// "Training — positiespel" op de donderdag over anderhalve week: 14
/// spelers erbij, 4 afgemeld (twee geblesseerd), 2 nog niets gezegd.
Map<String, dynamic> trainingAttendance() {
  final thu = matchDay.add(const Duration(days: 11));
  return AttendanceFixtures.attendance(
    title: 'Training — positiespel',
    rows: [..._rows('attendance_rows')],
  )..update(
    'data',
    (data) => {
      ...(data as Map<String, dynamic>),
      'event': {
        ...(data['event'] as Map<String, dynamic>),
        'id': 402,
        'starts_at': _iso(thu, 20),
      },
    },
  );
}

// ── Opstelling ─────────────────────────────────────────────────────────────

Map<String, dynamic> lineup() => {
  'data': {
    'sport': 'football',
    'field_variant': 'football',
    'event': {
      'id': 412,
      'title': _matchTitle(demoTeam, demoOpponent),
      'starts_at': _at(_kickoff),
      'home_team': demoTeam,
      'away_team': demoOpponent,
    },
    'pool': _snap['lineup_pool'],
    'slots': _snap['lineup_slots'],
    'formation': '4-3-3',
    'formation_slots': _snap['formation_slots'],
    'formations': _snap['formations'],
    'formation_label': '1-4-3-3',
    'can_edit': true,
    'captain_player_id': null,
    'published_at': null,
    'changed_since_publish': false,
  },
};

// ── Live ───────────────────────────────────────────────────────────────────

Map<String, dynamic> live() {
  final body = LiveFixtures.response(
    homeScore: 2,
    awayScore: 1,
    startsAt: _at(_kickoff),
    live: _liveClock(_kickoff),
    goals: [
      {
        ...LiveFixtures.goal(
          id: 1803,
          minute: 22,
          scorer: _name(109),
          assist: null,
        ),
        'opponent_own_goal': false,
      },
      {
        ...LiveFixtures.goal(
          id: 1802,
          minute: 16,
          type: 'opponent_goal',
          scorer: demoOpponent,
          assist: null,
        ),
        'opponent_own_goal': false,
      },
      {
        ...LiveFixtures.goal(
          id: 1801,
          minute: 8,
          scorer: _name(_me),
          assist: _name(109),
        ),
        'opponent_own_goal': false,
      },
    ],
    subs: <Map<String, dynamic>>[],
    cards: [
      {
        'id': 1840,
        'item_key': 'c1840',
        'minute': 19,
        'type': 'yellow',
        'player': _name(106),
        'created_at': 1760187252000,
      },
    ],
    moments: <Map<String, dynamic>>[],
    reactions: const <String, Object>{},
    viewers: 23,
    following: true,
  );
  final data = body['data'] as Map<String, dynamic>;
  data['event'] = {
    ...(data['event'] as Map<String, dynamic>),
    'title': _matchTitle(demoTeam, demoOpponent),
    'home_team': demoTeam,
    'away_team': demoOpponent,
  };
  data['reaction_emoji'] = const ['🔥', '👏', '😱', '😡', '😂', '🎉', '💰'];
  return body;
}

// ── Statistieken ───────────────────────────────────────────────────────────

Map<String, dynamic> stats() => StatsFixtures.response({
  'season_id': 4,
  'seasons': const [
    {'id': 4, 'label': '26/27', 'is_active': true},
    {'id': 3, 'label': '25/26', 'is_active': false},
  ],
  'my_player_id': _me,
  'rows': [for (final row in _rows('stats_rows')) StatsFixtures.samRow(row)],
});

// ── Poule ──────────────────────────────────────────────────────────────────

/// De demo heeft geen poule; deze stand is verzonnen, met tegenstanders en
/// uitslagen uit de demo.
Map<String, dynamic> poule() {
  // (team, gespeeld, w, g, v, voor, tegen)
  const table = [
    (demoNextOpponent, 10, 8, 1, 1, 27, 9),
    (demoTeam, 10, 7, 2, 1, 29, 12),
    ('De Kievitten 3', 10, 6, 2, 2, 21, 13),
    (demoOpponent, 10, 5, 2, 3, 18, 15),
    ('VV Sterrenbos 2', 10, 4, 2, 4, 16, 17),
    ('SC Marenveld 3', 10, 3, 3, 4, 14, 18),
    ('FC Hooiberg 4', 10, 2, 2, 6, 11, 22),
    ('De Torenvalken 2', 10, 0, 2, 8, 7, 37),
  ];
  final lastSun = matchDay.subtract(const Duration(days: 7));
  final body = PouleFixtures.poule(
    fetchedAt: _iso(_day(0), 8, 5),
    standing: [
      for (var i = 0; i < table.length; i++)
        {
          ...PouleFixtures.standing(
            position: i + 1,
            team: table[i].$1,
            own: table[i].$1 == demoTeam,
            logo: null,
            points: table[i].$3 * 3 + table[i].$4,
            played: table[i].$2,
            goalDiff: table[i].$6 - table[i].$7,
          ),
          'won': table[i].$3,
          'drawn': table[i].$4,
          'lost': table[i].$5,
          'goals_for': table[i].$6,
          'goals_against': table[i].$7,
        },
    ],
    results: [
      {
        'date': _date(lastSun),
        'matches': [
          {
            ...PouleFixtures.result(),
            'date': _date(lastSun),
            'home': demoTeam,
            'away': 'De Kievitten 3',
            'score': '3-1',
            'home_logo': null,
            'away_logo': null,
          },
        ],
      },
    ],
    fixtures: [
      {
        'date': _date(matchDay),
        'matches': [
          {
            ...PouleFixtures.fixture(),
            'date': _date(matchDay),
            'time': '14:00',
            'home': demoTeam,
            'away': demoNextOpponent,
            'is_own': true,
            'home_is_own': true,
          },
        ],
      },
    ],
  );
  // De demo speelt op zondag.
  (body['data'] as Map<String, dynamic>)['competition'] =
      'Mannen zondag reserve';
  return body;
}

// ── Boetepot ───────────────────────────────────────────────────────────────

Map<String, dynamic> fines() => FinesFixtures.overview({
  'period': const {
    'id': 8,
    'name': 'Periode 1',
    'starts_on': '2026-08-01',
    'ends_on': '2026-12-31',
    'closed_at': null,
  },
  'periods': const [
    {'id': 8, 'name': 'Periode 1', 'closed_at': null},
    {
      'id': 7,
      'name': 'Voorbereiding',
      'closed_at': '2026-08-01T12:00:00+02:00',
    },
  ],
  'rows': [
    for (final row in _rows('fine_rows')) {...FinesFixtures.rowSam(), ...row},
  ],
  'staff_in_fines': false,
  'totals': _snap['fine_totals'],
  'pot': const {
    'balance_cents': 31500,
    'open_cents': 31500,
    'lines': [
      {
        'key': 'period-8',
        'kind': 'fines',
        'id': null,
        'amount_cents': 17500,
        'description': 'Betaalde boetes · Periode 1',
        'occurred_on': '2026-12-31',
        'created_by': null,
      },
      {
        'key': 'period-7',
        'kind': 'fines',
        'id': null,
        'amount_cents': 14000,
        'description': 'Betaalde boetes · Voorbereiding',
        'occurred_on': '2026-07-31',
        'created_by': null,
      },
    ],
  },
});

// ── Diensten ───────────────────────────────────────────────────────────────

/// Een groepsdienst zoals `seedDuties`: elke zaterdag 12:00 – 17:00, de
/// groepen om de beurt. `rota` = welke groep de komende drie zaterdagen.
typedef _DutyType = ({
  int id,
  String name,
  String icon,
  String slug,
  List<String> rota,
  List<({int id, String name, List<String> members})> groups,
});

List<_DutyType> get _dutyTypes => [
  for (final (i, t) in _rows('duty_types').indexed)
    (
      id: 4 + i,
      name: t['name'] as String,
      icon: t['icon'] as String,
      slug: t['slug'] as String,
      rota: (t['rota'] as List).cast<String>(),
      groups: [
        for (final g in (t['groups'] as List).cast<Map<String, dynamic>>())
          (
            id: g['id'] as int,
            name: g['name'] as String,
            members: (g['members'] as List).cast<String>(),
          ),
      ],
    ),
];

bool _inGroup(_DutyType type, String group) =>
    type.groups.firstWhere((g) => g.name == group).members.contains(_name(_me));

Map<String, dynamic> _dutyRow(_DutyType type, int week) {
  final group = type.rota[week];
  return {
    'kind': 'duty',
    'duty_id': type.id * 10 + week,
    'duty_type_id': type.id,
    'event_id': null,
    'match_bound': false,
    'date': _iso(dutyDay.add(Duration(days: 7 * week)), 0),
    'duty_type': type.slug,
    'title': type.name,
    'icon': type.icon,
    'group_name': group,
    'player_names': type.groups.firstWhere((g) => g.name == group).members,
    'time_range': '12:00 – 17:00',
    'starts_at': '12:00',
    'ends_at': '17:00',
    'notes': null,
    'done': false,
    'mine': _inGroup(type, group),
    'event_label': null,
  };
}

/// Diensten zoals de demo: Kantine en Terrein, elk met vier groepen. Joep
/// zit in beide in groep 2, die over twee weken aan de beurt is.
Map<String, dynamic> dutyOverview() {
  final rows = [
    for (final type in _dutyTypes)
      [for (final (week, _) in type.rota.indexed) _dutyRow(type, week)],
  ];
  final mine = [
    for (var week = 0; week < 3; week++)
      for (final typeRows in rows)
        if (typeRows[week]['mine'] == true) typeRows[week],
  ];
  return {
    'data': {
      'mine': mine,
      'duties': [
        for (final (i, type) in _dutyTypes.indexed)
          {
            'id': type.id,
            'name': type.name,
            'icon': type.icon,
            'mode': 'group',
            'upcoming': rows[i],
            'upcoming_total': rows[i].length,
            'groups': [
              for (final g in type.groups)
                {
                  'id': g.id,
                  'name': g.name,
                  'members': g.members,
                  'mine': g.members.contains(_name(_me)),
                },
            ],
          },
      ],
    },
  };
}

// ── Rad (wie vlagt?) ───────────────────────────────────────────────────────

Map<String, dynamic> wheel() {
  final today = _day(0);
  Map<String, dynamic> spin(int id, int winner, int daysAgo) => {
    'id': id,
    'winner_name': _name(winner),
    'drawn_at': _iso(_day(-daysAgo), 12),
    'drawn_by': _staff[201],
    'can_delete': false,
    'event_id': null,
    'winner_player_id': winner,
  };
  const label = '$demoTeam - $demoOpponent';
  final date = '${today.day} ${_months[today.month - 1]}';
  return {
    'data': {
      'players': _snap['wheel_players'],
      'recent_spins': [
        for (final s in (_snap['spins'] as List).cast<List<dynamic>>())
          spin(s[0] as int, s[1] as int, s[2] as int),
      ],
      'upcoming_match': {
        'id': 412,
        'label': label,
        'date': date,
        'starts_at': _at(_kickoff),
      },
      'preset': {
        'label': label,
        'date': '${_dayNames[today.weekday - 1]} $date',
        'present_ids': _snap['present_ids'],
        'present_staff_ids': const [201, 202],
        'bench_ids': _snap['bench_ids'],
      },
    },
  };
}

// ── Hall of Fame ───────────────────────────────────────────────────────────

Map<String, dynamic> hallOfFame() => {
  'data': {
    'season_id': 4,
    'seasons': const [
      {'id': 4, 'label': '26/27', 'is_active': true},
      {'id': 3, 'label': '25/26', 'is_active': false},
    ],
    'period_id': null,
    'periods': <Object>[],
    'period_awards': <Object>[],
    'titles': _snap['titles'],
    'top_scorers': _snap['top_scorers'],
    'top_assisters': _snap['top_assisters'],
    'top_flaggers': _snap['top_flaggers'],
    'post_match_leaderboards': null,
    'top_motm': _snap['top_motm'],
    'players_with_badges': _snap['badges'],
    'training_points_enabled': true,
    'top_training_points': _snap['top_training_points'],
  },
};

// ── Spaarpot ───────────────────────────────────────────────────────────────

Map<String, dynamic> savings({bool canManage = false}) => {
  'data': {'pots': _snap['pots'], 'can_manage': canManage},
};

// ── Aanmelden (uitgelogd) ──────────────────────────────────────────────────

Map<String, dynamic> signupOptions() => {
  'data': {
    'sports': [
      {
        'value': 'football',
        'label': 'Voetbal',
        'designation': {
          'word': 'elftal',
          'question': 'Welk elftal?',
          'hint':
              'Zoals het bij de club heet, bijvoorbeeld 3, JO17-1 of '
              'Zaterdag 2',
          'example': '3',
        },
        'federation_import': {
          'method': 'paste',
          'name': 'voetbal.nl',
          'hint': 'Uit de URL van de programmapagina',
          'example': 'T429576725',
        },
      },
      {
        'value': 'volleyball',
        'label': 'Volleybal',
        'designation': {
          'word': 'team',
          'question': 'Welk team?',
          'hint': 'Zoals DS1 of HS2',
          'example': 'DS1',
        },
        'federation_import': null,
      },
      {
        'value': 'hockey',
        'label': 'Hockey',
        'designation': {
          'word': 'team',
          'question': 'Welk team?',
          'hint': 'Zoals Heren 3',
          'example': 'Heren 3',
        },
        'federation_import': null,
      },
    ],
    'sport': null,
    'limits': {
      'trainings_min': 1,
      'trainings_max': 7,
      'logo_max_kb': 2048,
      'logo_mimetypes': ['image/png', 'image/jpeg', 'image/svg+xml'],
      'club_search_min_chars': 2,
    },
  },
};

Map<String, dynamic> signupClubs() => {
  'data': [
    {'id': 77, 'name': demoTeam, 'place': 'Utrecht', 'logo_url': null},
  ],
  'meta': {'more': 0},
};

// ── Onboarding (trainer, nieuw team) ───────────────────────────────────────

Map<String, dynamic> onboardingChecklist() {
  const base = 'https://demo-voetbal.assistje.nl';
  return {
    'data': {
      'team': {
        'id': 3,
        'name': demoTeam,
        'onboarded_at': null,
        'needs_onboarding': true,
      },
      'steps': [
        {
          'key': 'team',
          'title': 'Krijg je team erin.',
          'text':
              'Deel één link in de groepsapp; spelers en toeschouwers melden '
              'zich zelf aan. Je hoeft geen e-mailadressen op te zoeken.',
          'href': '/players',
          'url': '$base/players',
          'cta': 'Naar de spelers',
          'done': false,
        },
        {
          'key': 'schedule',
          'title': 'Zet de wedstrijden erin.',
          'text':
              'Laat ons het programma erin zetten, of zet de wedstrijden zelf '
              'in de agenda met de +.',
          'href': '/agenda',
          'url': '$base/agenda',
          'cta': 'Naar de agenda',
          'done': false,
        },
        {
          'key': 'attendance',
          'title': 'Kijk wie er zijn.',
          'text':
              'Bij de eerste wedstrijd zie je in één oogopslag wie komt en wie '
              'afzegt. Daar doet de app zijn werk.',
          'href': '/events/412',
          'url': '$base/events/412',
          'cta': 'Bekijk de opkomst',
          'done': false,
        },
      ],
      'schedule_request': 'available',
      'next_match': null,
    },
  };
}

Map<String, dynamic> teamLink() => {
  'data': {
    'link': {
      'url': 'https://demo-voetbal.assistje.nl/meedoen/Dz7k2p',
      'expires_at': _iso(_day(90), 10),
    },
    'link_state': 'active',
    'expires_days': 90,
    'joined': [
      for (final (id, days) in const [(107, 0), (108, 0), (109, 1)])
        {
          'id': id,
          'name': _name(id),
          'avatar_url': null,
          'role': 'player',
          'joined_at': _iso(_day(-days), 20, 15),
        },
    ],
  },
};
