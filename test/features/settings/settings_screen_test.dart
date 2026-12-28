import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/widgets/sticker_chevron.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/seasons/presentation/seasons_screen.dart';
import 'package:assistje/features/seasons/presentation/widgets/seasons_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'settings_fixtures.dart';

const _index = 'GET /teams/3/settings';

/// Start ingelogd als trainer van team 3, opent `/settings` en tikt daar het
/// onderdeel [tab] aan (`null` = op de lijst blijven). Met [waitFor] alleen
/// openen en wachten tot dat er staat (een fout, of de lijst).
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  Map<String, dynamic>? membership,
  void Function(FakeHttpAdapter http)? setup,
  String? tab = 'team',
  String? waitFor,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [membership ?? SettingsFixtures.trainerMembership()],
    setup: (http) {
      http.on(_index, 200, SettingsFixtures.response());
      setup?.call(http);
    },
  );
  container.read(routerProvider).go(AppRoutes.settings);
  await pumpUntilFound(tester, _key(waitFor ?? 'settings-sections'));
  await tester.pumpAndSettle();
  if (waitFor == null && tab != null) {
    await _tap(tester, _key('settings-row-$tab'));
    await pumpUntilFound(tester, _key('settings-tab-$tab'));
    await tester.pumpAndSettle();
  }
  return (container, backend.http);
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  // Midden in beeld: bovenaan ligt de zwevende kop van de shell eroverheen.
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// De schermacties staan in de topbar onder de ⋯.
Future<void> _openActions(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('shell-actions')));
  await tester.pumpAndSettle();
}

/// De rijen van de lijst, in hun volgorde, met de regel uitleg.
const _rows = {
  'team': ('Team', 'Naam, logo, clubkleur en vaste opstelling'),
  'rsvp': ('Deadlines', 'Tot wanneer kan iemand reageren'),
  'features': ('Functies', 'Boetepot, spaarpot, radje en meer aan of uit'),
  'types': ('Diensten', 'Shirts wassen, vlaggen, rijden'),
  'season': ('Seizoenen', 'Begin, einde en periodes'),
};

const _tabNames = {
  'Team': 'team',
  'Seizoenen': 'season',
  'Deadlines': 'rsvp',
  'Functies': 'features',
  'Diensten': 'types',
};

/// Terug naar de lijst (als je in een onderdeel staat) en [label] aantikken.
Future<void> _tab(WidgetTester tester, String label) async {
  if (_key('settings-sections').evaluate().isEmpty) {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }
  await _tap(tester, _key('settings-row-${_tabNames[label]}'));
}

/// Klapt de kleurkiezer open (hij staat dicht tot je op de kleur tikt).
Future<void> _openColor(WidgetTester tester) =>
    _tap(tester, _key('settings-color-row'));

/// Laat een toast uitlopen (4 s) zodat er geen timer blijft hangen.
Future<void> _settleToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

bool _switchValue(WidgetTester tester, String key) =>
    tester.widget<StickerSwitch>(find.byKey(ValueKey(key))).value;

void main() {
  testWidgets('laadt: een lijst van vijf, Team opent team en agenda-links', (
    tester,
  ) async {
    final (container, _) = await _open(tester, tab: null);

    expect(currentTitle(tester), 'Instellingen');
    // Vijf rijen onder elkaar, elk met één regel uitleg en een pijltje.
    final tops = <double>[];
    for (final MapEntry(key: name, value: (title, hint)) in _rows.entries) {
      final row = _key('settings-row-$name');
      expect(row, findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text(title)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.text(hint)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.byType(StickerChevron)),
        findsOneWidget,
      );
      tops.add(tester.getTopLeft(row).dy);
    }
    expect(tops, orderedEquals([...tops]..sort()));
    // Geen keuzelijst meer, en nog geen formulier.
    expect(_key('settings-tabs'), findsNothing);
    expect(_key('settings-team-card'), findsNothing);

    await _tap(tester, _key('settings-row-team'));
    expect(currentTitle(tester), 'Team');
    expect(
      container.read(routerProvider).state.uri.toString(),
      '/settings?tab=team',
    );
    expect(
      tester.widget<TextField>(_key('settings-team-name')).controller!.text,
      'Vogels 3',
    );
    expect(_key('settings-formation-4-3-3'), findsOneWidget);
    expect(_key('settings-ical-events'), findsOneWidget);
    expect(_key('settings-ical-trainings'), findsOneWidget);
    expect(_key('settings-read-only'), findsNothing);
    expect(_key('settings-team-save'), findsOneWidget);
    // Geen logo: geen "verwijderen" en geen "tot de rand".
    expect(_key('settings-logo-remove'), findsNothing);
    expect(_key('settings-logo-fills'), findsNothing);
  });

  testWidgets('team opslaan stuurt naam, kleur en opstelling', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(
        'PATCH /teams/3/settings/team',
        200,
        SettingsFixtures.response(
          SettingsFixtures.settings(
            team: SettingsFixtures.team(name: 'Vogels 4', formation: '4-4-2'),
          ),
        ),
      ),
    );

    await tester.enterText(_key('settings-team-name'), 'Vogels 4');
    await _openColor(tester);
    await tester.enterText(_key('settings-team-color'), '#C8102E');
    await _tap(tester, _key('settings-formation-4-4-2'));
    await _tap(tester, _key('settings-team-save'));

    expect(http.requestsTo('PATCH /teams/3/settings/team').single.body, {
      'name': 'Vogels 4',
      'primary_color': '#C8102E',
      'formation': '4-4-2',
    });
    expect(find.text('Opgeslagen'), findsOneWidget);
    await _settleToast(tester);
  });

  testWidgets('ongeldige kleur wordt niet verstuurd', (tester) async {
    final (_, http) = await _open(tester);

    await _openColor(tester);
    await tester.enterText(_key('settings-team-color'), '#12');
    await _tap(tester, _key('settings-team-save'));

    expect(find.text('Gebruik een kleurcode als #006837.'), findsOneWidget);
    expect(http.requestsTo('PATCH /teams/3/settings/team'), isEmpty);
  });

  testWidgets('nieuwe agenda-link vraagt eerst bevestiging', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(
        'POST /teams/3/settings/ical/rotate',
        200,
        SettingsFixtures.response(
          SettingsFixtures.settings(
            ical: {
              'events_url': 'https://assistje.nl/calendar/XyZ48/events.ics',
              'trainings_url':
                  'https://assistje.nl/calendar/XyZ48/trainings.ics',
            },
          ),
        ),
      ),
    );

    await _tap(tester, _key('settings-ical-rotate'));
    await _tap(tester, _key('settings-confirm-cancel'));
    expect(http.requestsTo('POST /teams/3/settings/ical/rotate'), isEmpty);

    await _tap(tester, _key('settings-ical-rotate'));
    await _tap(tester, _key('settings-confirm-ok'));
    expect(http.requestsTo('POST /teams/3/settings/ical/rotate'), hasLength(1));
    expect(
      find.text('https://assistje.nl/calendar/XyZ48/events.ics'),
      findsOneWidget,
    );
    await _settleToast(tester);
  });

  testWidgets('functie uitzetten slaat meteen op (optimistisch)', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(
        'PATCH /teams/3/settings/features/fines',
        200,
        SettingsFixtures.response(
          SettingsFixtures.settings(
            features: SettingsFixtures.features(fines: false),
          ),
        ),
      ),
    );
    await _tab(tester, 'Functies');

    expect(_switchValue(tester, 'settings-feature-switch-fines'), isTrue);
    // Boetepot aan: staf-boetes en gasten in de boetepot zichtbaar.
    expect(_key('settings-staff-in-fines'), findsOneWidget);
    expect(_key('settings-guest-in-fines'), findsOneWidget);
    expect(_key('settings-carpool-hours'), findsOneWidget);

    await _tap(tester, _key('settings-feature-switch-fines'));

    expect(
      http.requestsTo('PATCH /teams/3/settings/features/fines').single.body,
      {'enabled': false},
    );
    expect(_switchValue(tester, 'settings-feature-switch-fines'), isFalse);
    expect(_key('settings-staff-in-fines'), findsNothing);
    expect(_key('settings-guest-in-fines'), findsNothing);
  });

  testWidgets('functie: fout draait terug en toont een melding', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on('PATCH /teams/3/settings/features/stats', 500, {
        'message': 'Kapot.',
      }),
    );
    await _tab(tester, 'Functies');

    await _tap(tester, _key('settings-feature-switch-stats'));

    expect(
      http.requestsTo('PATCH /teams/3/settings/features/stats'),
      hasLength(1),
    );
    expect(_switchValue(tester, 'settings-feature-switch-stats'), isTrue);
    expect(find.text('Opslaan mislukt'), findsOneWidget);
    await _settleToast(tester);
  });

  testWidgets('gasten en carpool-uren', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on(
          'PATCH /teams/3/settings/guests',
          200,
          SettingsFixtures.response(
            SettingsFixtures.settings(
              guests: {
                'attendance': 'none',
                'in_fines': false,
                'in_stats': true,
                'staff_in_fines': false,
              },
            ),
          ),
        )
        ..on(
          'PATCH /teams/3/settings/carpool-hours',
          200,
          SettingsFixtures.response(
            SettingsFixtures.settings(
              carpoolHours: 6,
              guests: {
                'attendance': 'none',
                'in_fines': false,
                'in_stats': true,
                'staff_in_fines': false,
              },
            ),
          ),
        ),
    );
    await _tab(tester, 'Functies');

    await _tap(tester, _key('settings-guests-none'));
    expect(http.requestsTo('PATCH /teams/3/settings/guests').single.body, {
      'guest_attendance': 'none',
    });
    // Gasten doen nergens aan mee: de schakelaars verdwijnen.
    expect(_key('settings-guest-in-stats'), findsNothing);

    await _tap(tester, _key('settings-carpool-6'));
    expect(
      http.requestsTo('PATCH /teams/3/settings/carpool-hours').single.body,
      {'hours': 6},
    );
  });

  testWidgets('bij de 0: alleen met staf in de boetes, slaat meteen op', (
    tester,
  ) async {
    Map<String, dynamic> guests(String to) => {
      'attendance': 'training',
      'in_fines': false,
      'in_stats': true,
      'staff_in_fines': true,
      'clean_sheet_fines_to': to,
    };
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on(
          'PATCH /teams/3/settings/guests',
          200,
          SettingsFixtures.response(
            SettingsFixtures.settings(guests: guests('sideline')),
          ),
        ),
    );
    await _tab(tester, 'Functies');
    // Staf krijgt geen boetes: geen keuze.
    expect(_key('settings-clean-sheet'), findsNothing);

    await _tap(tester, _key('settings-staff-in-fines'));
    expect(http.requestsTo('PATCH /teams/3/settings/guests').last.body, {
      'staff_in_fines': true,
    });
    expect(_key('settings-clean-sheet'), findsOneWidget);
    expect(find.text('Bij de 0'), findsOneWidget);
    expect(find.text('Ook wie "Kijken" antwoordde.'), findsOneWidget);

    http.on(
      'PATCH /teams/3/settings/guests',
      200,
      SettingsFixtures.response(
        SettingsFixtures.settings(guests: guests('not_playing')),
      ),
    );
    await _tap(tester, _key('settings-clean-sheet-not_playing'));
    expect(http.requestsTo('PATCH /teams/3/settings/guests').last.body, {
      'clean_sheet_fines_to': 'not_playing',
    });
    expect(
      find.text('Ook wie kwam kijken of zich had afgemeld.'),
      findsOneWidget,
    );
  });

  testWidgets('geblesseerden betalen de 0: los van de staf, slaat meteen op', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(
        'PATCH /teams/3/settings/guests',
        200,
        SettingsFixtures.response(
          SettingsFixtures.settings(
            guests: {
              'attendance': 'training',
              'in_fines': false,
              'in_stats': true,
              'staff_in_fines': false,
              'clean_sheet_fines_to': 'sideline',
              'injured_in_clean_sheet': true,
            },
          ),
        ),
      ),
    );
    await _tab(tester, 'Functies');
    // Zonder staf in de boetes staat hij er ook.
    expect(_key('settings-clean-sheet'), findsNothing);
    expect(_switchValue(tester, 'settings-injured-in-clean-sheet'), isFalse);
    expect(find.text('Geblesseerden betalen de 0'), findsOneWidget);

    await _tap(tester, _key('settings-injured-in-clean-sheet'));
    expect(http.requestsTo('PATCH /teams/3/settings/guests').last.body, {
      'injured_in_clean_sheet': true,
    });
    expect(_switchValue(tester, 'settings-injured-in-clean-sheet'), isTrue);
  });

  testWidgets('deadlines: wedstrijd en training elk een eigen soort', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(
        'PATCH /teams/3/settings/rsvp',
        200,
        SettingsFixtures.response(),
      ),
    );
    await _tab(tester, 'Deadlines');

    expect(
      find.text(
        'Begint de wedstrijd zaterdag om 14:30, dan is de deadline vrijdag om '
        '14:30 (de dag ervoor).',
      ),
      findsOneWidget,
    );

    await _tap(tester, _key('settings-rsvp-match-days'));
    expect(
      find.text(
        'Begint de wedstrijd zaterdag om 14:30, dan is de deadline donderdag '
        'om 18:00 (2 dagen ervoor).',
      ),
      findsOneWidget,
    );
    await _tap(tester, _key('settings-rsvp-training-days'));
    expect(
      find.text(
        'Begint de training dinsdag om 19:00, dan is de deadline dinsdag om '
        '16:00 (de dag zelf).',
      ),
      findsOneWidget,
    );
    await _tap(tester, _key('settings-rsvp-training-weekly'));
    await _tap(tester, _key('settings-rsvp-training-day-7'));
    await _tap(tester, _key('settings-rsvp-save'));

    expect(http.requestsTo('PATCH /teams/3/settings/rsvp').single.body, {
      'match': {'mode': 'days', 'days': 2, 'time': '18:00'},
      'training': {'mode': 'weekly', 'weekday': 7, 'time': '16:00'},
      'confirmed': false,
    });
    await _settleToast(tester);
  });

  testWidgets('deadlines: al voorbij vraagt eerst om bevestiging', (
    tester,
  ) async {
    const path = 'PATCH /teams/3/settings/rsvp';
    const warning = 'Deze deadline is al voorbij voor Thuis (za 12 sep 14:30).';
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(path, 422, {
        'message': warning,
        'errors': {
          'confirmed': [warning],
        },
      }),
    );
    await _tab(tester, 'Deadlines');
    await _tap(tester, _key('settings-rsvp-save'));

    expect(find.text(warning), findsOneWidget);
    http.on(path, 200, SettingsFixtures.response());
    await _tap(tester, _key('settings-rsvp-confirm'));

    final bodies = [
      for (final request in http.requestsTo(path)) request.body as Map,
    ];
    expect([for (final b in bodies) b['confirmed']], [false, true]);
    await _settleToast(tester);
  });

  testWidgets('seizoen: alleen-lezen en door naar /seasons', (tester) async {
    final (container, _) = await _open(tester);
    await _tab(tester, 'Seizoenen');

    expect(find.text('2026/2027'), findsOneWidget);
    expect(_key('settings-period-5'), findsOneWidget);
    expect(_key('settings-season-expired'), findsNothing);

    await _tap(tester, _key('settings-open-seasons'));
    expect(container.read(routerProvider).state.uri.path, AppRoutes.seasons);
    expect(find.byType(SeasonsScreen), findsOneWidget);
  });

  testWidgets('diensttype aanmaken via de sheet', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(
        'POST /teams/3/settings/duty-types',
        201,
        SettingsFixtures.response(
          SettingsFixtures.settings(
            dutyTypes: [
              SettingsFixtures.wash(),
              SettingsFixtures.canteen(),
              {
                ...SettingsFixtures.wash(),
                'id': 31,
                'name': 'Rijden',
                'icon': 'Car',
                'away_only': true,
                'auto_rotate': false,
              },
            ],
          ),
        ),
      ),
    );
    expect(_key('settings-duty-add'), findsNothing);
    await _tab(tester, 'Diensten');

    expect(_key('settings-duty-12'), findsOneWidget);
    expect(_key('settings-duty-13'), findsOneWidget);
    await _openActions(tester);
    await tester.pumpAndSettle();
    expect(_key('settings-duty-form'), findsOneWidget);

    // Lege naam: niets verstuurd.
    await _tap(tester, _key('settings-duty-submit'));
    expect(find.text('Vul een naam in.'), findsOneWidget);
    expect(http.requestsTo('POST /teams/3/settings/duty-types'), isEmpty);

    await tester.enterText(_key('settings-duty-name'), 'Rijden');
    await _tap(tester, _key('settings-duty-icon-Car'));
    await _tap(tester, _key('settings-duty-mode-individual'));
    // "Alleen uitwedstrijden" alleen bij een wedstrijd.
    expect(_key('settings-duty-away-only'), findsNothing);
    await _tap(tester, _key('settings-duty-scope-match'));
    expect(_key('settings-duty-auto-rotate'), findsOneWidget);
    expect(_switchValue(tester, 'settings-duty-away-only'), isFalse);
    await _tap(tester, _key('settings-duty-away-only'));
    expect(_switchValue(tester, 'settings-duty-away-only'), isTrue);
    await _tap(tester, _key('settings-duty-guests'));
    await _tap(tester, _key('settings-duty-submit'));

    expect(http.requestsTo('POST /teams/3/settings/duty-types').single.body, {
      'name': 'Rijden',
      'icon': 'Car',
      'mode': 'individual',
      'scope': 'match',
      'away_only': true,
      'auto_rotate': false,
      'on_unavailable': 'reassign',
      'pool': ['players', 'guests'],
      'pool_members': <String>[],
    });
    expect(_key('settings-duty-form'), findsNothing);
    expect(_key('settings-duty-31'), findsOneWidget);
    // Badge in de lijst: alleen uit (licht: labeltjes in hoofdletters).
    expect(
      find.descendant(
        of: _key('settings-duty-31'),
        matching: find.text('BIJ UITWEDSTRIJD'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _key('settings-duty-12'),
        matching: find.text('BIJ WEDSTRIJD'),
      ),
      findsOneWidget,
    );
    expect(find.text('Diensttype toegevoegd'), findsOneWidget);
    await _settleToast(tester);
  });

  testWidgets('diensttype: 422 op naam blijft in de sheet', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on('POST /teams/3/settings/duty-types', 422, {
        'message': 'Ongeldig.',
        'errors': {
          'name': ['Deze naam bestaat al.'],
        },
      }),
    );
    await _tab(tester, 'Diensten');
    await _openActions(tester);
    await tester.pumpAndSettle();
    await tester.enterText(_key('settings-duty-name'), 'Wassen');
    // De sheet is in licht langer dan het scherm: eerst het veld laten
    // scrollen, dan pas naar Opslaan.
    await tester.pumpAndSettle();
    await _tap(tester, _key('settings-duty-submit'));

    expect(find.text('Deze naam bestaat al.'), findsOneWidget);
    expect(_key('settings-duty-form'), findsOneWidget);
  });

  testWidgets('diensttype wijzigen en verwijderen', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on(
          'PATCH /teams/3/settings/duty-types/13',
          200,
          SettingsFixtures.response(),
        )
        ..on(
          'DELETE /teams/3/settings/duty-types/13',
          200,
          SettingsFixtures.response(
            SettingsFixtures.settings(dutyTypes: [SettingsFixtures.wash()]),
          ),
        ),
    );
    await _tab(tester, 'Diensten');

    await _tap(tester, _key('settings-duty-13'));
    // Groepsdienst: geen "zelf kiezen" in de pool.
    expect(_key('settings-duty-pool-custom'), findsNothing);
    await _tap(tester, _key('settings-duty-pool-staff'));
    await _tap(tester, _key('settings-duty-submit'));
    final sent =
        http.requestsTo('PATCH /teams/3/settings/duty-types/13').single.body!
            as Map;
    expect(sent['name'], 'Kantine');
    expect(sent['mode'], 'group');
    expect(sent['pool'], ['players', 'staff']);
    await _settleToast(tester);

    // Scherm 10: geen prullenbak in de rij; tik op de rij en verwijder
    // onderaan in het venster, na een vraag.
    expect(_key('settings-duty-delete-13'), findsNothing);
    await _tap(tester, _key('settings-duty-13'));
    final delete = _key('settings-duty-form-delete');
    expect(tester.widget(delete), isA<DangerButton>());
    await _tap(tester, delete);
    await _tap(tester, _key('settings-confirm-cancel'));
    expect(http.requestsTo('DELETE /teams/3/settings/duty-types/13'), isEmpty);
    expect(delete, findsOneWidget);
    await _tap(tester, delete);
    await _tap(tester, _key('settings-confirm-ok'));
    expect(
      http.requestsTo('DELETE /teams/3/settings/duty-types/13'),
      hasLength(1),
    );
    expect(delete, findsNothing);
    expect(_key('settings-duty-13'), findsNothing);
    expect(find.text('Diensttype verwijderd'), findsOneWidget);
    await _settleToast(tester);
  });

  testWidgets('nieuw diensttype: geen Verwijderen in het venster', (
    tester,
  ) async {
    await _open(tester);
    await _tab(tester, 'Diensten');
    await tester.tap(find.byKey(const Key('shell-actions')));
    await tester.pumpAndSettle();
    expect(_key('settings-duty-submit'), findsOneWidget);
    expect(_key('settings-duty-form-delete'), findsNothing);
  });

  testWidgets('demo-team: alleen-lezen', (tester) async {
    await _open(
      tester,
      membership: SettingsFixtures.trainerMembership(demo: true),
    );

    expect(_key('settings-read-only'), findsOneWidget);
    expect(
      find.text(
        'Dit is een demoteam: je kunt rondkijken, maar niets wijzigen.',
      ),
      findsOneWidget,
    );
    expect(_key('settings-team-save'), findsNothing);
    expect(_key('settings-ical-rotate'), findsNothing);
    expect(_key('settings-logo-upload'), findsNothing);
    // Agenda-links kopiëren mag wel.
    expect(_key('settings-ical-copy-events'), findsOneWidget);

    await _tab(tester, 'Functies');
    expect(
      tester
          .widget<StickerSwitch>(_key('settings-feature-switch-fines'))
          .onChanged,
      isNull,
    );

    await _tab(tester, 'Diensten');
    expect(_key('settings-duty-add'), findsNothing);
    expect(_key('settings-duty-delete-12'), findsNothing);
  });

  testWidgets('403 op laden: alleen voor de trainer', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on(_index, 403, {'message': 'Nee.'}),
      waitFor: 'settings-forbidden',
    );

    expect(find.text('Alleen voor de trainer'), findsOneWidget);
    expect(_key('settings-sections'), findsNothing);
  });

  testWidgets('403 bij schrijven: valt terug op alleen-lezen', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on('PATCH /teams/3/settings/features/fines', 403, {
        'message': 'Demo.',
      }),
    );
    await _tab(tester, 'Functies');

    await _tap(tester, _key('settings-feature-switch-fines'));

    expect(_key('settings-read-only'), findsOneWidget);
    expect(_switchValue(tester, 'settings-feature-switch-fines'), isTrue);
    expect(
      tester
          .widget<StickerSwitch>(_key('settings-feature-switch-fines'))
          .onChanged,
      isNull,
    );
    await _settleToast(tester);
  });

  testWidgets('laadfout toont opnieuw proberen', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(_index, 500, {'message': 'Kapot.'}),
      waitFor: 'settings-error',
    );

    http.on(_index, 200, SettingsFixtures.response());
    await _tap(tester, _key('settings-retry'));
    await pumpUntilFound(tester, _key('settings-sections'));
    expect(_key('settings-error'), findsNothing);
  });

  group('niet opgeslagen', () {
    testWidgets('teamnaam: terug naar de lijst vraagt eerst', (tester) async {
      final (container, _) = await _open(tester);
      await tester.enterText(_key('settings-team-name'), 'Andere naam');
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Wijzigingen weggooien?'), findsOneWidget);
      await _tap(tester, _key('sheet-discard-back'));
      expect(find.text('Andere naam'), findsWidgets);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, _key('sheet-discard-ok'));
      expect(_key('settings-team-name'), findsNothing);
      expect(_key('settings-sections'), findsOneWidget);
      expect(container.read(routerProvider).state.uri.toString(), '/settings');
    });

    testWidgets('teamnaam: de terugknop vraagt ook eerst', (tester) async {
      await _open(tester);
      await tester.enterText(_key('settings-team-name'), 'Andere naam');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('shell-back')));
      await tester.pumpAndSettle();
      expect(find.text('Wijzigingen weggooien?'), findsOneWidget);
      await _tap(tester, _key('sheet-discard-ok'));
      expect(_key('settings-sections'), findsOneWidget);
    });

    testWidgets('niets veranderd: geen vraag', (tester) async {
      await _open(tester);
      await _tab(tester, 'Functies');
      expect(find.text('Wijzigingen weggooien?'), findsNothing);
      expect(_key('settings-feature-fines'), findsOneWidget);
    });
  });

  test('een datum in een ander jaar krijgt het jaar erbij', () {
    final now = DateTime(2026, 12, 26);
    expect(formatSeasonDate('2026-08-01', now: now), 'za 1 aug');
    expect(formatSeasonDate('2027-05-31', now: now), 'ma 31 mei 2027');
    expect(formatSeasonDate(null), '?');
  });

  testWidgets('schakelaar: de tekst ernaast werkt ook', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on('PATCH /teams/3/settings/features', 204),
    );
    await _tab(tester, 'Functies');
    final before = _switchValue(tester, 'settings-feature-switch-fines');
    await _tap(
      tester,
      find
          .descendant(
            of: _key('settings-feature-fines'),
            matching: find.byType(Text),
          )
          .first,
    );
    expect(
      http.requests.where((r) => r.method == 'PATCH' || r.method == 'PUT'),
      hasLength(1),
    );
    expect(before, isTrue);
  });

  testWidgets('half ingevuld diensttype wegtikken vraagt eerst', (
    tester,
  ) async {
    final (_, http) = await _open(tester);
    await _tab(tester, 'Diensten');
    final form = _key('settings-duty-form');

    await _openActions(tester);
    await tester.tapAt(const Offset(5, 20));
    await tester.pumpAndSettle();
    expect(form, findsNothing);

    await _openActions(tester);
    await tester.enterText(_key('settings-duty-name'), 'Rijden');
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 20));
    await tester.pumpAndSettle();
    await _tap(tester, _key('sheet-discard-back'));
    expect(find.text('Rijden'), findsOneWidget);

    await tester.tapAt(const Offset(5, 20));
    await tester.pumpAndSettle();
    await _tap(tester, _key('sheet-discard-ok'));
    expect(form, findsNothing);
    expect(http.requestsTo('POST /teams/3/settings/duty-types'), isEmpty);
  });

  testWidgets('deadline: alleen "krijgt een boete" als die soort aan staat', (
    tester,
  ) async {
    Map<String, dynamic> settings({bool? match}) => SettingsFixtures.response({
      ...SettingsFixtures.settings(
        features: [
          {'key': 'fines', 'label': 'Boetepot', 'enabled': true},
        ],
      ),
      if (match != null)
        'automatic_fines': {
          'missed_rsvp_training': false,
          'missed_rsvp_match': match,
        },
    });
    for (final (match, text) in [
      (false, 'blijft zonder boete'),
      (true, 'krijgt automatisch een boete'),
      // An older server does not say; the text stays as it was.
      (null, 'krijgt automatisch een boete'),
    ]) {
      await _open(
        tester,
        setup: (http) => http.on(_index, 200, settings(match: match)),
      );
      await _tab(tester, 'Deadlines');
      expect(find.textContaining(text), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('speelduur: hint per aantal spelers, niet bij een onbekende '
      'formatie', (tester) async {
    for (final (formation, text) in [
      ('2-1-2', 'O10 2 × 25'),
      ('2-2-1', 'O10 2 × 25'),
      ('3-3-1', 'Bij 8 tegen 8'),
      ('4-3-3', null),
      ('1-1-1', null),
    ]) {
      await _open(
        tester,
        setup: (http) => http.on(
          _index,
          200,
          SettingsFixtures.response({
            ...SettingsFixtures.settings(
              team: SettingsFixtures.team(formation: formation),
            ),
            'match_duration': {
              'period_minutes': null,
              'default_period_minutes': 45,
              'period_count': 2,
              'period_label': 'Helft',
              'period_plural': 'Helften',
            },
          }),
        ),
      );
      final hint = _key('settings-match-duration-hint');
      if (text == null) {
        expect(hint, findsNothing);
      } else {
        expect(
          find.descendant(of: hint, matching: find.textContaining(text)),
          findsOneWidget,
        );
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  group('clubkleur', () {
    testWidgets('de kiezer opent pas als je op de kleur tikt', (tester) async {
      await _open(tester);

      // Dicht: één rij met de kleur en "Aanpassen", geen vlak en geen code.
      final row = _key('settings-color-row');
      expect(
        find.descendant(of: row, matching: find.text('#006837')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.text('Aanpassen')),
        findsOneWidget,
      );
      expect(_key('settings-color-picker'), findsNothing);
      expect(_key('settings-team-color'), findsNothing);
      expect(tester.getSize(row).height, greaterThanOrEqualTo(44));

      await _openColor(tester);
      expect(_key('settings-color-picker'), findsOneWidget);
      expect(_key('settings-team-color'), findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text('Klaar')),
        findsOneWidget,
      );

      // Een andere kleur staat meteen in de rij; dichtklappen houdt hem.
      await tester.enterText(_key('settings-team-color'), '#C8102E');
      await tester.pumpAndSettle();
      await _openColor(tester);
      expect(_key('settings-color-picker'), findsNothing);
      expect(
        find.descendant(of: row, matching: find.text('#C8102E')),
        findsOneWidget,
      );
    });

    testWidgets('alleen-lezen: de kleur staat er, maar opent niets', (
      tester,
    ) async {
      await _open(
        tester,
        membership: SettingsFixtures.trainerMembership(demo: true),
      );
      final row = _key('settings-color-row');
      expect(
        find.descendant(of: row, matching: find.text('Aanpassen')),
        findsNothing,
      );
      await _openColor(tester);
      expect(_key('settings-color-picker'), findsNothing);
    });
  });

  group('een link naar een onderdeel', () {
    testWidgets('?tab= opent meteen dat onderdeel, met zijn naam als titel', (
      tester,
    ) async {
      final (container, _) = await pumpSignedIn(
        tester,
        teams: [SettingsFixtures.trainerMembership()],
        setup: (http) => http.on(_index, 200, SettingsFixtures.response()),
      );
      container.read(routerProvider).go('/settings?tab=season');
      await pumpUntilFound(tester, _key('settings-tab-season'));
      await tester.pumpAndSettle();
      expect(currentTitle(tester), 'Seizoenen');
      expect(_key('settings-sections'), findsNothing);
    });

    testWidgets('een onbekend onderdeel toont de lijst', (tester) async {
      final (container, _) = await pumpSignedIn(
        tester,
        teams: [SettingsFixtures.trainerMembership()],
        setup: (http) => http.on(_index, 200, SettingsFixtures.response()),
      );
      container.read(routerProvider).go('/settings?tab=bestaat-niet');
      await pumpUntilFound(tester, _key('settings-sections'));
      expect(currentTitle(tester), 'Instellingen');
    });

    testWidgets('"nieuw diensttype" alleen bij Diensten', (tester) async {
      await _open(tester, tab: null);
      expect(find.byKey(const Key('shell-actions')), findsNothing);
      await _tab(tester, 'Diensten');
      await _openActions(tester);
      expect(_key('settings-duty-add'), findsOneWidget);
    });
  });
}
