// HIG-audit van de sheets en bevestigingsdialogen (groep B: boetes, spaarpot,
// berichten, spelersbeheer, profiel, seizoenen, instellingen, stats,
// teamlink, feedback, ranking). Zelfde controles als hig_audit_test.dart.
// Getagd `a11y`: de contrastmeting leest pixels en klopt alleen met de
// macOS-rasterisatie (op Linux meet hij randpixels van glyphs). CI draait
// deze suite daarom in de macOS-job `a11y`; zie README → "CI".
@Tags(['a11y'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/feedback/feedback_fixtures.dart';
import '../features/fines/fines_fixtures.dart';
import '../features/hall_of_fame/hall_of_fame_fixtures.dart';
import '../features/live/live_fixtures.dart';
import '../features/messages/messages_fixtures.dart';
import '../features/player_management/pm_fixtures.dart';
import '../features/profile/profile_fixtures.dart';
import '../features/savings/savings_fixtures.dart';
import '../features/seasons/seasons_fixtures.dart';
import '../features/settings/settings_fixtures.dart';
import '../features/stats/stats_fixtures.dart';
import '../helpers/api_fixtures.dart';
import '../helpers/fake_http_adapter.dart';
import 'hig_harness.dart';

/// Tikt [keys] na elkaar aan. Ontbreekt een key, dan stopt het openen
/// zonder fout (een exception in `open` laat het harnas hangen omdat
/// `FlutterError.onError` dan niet hersteld wordt); de schermafbeelding laat
/// dan zien dat de sheet niet open is.
Future<void> Function(WidgetTester) _taps(List<String> keys) => (t) async {
  for (final key in keys) {
    final finder = find.byKey(ValueKey(key));
    // Lange lijsten bouwen lui: scroll de bovenste lijst tot de key er is.
    for (var i = 0; i < 30 && finder.evaluate().isEmpty; i++) {
      final lists = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      if (lists.hitTestable().evaluate().isEmpty) break;
      await t.drag(lists.hitTestable().last, const Offset(0, -300));
      await pumpAuditFrames(t);
    }
    if (finder.evaluate().isEmpty) {
      debugPrint('HIG-audit: key "$key" niet gevonden');
      return;
    }
    await auditTap(t, finder);
  }
};

void _fines(FakeHttpAdapter h) => h
  ..on('GET /teams/3/fines', 200, FinesFixtures.treasurerOverview())
  ..on(
    'GET /teams/3/fines/players/17',
    200,
    FinesFixtures.player(canManage: true),
  );

final _sheets = <AuditScreen>[
  // Boetes (penningmeester).
  AuditScreen(
    '/fines',
    label: 'boete-geven',
    // Meting pakt de rand van het veld eronder (wit vakje met lijn); de
    // labeltekst zelf (ink op wit) haalt ruim 4,5:1.
    contrastFalsePositives: ['Bedrag (€)', 'Omschrijving (optioneel)'],
    setup: _fines,
    open: _taps(['fines-give']),
  ),
  AuditScreen(
    '/fines',
    label: 'beheer',
    setup: _fines,
    open: _taps(['shell-actions']),
  ),
  AuditScreen(
    '/fines',
    label: 'boetetypes',
    // Meting pakt de rand van het bedragveld; de tekst (ink op wit) haalt > 9:1.
    contrastFalsePositives: ['2,50', '1,00'],
    setup: _fines,
    open: _taps(['shell-actions', 'fines-manage-types']),
  ),
  AuditScreen(
    '/fines',
    label: 'periode-hernoemen',
    setup: _fines,
    open: _taps(['shell-actions', 'fines-manage-rename']),
  ),
  AuditScreen(
    '/fines',
    label: 'boetetype-nieuw',
    setup: _fines,
    open: _taps(['shell-actions', 'fines-manage-types', 'fine-types-add']),
  ),
  AuditScreen(
    '/fines',
    label: 'pot-regel',
    setup: _fines,
    open: _taps(['fines-add-pot']),
  ),
  AuditScreen(
    '/fines',
    label: 'persoon',
    setup: _fines,
    open: _taps(['fines-row-p17']),
  ),
  AuditScreen(
    '/fines',
    label: 'boete-bewerken',
    setup: _fines,
    open: _taps(['fines-row-p17', 'fine-501']),
  ),
  // Afsluiten zit achter het tandwiel: het naamvenster met het voorstel.
  AuditScreen(
    '/fines',
    label: 'periode-afsluiten',
    setup: _fines,
    open: _taps(['fines-manage', 'fines-manage-new-period']),
  ),
  // Spaarpot.
  AuditScreen(
    '/savings',
    label: 'afrekenen',
    setup: (h) => h
      ..on(
        'GET /teams/3/savings',
        200,
        SavingsFixtures.overview(pots: [SavingsFixtures.pot7()]),
      )
      ..on('GET /teams/3/savings/7', 200, SavingsFixtures.oneOffDetail()),
    open: _taps(['savings-pot-7', 'savings-settle-open']),
  ),
  AuditScreen(
    '/savings',
    label: 'herinneren-dialoog',
    setup: (h) => h
      ..on(
        'GET /teams/3/savings',
        200,
        SavingsFixtures.overview(pots: [SavingsFixtures.pot7()]),
      )
      ..on('GET /teams/3/savings/7', 200, SavingsFixtures.oneOffDetail()),
    open: _taps(['savings-pot-7', 'savings-remind']),
  ),
  // Berichten.
  AuditScreen(
    '/messages',
    label: 'opstellen',
    // Met toeschouwers, zodat de schakelaar "Ook naar toeschouwers" meedoet.
    setup: (h) => h.on(
      'GET /teams/3/messages',
      200,
      MessagesFixtures.overview(spectators: 3),
    ),
    open: _taps(['messages-compose']),
  ),
  AuditScreen(
    '/messages',
    label: 'sjabloon',
    setup: (h) =>
        h.on('GET /teams/3/messages', 200, MessagesFixtures.overview()),
    open: _taps(['messages-setting-birthday']),
  ),
  // Spelersbeheer.
  AuditScreen(
    '/players',
    label: 'toevoegen',
    setup: (h) => h.on('GET /teams/3/players', 200, PmFixtures.overview()),
    open: _taps(['shell-actions', 'pm-add']),
  ),
  AuditScreen(
    '/players',
    label: 'beheren',
    setup: (h) => h.on('GET /teams/3/players', 200, PmFixtures.overview()),
    open: _taps(['pm-player-12']),
  ),
  AuditScreen(
    '/players',
    label: 'uitgenodigd',
    setup: (h) => h.on(
      'GET /teams/3/players',
      200,
      PmFixtures.overview(
        players: [
          PmFixtures.kees(inviteStatus: 'pending', email: 'kees@example.com'),
        ],
        trainers: [
          PmFixtures.tom(),
          PmFixtures.anja()..['invite_status'] = 'pending',
        ],
      ),
    ),
    open: _taps(['pm-player-13']),
  ),
  AuditScreen(
    '/players',
    label: 'trainer-uitgenodigd',
    setup: (h) => h.on(
      'GET /teams/3/players',
      200,
      PmFixtures.overview(
        trainers: [
          PmFixtures.tom(),
          PmFixtures.anja()..['invite_status'] = 'pending',
        ],
      ),
    ),
  ),
  AuditScreen(
    '/players',
    label: 'bewerken',
    // Meting pakt de rand van het veld eronder; de tekst (inkSoft op wit)
    // haalt > 9:1.
    contrastFalsePositives: [
      'Geboortedatum',
      'Naam',
      'E-mail',
      'Rugnummer',
      'Positie',
    ],
    setup: (h) => h.on('GET /teams/3/players', 200, PmFixtures.overview()),
    open: _taps(['pm-player-12', 'pm-manage-edit']),
  ),
  // Profiel.
  AuditScreen(
    '/profile',
    trainer: false,
    label: 'foto',
    setup: (h) => h.on('GET /teams/3/profile', 200, ProfileFixtures.profile()),
    open: _taps(['profile-avatar-sticker']),
  ),
  AuditScreen(
    '/profile',
    trainer: false,
    label: 'speler-aanmaken',
    setup: (h) => h.on(
      'GET /teams/3/profile',
      200,
      ProfileFixtures.profile(withPlayer: false),
    ),
    open: _taps(['profile-player-activate']),
  ),
  AuditScreen(
    '/profile',
    trainer: false,
    label: 'account-verwijderen',
    // De dagpil, het rugnummer, de meldingenrijen en de weergavesegmenten zijn voor de
    // meting onder de vervaging bovenin gescrold (de segmenten liggen er
    // half onder: crème op crème meet 1,00); in rust staan ze vrij.
    contrastFalsePositives: [
      'do',
      'Rugnummer',
      'CM',
      'ma',
      'di',
      'wo',
      'vr',
      'za',
      'zo',
      'Vaste afwezigheid',
      'Trainingen op deze dagen staan vanzelf op afwezig. '
          'Kun je een keer wél, tik dat dan aan bij die training.',
      'MELDINGEN',
      // Since Uitloggen became a red button (a taller row) this group header
      // also sits under the fading top bar after scrolling.
      'WEERGAVE',
      'Systeem volgt je toestel: licht overdag, donker als je telefoon dat is.',
      'LICHT',
      'DONKER',
      'SYSTEEM',
      // Since the shirt number row these also sit under the fading top bar
      // (y 55-98) on the SE; the same red button is measured on /players.
      'SPELER',
      'Je speelt mee',
      'Verwijderen',
      '8',
      'Wijzigen',
    ],
    setup: (h) => h.on('GET /teams/3/profile', 200, ProfileFixtures.profile()),
    open: _taps(['profile-delete-open']),
  ),
  // Seizoenen.
  AuditScreen(
    '/seasons',
    label: 'seizoen',
    setup: (h) => h.on('GET /teams/3/seasons', 200, SeasonsFixtures.response()),
    open: _taps(['seasons-edit']),
  ),
  AuditScreen(
    '/seasons',
    label: 'periode',
    setup: (h) => h.on(
      'GET /teams/3/seasons',
      200,
      SeasonsFixtures.response(SeasonsFixtures.data(mode: 'dates')),
    ),
    open: _taps(['seasons-period-add']),
  ),
  AuditScreen(
    '/seasons',
    label: 'afsluiten-dialoog',
    setup: (h) => h.on('GET /teams/3/seasons', 200, SeasonsFixtures.response()),
    open: _taps(['seasons-close']),
  ),
  // Instellingen.
  // Deadlines: dagen vooraf bij de wedstrijd, wekelijks bij de training.
  AuditScreen(
    '/settings',
    label: 'deadlines',
    setup: (h) => h.on(
      'GET /teams/3/settings',
      200,
      SettingsFixtures.response(
        SettingsFixtures.settings(
          rsvp: {
            'match': {'mode': 'days', 'days': 2, 'time': '18:00'},
            'training': {'mode': 'weekly', 'weekday': 1, 'time': '20:00'},
          },
        ),
      ),
    ),
    open: (t) async {
      await auditTap(t, find.byKey(const ValueKey('settings-row-rsvp')));
      // Meet vanaf de bovenkant, anders ligt er tekst onder de vervagende
      // kop.
      await t.drag(
        find.byKey(const ValueKey('settings-rsvp-match')),
        const Offset(0, 600),
      );
      await pumpAuditFrames(t);
    },
  ),
  AuditScreen(
    '/settings',
    label: 'dienst',
    setup: (h) =>
        h.on('GET /teams/3/settings', 200, SettingsFixtures.response()),
    open: _taps(['settings-row-types', 'shell-actions', 'settings-duty-add']),
  ),
  AuditScreen(
    '/settings',
    label: 'dienst bij wedstrijd',
    // Bestaand type met scope `match`: ook "Alleen uitwedstrijden" en de beurt.
    setup: (h) =>
        h.on('GET /teams/3/settings', 200, SettingsFixtures.response()),
    open: _taps(['settings-row-types', 'settings-duty-12']),
  ),
  // Stats en ranking.
  AuditScreen(
    '/stats',
    label: 'seizoen',
    setup: (h) => h.on('GET /teams/3/stats', 200, StatsFixtures.response()),
    open: _taps(['stats-season-picker']),
  ),
  AuditScreen(
    '/hall-of-fame',
    label: 'seizoen',
    setup: (h) => h.on('GET /teams/3/hall-of-fame', 200, {
      'data': HallOfFameFixtures.rich(),
    }),
    open: _taps(['hof-season-picker']),
  ),
  // Teamlink.
  AuditScreen(
    '/teamlink',
    label: 'qr',
    setup: (h) => h.on('GET /teams/3/teamlink', 200, PmFixtures.teamLink()),
    open: _taps(['tl-show-qr']),
  ),
  // Feedback.
  AuditScreen(
    '/feedback',
    label: 'nieuw',
    setup: (h) => h.on('GET /teams/3/feedback', 200, FeedbackFixtures.list()),
    open: _taps(['feedback-create']),
  ),
  // Live: een afgelopen wedstrijd heropenen vraagt eerst (met de boetepot aan,
  // dus met de zin over de uitslagboetes).
  AuditScreen(
    '/events/412/live',
    label: 'heropenen',
    setup: (h) => h
      ..on(
        'GET /me',
        200,
        ApiFixtures.meResponse(
          teams: [LiveFixtures.membership(manager: true, fines: true)],
        ),
      )
      ..on(
        LiveFixtures.get,
        200,
        LiveFixtures.response(canManage: true, live: LiveFixtures.ended()),
      ),
    open: _taps(['shell-actions', 'live-reopen']),
  ),
];

void main() => registerAudit(_sheets);
