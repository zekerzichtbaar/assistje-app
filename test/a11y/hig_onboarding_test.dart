// HIG-audit van de onboarding met Daan: inloggen met een code, aanmelden
// (stap 1, "Andere sport", "jij", trainingen, het codescherm), meedoen via de
// teamlink ("Tik je naam aan", de e-mailstap en de code-stap), "Aan de slag" met de bronvraag, en de eenmalige Daan-tips in
// de agenda, de boetepot en de opstelling. Zelfde controles als
// hig_audit_test.dart (SE en Pro Max, 1× en AX5, licht; donker op 1×).
// Getagd `a11y`: de contrastmeting leest pixels en klopt alleen met de
// macOS-rasterisatie; zie README → "CI".
@Tags(['a11y'])
library;

import 'dart:async';

import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/features/agenda/application/rsvp_tip.dart';
import 'package:assistje/features/join/application/pending_join.dart';
import 'package:assistje/features/join/data/models/join_models.dart';
import 'package:assistje/features/onboarding/application/screen_tips.dart';
import 'package:assistje/features/signup/application/pending_signup.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/event/event_fixtures.dart';
import '../features/fines/fines_fixtures.dart';
import '../features/join/join_fixtures.dart';
import '../features/lineup/lineup_fixtures.dart';
import '../features/onboarding/onboarding_fixtures.dart';
import '../features/signup/signup_fixtures.dart';
import '../helpers/api_fixtures.dart';
import '../helpers/fake_http_adapter.dart';
import 'hig_harness.dart';

/// Gebruiker 7 (die van `ApiFixtures.meResponse`), team 3.
const _user = 7;
const _team = 3;

Finder _key(String key) => find.byKey(ValueKey(key));

/// Tikt [keys] na elkaar aan; ontbreekt er een, dan stopt het openen zonder
/// fout (een exception in `open` laat het harnas hangen). De
/// schermafbeelding laat dan zien wat er wel staat.
Future<void> _tapAll(WidgetTester tester, List<String> keys) async {
  for (final key in keys) {
    if (_key(key).evaluate().isEmpty) {
      debugPrint('HIG-audit: key "$key" niet gevonden');
      return;
    }
    await auditTap(tester, _key(key));
  }
}

/// Scrollt [key] net in beeld, onderaan het scherm, zoals je er als
/// trainer langs komt (de bronvraag staat onderaan "Aan de slag").
Future<void> Function(WidgetTester) _scrollTo(String key) => (tester) async {
  if (_key(key).evaluate().isEmpty) {
    debugPrint('HIG-audit: key "$key" niet gevonden');
    return;
  }
  unawaited(Scrollable.ensureVisible(tester.element(_key(key)), alignment: 1));
  await pumpAuditFrames(tester);
};

/// De wachttijd voor "Stuur opnieuw" voorbij: de link is dan tikbaar (dat
/// tikvlak telt), en de tekst verandert niet meer tussen licht en donker.
Future<void> _codeReady(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump(const Duration(seconds: 31));
  await pumpAuditFrames(tester);
}

// ── Aanmelden ─────────────────────────────────────────────────────────────

void _signup(FakeHttpAdapter h) => h
  ..on('GET /signup', 200, SignupFixtures.options())
  ..on('GET /signup/clubs', 200, SignupFixtures.clubs())
  ..on('GET /signup/existing', 200, SignupFixtures.existing(found: false));

/// Stap 1 helemaal in beeld: voetbal, club 412 gekozen, het teamveld eronder.
Future<void> _clubChosen(WidgetTester tester) async {
  await _tapAll(tester, ['signup-sport-football']);
  final search = find.byKey(const Key('signup-club-search'));
  if (search.evaluate().isEmpty) {
    debugPrint('HIG-audit: zoekveld niet gevonden');
    return;
  }
  await tester.enterText(search, 'vogel');
  await pumpAuditFrames(tester);
  await _tapAll(tester, ['signup-club-412']);
  final team = find.byKey(const Key('signup-designation'));
  if (team.evaluate().isNotEmpty) {
    await tester.enterText(team, '3');
    await pumpAuditFrames(tester);
  }
  // Het toetsenbord dicht: de audit gaat over het scherm, niet over de
  // focusring.
  FocusManager.instance.primaryFocus?.unfocus();
  // Met grote tekst past de stap niet: vanaf de sportchips. Midden in de kaart
  // meet de audit van een half weggescrolde knop alleen het zichtbare stukje.
  final sport = find.byKey(const ValueKey('signup-sport-football'));
  if (sport.evaluate().isNotEmpty) await tester.ensureVisible(sport);
  await pumpAuditFrames(tester);
  // Nothing half under the fade at the top: its contrast says nothing.
  final hint = find.text('Zo zien je spelers het team straks.');
  if (hint.evaluate().isNotEmpty && tester.getTopLeft(hint).dy < 90) {
    await Scrollable.ensureVisible(tester.element(hint), alignment: 0.1);
  }
  await pumpAuditFrames(tester);
}

/// Het toetsenbord dicht: de audit gaat over het scherm, niet over de
/// focusring van het veld dat bij een stap vanzelf focus krijgt.
Future<void> _keyboardDown(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await pumpAuditFrames(tester);
}

/// Vanuit een ingevulde stap 1 door naar stap 2, "jij".
Future<void> _you(WidgetTester tester) async {
  await _clubChosen(tester);
  await _tapAll(tester, ['signup-next']);
  await _keyboardDown(tester);
}

/// Stap 2 ingevuld (naam, adres, beide vinkjes) en door naar de trainingen.
Future<void> _trainings(WidgetTester tester) async {
  await _you(tester);
  for (final (key, text) in [
    ('signup-name', 'Sanne Proef'),
    ('signup-email', 'trainer@example.com'),
  ]) {
    final field = find.byKey(Key(key));
    if (field.evaluate().isEmpty) {
      debugPrint('HIG-audit: veld "$key" niet gevonden');
      return;
    }
    await tester.enterText(field, text);
    await pumpAuditFrames(tester);
  }
  await _keyboardDown(tester);
  await _tapAll(tester, ['signup-consent', 'signup-terms', 'signup-next']);
  await _keyboardDown(tester);
}

Map<String, Object> _pendingSignup() => {
  PendingSignupNotifier.storageKey: PendingSignup(
    email: 'trainer@example.com',
    teamName: 'Valleivogels 3',
    teamSlug: 'valleivogels-3',
    already: false,
    savedAt: DateTime.now().toUtc(),
  ).encode(),
};

// ── Meedoen ───────────────────────────────────────────────────────────────

void _join(FakeHttpAdapter h) =>
    h.on('GET ${JoinFixtures.joinPath}', 200, JoinFixtures.link());

Map<String, Object> _pendingJoin() => {
  PendingJoinNotifier.storageKey: PendingJoin(
    token: JoinFixtures.token,
    email: 'speler@example.com',
    teamId: _team,
    teamName: 'Vogels 3',
    role: JoinRole.player,
    playerId: 12,
    name: null,
    savedAt: DateTime.now().toUtc(),
  ).encode(),
};

// ── Daan-tips ─────────────────────────────────────────────────────────────

Map<String, Object> Function() _tipPending(ScreenTip tip) =>
    () => {ScreenTipStore.pendingKey(tip, _user, _team): true};

final _screens = <AuditScreen>[
  // Inloggen, stap 1: de gele knop, de witte teamlinkknop en de link.
  const AuditScreen(AppRoutes.login, signedIn: false),
  // Inloggen, stap 2: de code uit de mail, met "Open je mail".
  const AuditScreen(
    '${AppRoutes.loginCode}?email=trainer@example.com',
    signedIn: false,
    open: _codeReady,
  ),
  // Aanmelden, stap 1: eerst alleen de sportchips.
  const AuditScreen(
    AppRoutes.signup,
    signedIn: false,
    label: 'sport',
    setup: _signup,
  ),
  // Stap 1 met club en team ingevuld.
  const AuditScreen(
    AppRoutes.signup,
    signedIn: false,
    label: 'club-team',
    setup: _signup,
    open: _clubChosen,
  ),
  // Stap 2, "jij": naam, e-mail en de twee vinkjes.
  const AuditScreen(
    AppRoutes.signup,
    signedIn: false,
    label: 'jij',
    setup: _signup,
    open: _you,
  ),
  // Stap 3: de trainingen.
  const AuditScreen(
    AppRoutes.signup,
    signedIn: false,
    label: 'trainingen',
    setup: _signup,
    open: _trainings,
  ),
  // "Andere sport": de aanvraag met vier velden.
  AuditScreen(
    AppRoutes.signup,
    signedIn: false,
    label: 'andere-sport',
    setup: _signup,
    open: (t) async {
      await _tapAll(t, ['signup-sport-other']);
      FocusManager.instance.primaryFocus?.unfocus();
      await pumpAuditFrames(t);
    },
  ),
  // Het codescherm na aanmelden (lopende aanmelding op het toestel).
  const AuditScreen(
    AppRoutes.signupCode,
    signedIn: false,
    prefs: _pendingSignup,
    open: _codeReady,
  ),
  // Je teamlink plakken, met de melding als er geen link in zit.
  AuditScreen(
    AppRoutes.pasteLink,
    signedIn: false,
    open: (t) async {
      final field = find.byKey(const Key('paste-link'));
      if (field.evaluate().isEmpty) {
        debugPrint('HIG-audit: plakveld niet gevonden');
        return;
      }
      await t.enterText(field, 'Zaterdag om tien uur');
      await pumpAuditFrames(t);
      await _tapAll(t, ['paste-link-submit']);
      await _keyboardDown(t);
    },
  ),
  // Meedoen: "Tik je naam aan".
  AuditScreen(
    AppRoutes.joinLink(JoinFixtures.token),
    signedIn: false,
    label: 'naam',
    setup: _join,
  ),
  // Meedoen: de e-mailstap, na "Tik je naam aan" en "… klopt dat?".
  AuditScreen(
    AppRoutes.joinLink(JoinFixtures.token),
    signedIn: false,
    label: 'email',
    setup: _join,
    open: (t) async {
      await _tapAll(t, ['join-player-12', 'join-claim-yes']);
      await _keyboardDown(t);
    },
  ),
  // A parent for a second child: the name step, and "you are in already".
  AuditScreen(
    AppRoutes.joinLink(JoinFixtures.token),
    signedIn: false,
    label: 'naam-kind',
    setup: _join,
    open: (t) async {
      await _tapAll(t, ['join-not-listed']);
      await _keyboardDown(t);
    },
  ),
  AuditScreen(
    AppRoutes.joinLink(JoinFixtures.token),
    signedIn: false,
    label: 'al-lid',
    setup: (h) => h.on(
      'GET ${JoinFixtures.joinPath}',
      200,
      JoinFixtures.link(alreadyMember: true, memberName: 'Sam'),
    ),
  ),
  // Meedoen met een bekend adres: de code-stap.
  AuditScreen(
    AppRoutes.joinLink(JoinFixtures.token),
    signedIn: false,
    label: 'code',
    setup: _join,
    prefs: _pendingJoin,
    open: _codeReady,
  ),
  // "Aan de slag" met "Hoe ken je Assistje?" in beeld.
  AuditScreen(
    AppRoutes.onboarding,
    label: 'bronvraag',
    // Weggescrold onder de vervaagde balk bovenin (bewust onleesbaar, zie
    // de schermafbeelding): de meting pakt de vervaging als tekstkleur. In
    // beeld halen ze ruim 4,5:1 (de gewone `/onboarding`-audit).
    contrastFalsePositives: [
      'Welkom bij',
      'Vogels 3',
      'Zet de wedstrijden erin',
      'Nog 1 stap tot jullie eerste wedstrijd met de opkomst erbij.',
    ],
    setup: (h) =>
        h.on('GET /teams/3/onboarding', 200, OnboardingFixtures.checklist()),
    open: _scrollTo('onboarding-source'),
  ),
  // De agenda-tip bij de eerste activiteit zonder reactie (speler).
  AuditScreen(
    '/agenda',
    trainer: false,
    label: 'daan-tip',
    prefs: () => {RsvpTipStore.pendingKey(_user, _team): true},
    setup: (h) => h.on(
      'GET /teams/3/agenda',
      200,
      ApiFixtures.agendaResponse(upcoming: [ApiFixtures.agendaEvent()]),
    ),
  ),
  // De tip bij het eerste bezoek aan de boetepot.
  AuditScreen(
    '/fines',
    label: 'daan-tip',
    prefs: _tipPending(ScreenTip.fines),
    setup: (h) =>
        h.on('GET /teams/3/fines', 200, FinesFixtures.treasurerOverview()),
  ),
  // De tip bij het eerste bezoek aan de opstelling.
  AuditScreen(
    '/events/412/lineup',
    label: 'daan-tip',
    prefs: _tipPending(ScreenTip.lineup),
    setup: (h) => h
      ..on('GET /teams/3/events/412', 200, EventFixtures.eventDetail())
      ..on(LineupFixtures.get, 200, LineupFixtures.response()),
  ),
];

void main() => registerAudit(_screens);
