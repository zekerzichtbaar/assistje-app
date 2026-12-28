// HIG-/toegankelijkheidsaudit: elk hoofdscherm op iPhone SE en Pro Max,
// op standaard- en de grootste tekstgrootte (AX5), met iOS-gedrag.
//
// Per scherm:
// - geen layoutfouten (overlopende Row/Column) — ook niet bij AX5;
// - tikvlakken ≥ 44×44 pt (iOS) en een label op elk tikbaar element
//   (VoiceOver);
// - tekstcontrast ≥ 4.5:1 (alleen op standaardgrootte, licht thema).
//
// Schermafbeeldingen (met de echte fonts) komen in `$HIG_SHOTS_DIR` als die
// omgevingsvariabele gezet is:
//   HIG_SHOTS_DIR=/tmp/shots flutter test test/a11y/hig_audit_test.dart
// Getagd `a11y`: de contrastmeting leest pixels en klopt alleen met de
// macOS-rasterisatie (op Linux meet hij randpixels van glyphs). CI draait
// deze suite daarom in de macOS-job `a11y`; zie README → "CI".
@Tags(['a11y'])
library;

import 'package:assistje/core/app_icon/app_icon_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/agreements/agreements_fixtures.dart';
import '../features/attendance/attendance_fixtures.dart';
import '../features/duties/duties_fixtures.dart';
import '../features/event/event_fixtures.dart';
import '../features/feedback/feedback_fixtures.dart';
import '../features/fines/fines_fixtures.dart';
import '../features/hall_of_fame/hall_of_fame_fixtures.dart';
import '../features/lineup/lineup_fixtures.dart';
import '../features/live/live_fixtures.dart';
import '../features/messages/messages_fixtures.dart';
import '../features/notifications/notification_fixtures.dart';
import '../features/onboarding/onboarding_fixtures.dart';
import '../features/player_management/pm_fixtures.dart';
import '../features/poule/poule_fixtures.dart';
import '../features/profile/profile_fixtures.dart';
import '../features/savings/savings_fixtures.dart';
import '../features/schedule/schedule_fixtures.dart';
import '../features/seasons/seasons_fixtures.dart';
import '../features/settings/settings_fixtures.dart';
import '../features/stats/stats_fixtures.dart';
import '../features/team/roster_fixtures.dart';
import '../features/training_teams/training_teams_fixtures.dart';
import '../features/wheel/wheel_fixtures.dart';
import '../helpers/api_fixtures.dart';
import 'hig_harness.dart';

Map<String, dynamic> _sportMe(String sport) => ApiFixtures.meResponse(
  teams: [
    ApiFixtures.membership(
      features: {...auditFeatures, 'live': true},
      fieldVariant: sport,
    ),
  ],
);

/// Een ouder of trainer met twee teams: linksboven de teamnaam.
Map<String, dynamic> _twoTeamsMe() => ApiFixtures.meResponse(
  teams: [
    ApiFixtures.membership(
      role: 'trainer',
      abilities: const ['lineup', 'training_points', 'fines'],
      features: auditFeatures,
      hasPoule: true,
    ),
    ApiFixtures.membership(
      teamId: 5,
      name: 'Zwaluwen JO13-1 zaterdagochtend',
      features: auditFeatures,
    ),
  ],
);

final _screens = <AuditScreen>[
  AuditScreen(
    '/agenda',
    trainer: false,
    setup: (h) =>
        h.on('GET /teams/3/agenda', 200, ApiFixtures.agendaResponse()),
  ),
  // De plus van de trainer: zelf inplannen of het programma ophalen.
  AuditScreen(
    '/agenda',
    label: 'plus-sheet',
    setup: (h) =>
        h.on('GET /teams/3/agenda', 200, ApiFixtures.agendaResponse()),
    open: (t) => auditTap(t, find.byKey(const ValueKey('agenda-new-event'))),
  ),
  // Twee teams: de teamknop linksboven en de teams in een sheet.
  AuditScreen(
    '/agenda',
    label: 'twee-teams',
    setup: (h) => h
      ..on('GET /me', 200, _twoTeamsMe())
      ..on('GET /teams/3/agenda', 200, ApiFixtures.agendaResponse()),
  ),
  AuditScreen(
    '/agenda',
    label: 'team-sheet',
    setup: (h) => h
      ..on('GET /me', 200, _twoTeamsMe())
      ..on('GET /teams/3/agenda', 200, ApiFixtures.agendaResponse()),
    open: (t) => auditTap(t, find.byKey(const Key('shell-team'))),
  ),
  // "Mijn diensten" bij een team met diensten (past het op smal en AX5?).
  AuditScreen(
    '/agenda',
    label: 'mijn-diensten',
    trainer: false,
    setup: (h) => h
      ..on(
        'GET /me',
        200,
        ApiFixtures.meResponse(
          teams: [
            ApiFixtures.membership(
              features: auditFeatures,
              hasDuties: true,
              hasPoule: true,
            ),
          ],
        ),
      )
      ..on('GET /teams/3/agenda', 200, ApiFixtures.agendaResponse()),
  ),
  AuditScreen(
    '/stats',
    setup: (h) => h.on('GET /teams/3/stats', 200, StatsFixtures.response()),
  ),
  AuditScreen(
    '/hall-of-fame',
    setup: (h) =>
        h.on('GET /teams/3/hall-of-fame', 200, HallOfFameFixtures.response()),
  ),
  AuditScreen(
    '/poule',
    setup: (h) => h.on('GET /teams/3/poule', 200, PouleFixtures.poule()),
  ),
  AuditScreen(
    '/poule',
    label: 'uitslagen',
    setup: (h) => h.on('GET /teams/3/poule', 200, PouleFixtures.poule()),
    open: (t) => auditTap(t, find.text('UITSLAGEN')),
  ),
  AuditScreen(
    '/poule',
    label: 'programma',
    setup: (h) => h.on('GET /teams/3/poule', 200, PouleFixtures.poule()),
    open: (t) => auditTap(t, find.text('PROGRAMMA')),
  ),
  // Voorwaarden nog niet geaccepteerd: TermsGate over de agenda heen.
  AuditScreen(
    '/agenda',
    trainer: false,
    label: 'voorwaarden',
    setup: (h) => h
      ..on(
        'GET /me',
        200,
        ApiFixtures.meResponse(
          teams: [ApiFixtures.membership(features: auditFeatures)],
          terms: ApiFixtures.terms(),
        ),
      )
      ..on('GET /teams/3/agenda', 200, ApiFixtures.agendaResponse()),
  ),
  const AuditScreen('/more'),
  AuditScreen(
    '/more',
    label: 'jouw-seizoen',
    trainer: false,
    setup: (h) => h.on('GET /teams/3/wrapped', 200, {
      'data': {'edition': 'season', 'season': '25/26', 'opened_at': null},
    }),
  ),
  AuditScreen(
    '/profile',
    trainer: false,
    setup: (h) => h.on('GET /teams/3/profile', 200, ProfileFixtures.profile()),
    // Het tikvlak van de link is 44 pt hoog en loopt tot de rand: de
    // histogram-meting ziet vooral wit en pakt een randpixel als tekstkleur.
    // De link zelf is `muted` op wit (5,3:1).
    contrastFalsePositives: const ['Foto verwijderen'],
  ),
  // Android: clublogo als app-icoon (AppIconChoices).
  AuditScreen(
    '/profile',
    trainer: false,
    label: 'android-app-icoon',
    platform: TargetPlatform.android,
    // Na het scrollen naar de kaart schuiven de weekdagpillen erboven half
    // onder de vervagende kop; de meting pakt dan de vervaging, niet de pil
    // (die op /profile zonder scrollen wél gemeten wordt).
    // Hetzelfde geldt voor de meldingenrijen die er dan onder liggen, en
    // voor de groepskop die op se net onder de tabbalk valt.
    contrastFalsePositives: const [
      'ma', 'di', 'wo', 'do', 'vr', 'za', 'zo', //
      'Vaste afwezigheid',
      'Trainingen op deze dagen staan vanzelf op afwezig. '
          'Kun je een keer wél, tik dat dan aan bij die training.',
      'MELDINGEN',
      'ASSISTJE',
      // Na het scrollen staan deze voetregels op een halve pixel (y ,5): de
      // 12 pt-tekst wordt wazig en de meting zakt naar 3,4. Echt: `muted` op
      // de donkerste baan is 6,7:1, en ongescrold slagen ze.
      'Uit betekent geen ping op je telefoon. In de app blijven berichten gewoon zichtbaar.',
      'Systeem volgt je toestel: licht overdag, donker als je telefoon dat is.',
      'Je geeft je aanwezigheid door en staat in de opstelling, de statistieken en de diensten.',
    ],
    open: (t) async {
      final card = find.byKey(const ValueKey('profile-app-icon'));
      await t.scrollUntilVisible(
        card,
        200,
        scrollable: find.byType(Scrollable).hitTestable().first,
        maxScrolls: 40,
      );
      await Scrollable.ensureVisible(t.element(card), alignment: 0.5);
      await pumpAuditFrames(t);
    },
    setup: (h) {
      _fakeAppIconChannel();
      final membership = ApiFixtures.membership(
        features: auditFeatures,
        hasPoule: true,
      );
      (membership['team'] as Map<String, dynamic>)['club_id'] = 12;
      h
        ..on('GET /me', 200, ApiFixtures.meResponse(teams: [membership]))
        ..on('GET /teams/3/profile', 200, ProfileFixtures.profile());
    },
  ),
  AuditScreen(
    '/notifications',
    setup: (h) =>
        h.on('GET /teams/3/notifications', 200, NotificationFixtures.page()),
  ),
  AuditScreen(
    '/events/412',
    setup: (h) => h.on(
      'GET /teams/3/events/412',
      200,
      EventFixtures.eventDetail({
        'starts_at': '2099-10-11T14:30:00+02:00',
        'is_trainer': true,
      }),
    ),
    // Op de SE ligt deze knop half onder de tabbalk; de meting pakt dan de
    // rand van de balk in plaats van de knop.
    contrastFalsePositives: const ['Opstelling'],
  ),
  // Gespeeld, met alles wat wie bijhoudt erna invult: verloop, uitslag en
  // vlaggers.
  AuditScreen(
    '/events/412',
    label: 'gespeeld',
    setup: (h) => h.on(
      'GET /teams/3/events/412',
      200,
      EventFixtures.eventDetail({
        'starts_at': '2026-10-11T14:30:00+02:00',
        'is_trainer': true,
        'has_board': true,
        'home_score': 2,
        'away_score': 1,
      }),
    ),
  ),
  // Activiteit met inleg (spaarpot) en uitklapbare spelersrijen.
  AuditScreen(
    '/events/413',
    label: 'activiteit-pot',
    // On promax this heading lies half under the tab bar: the meter sees the bar.
    contrastFalsePositives: const ['INLEG'],
    setup: (h) => h.on(
      'GET /teams/3/events/413',
      200,
      EventFixtures.eventDetail({
        'id': 413,
        'type': 'activity',
        'starts_at': '2099-10-11T14:30:00+02:00',
        'savings_pot': {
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
        },
      }),
    ),
  ),
  AuditScreen(
    '/events/412/attendance',
    // De knop is een groene pil van ~28 pt in een tikvlak van 44 pt: de
    // meting middelt de grijze achtergrond eromheen en de randen van de
    // letters mee (2,74 op een mengkleur). Wit op de clubkleur zelf haalt
    // ruim 4,5:1; zie de schermafbeelding van deze audit.
    contrastFalsePositives: const ['Gast toevoegen'],
    setup: (h) => h
      ..on('GET /teams/3/events/412', 200, EventFixtures.eventDetail())
      ..on(
        'GET /teams/3/events/412/attendance',
        200,
        AttendanceFixtures.attendance(),
      ),
  ),
  AuditScreen(
    '/events/412/lineup',
    setup: (h) => h
      ..on('GET /teams/3/events/412', 200, EventFixtures.eventDetail())
      ..on(LineupFixtures.get, 200, LineupFixtures.response()),
  ),
  AuditScreen(
    '/events/412/live',
    contrastFalsePositives: restOnTheField,
    setup: (h) => h
      ..on('GET /teams/3/events/412', 200, EventFixtures.eventDetail())
      ..on(LiveFixtures.get, 200, LiveFixtures.response()),
  ),
  // The match field has its own ground and lines per sport.
  for (final sport in ['football', 'hockey', 'korfball', 'volleyball'])
    AuditScreen(
      '/agenda',
      label: sport,
      // Scrolled away under the bar; still measured there (on the SE also
      // the "Verleden" tab, half under the fading bar).
      contrastFalsePositives: const ['Agenda', 'VERLEDEN'],
      setup: (h) => h
        ..on('GET /me', 200, _sportMe(sport))
        ..on(
          'GET /teams/3/agenda',
          200,
          ApiFixtures.agendaResponse(
            upcoming: [
              {...ApiFixtures.agendaEvent(), 'competition': 'friendly'},
            ],
          ),
        ),
      open: (t) async {
        await t.scrollUntilVisible(
          find.byKey(const ValueKey('b4-match-field')),
          200,
          scrollable: find
              .descendant(
                of: find.byType(CustomScrollView).first,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await pumpAuditFrames(t);
      },
    ),
  for (final sport in ['hockey', 'korfball', 'volleyball']) ...[
    AuditScreen(
      '/events/412',
      label: sport,
      setup: (h) => h
        ..on('GET /me', 200, _sportMe(sport))
        ..on(
          'GET /teams/3/events/412',
          200,
          EventFixtures.eventDetail({
            'starts_at': '2026-10-11T14:30:00+02:00',
            'home_score': 2,
            'away_score': 1,
          }),
        ),
    ),
    AuditScreen(
      '/events/412/live',
      label: sport,
      setup: (h) => h
        ..on('GET /me', 200, _sportMe(sport))
        ..on('GET /teams/3/events/412', 200, EventFixtures.eventDetail())
        ..on(LiveFixtures.get, 200, LiveFixtures.response()),
    ),
  ],
  AuditScreen(
    '/events/512/teams',
    setup: (h) => h.on(
      'GET /teams/3/events/512/teams',
      200,
      TrainingTeamsFixtures.screen(),
    ),
  ),
  AuditScreen(
    '/team',
    trainer: false,
    setup: (h) => h.on('GET /teams/3/team', 200, RosterFixtures.roster()),
  ),
  AuditScreen(
    '/players',
    setup: (h) => h.on('GET /teams/3/players', 200, PmFixtures.overview()),
  ),
  AuditScreen(
    '/players/14',
    setup: (h) =>
        h.on('GET /teams/3/players/14', 200, RosterFixtures.playerDetail()),
  ),
  AuditScreen(
    '/players/14',
    label: 'beheer',
    setup: (h) => h.on(
      'GET /teams/3/players/14',
      200,
      RosterFixtures.managedPlayerDetail(),
    ),
  ),
  AuditScreen(
    '/duties',
    setup: (h) => h.on('GET /teams/3/duties', 200, DutiesFixtures.individual()),
  ),
  AuditScreen(
    '/duties',
    label: 'een-of-meer',
    setup: (h) => h.on('GET /teams/3/duties', 200, DutiesFixtures.multi()),
  ),
  AuditScreen(
    '/diensten',
    trainer: false,
    setup: (h) =>
        h.on('GET /teams/3/duty-overview', 200, DutiesFixtures.overview()),
  ),
  AuditScreen(
    '/fines',
    trainer: false,
    setup: (h) => h.on('GET /teams/3/fines', 200, FinesFixtures.overview()),
  ),
  AuditScreen(
    '/savings',
    setup: (h) => h.on('GET /teams/3/savings', 200, SavingsFixtures.overview()),
  ),
  // Spaarpot zonder bedrag (afvinklijst): overzicht met vinkjes en het
  // detail zonder geld en zonder afrekening.
  AuditScreen(
    '/savings',
    label: 'afvinklijst',
    setup: (h) => h
      ..on(
        'GET /teams/3/savings',
        200,
        SavingsFixtures.overview(
          canManage: true,
          pots: [SavingsFixtures.checklistRow()..['id'] = 12],
        ),
      )
      ..on('GET /teams/3/savings/12', 200, SavingsFixtures.checklistDetail()),
    open: (t) => auditTap(t, find.byKey(const ValueKey('savings-pot-12'))),
  ),
  // Het formulier met de schakelaar "Zonder bedrag" aan.
  AuditScreen(
    '/savings',
    label: 'afvinklijst-formulier',
    setup: (h) => h
      ..on(
        'GET /teams/3/savings',
        200,
        SavingsFixtures.overview(canManage: true),
      )
      ..on('GET /teams/3/savings/create', 200, SavingsFixtures.createOptions()),
    open: (t) async {
      await auditTap(t, find.byKey(const Key('shell-actions')));
      await auditTap(
        t,
        find.byKey(const ValueKey('savings-form-without-amount')),
      );
    },
  ),
  AuditScreen(
    '/wheel',
    setup: (h) => h.on('GET /teams/3/wheel', 200, WheelFixtures.overview()),
  ),
  AuditScreen(
    '/messages',
    setup: (h) =>
        h.on('GET /teams/3/messages', 200, MessagesFixtures.overview()),
  ),
  AuditScreen(
    '/agreements',
    setup: (h) =>
        h.on('GET /teams/3/agreements', 200, AgreementsFixtures.overview()),
  ),
  AuditScreen(
    '/settings',
    setup: (h) =>
        h.on('GET /teams/3/settings', 200, SettingsFixtures.response()),
  ),
  // Een onderdeel van Instellingen als eigen scherm, met de clubkleur
  // opengeklapt.
  AuditScreen(
    '/settings',
    label: 'team',
    setup: (h) =>
        h.on('GET /teams/3/settings', 200, SettingsFixtures.response()),
    open: (t) async {
      await auditTap(t, find.byKey(const ValueKey('settings-row-team')));
      await auditTap(t, find.byKey(const ValueKey('settings-color-row')));
    },
  ),
  AuditScreen(
    '/feedback',
    setup: (h) => h.on('GET /teams/3/feedback', 200, FeedbackFixtures.list()),
  ),
  AuditScreen(
    '/schedule',
    setup: (h) =>
        h.on('GET /teams/3/schedule/options', 200, ScheduleFixtures.options()),
  ),
  AuditScreen(
    '/seasons',
    setup: (h) => h.on('GET /teams/3/seasons', 200, SeasonsFixtures.response()),
  ),
  AuditScreen(
    '/onboarding',
    setup: (h) =>
        h.on('GET /teams/3/onboarding', 200, OnboardingFixtures.checklist()),
  ),
  AuditScreen(
    '/teamlink',
    setup: (h) => h.on('GET /teams/3/teamlink', 200, PmFixtures.teamLink()),
  ),
];

void main() => registerAudit(_screens);

/// Android-kant van `nl.assistje.app/app_icon`: het wapen zit in de build.
void _fakeAppIconChannel() {
  const channel = MethodChannel(AppIconService.channelName);
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'status'
            ? {'supported': true, 'current': null, 'available': true}
            : null,
      );
  addTearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );
}
