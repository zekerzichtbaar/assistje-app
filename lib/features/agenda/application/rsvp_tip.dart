import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/session/models/team_membership.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/theme/theme_providers.dart';
import '../data/models/agenda_models.dart';

/// De eenmalige Daan-tip in de agenda voor een speler die net lid werd: bij
/// de eerste activiteit waarop hij nog niet reageerde legt Daan uit dat je
/// daar je aanwezigheid doorgeeft. Per gebruiker en team, lokaal op dit
/// toestel. Vervangt de oude speler-intro (`/welkom-speler`).
///
/// Een geslaagde join (teamlink, bevestigmail of uitnodiging) zet hem op
/// "moet nog" ([markJoined]); wegtikken of een eerste reactie zet hem op
/// "gezien" ([markSeen]). Een gewone login zet niets, dus een bestaande
/// speler krijgt hem nooit. De sleutels zijn die van de oude speler-intro:
/// wie die al zag, krijgt de tip niet opnieuw.
class RsvpTipStore {
  RsvpTipStore(this._prefs);

  final SharedPreferences _prefs;

  /// Ook in het geheugen: lukt opslaan niet, dan blijft de tip deze sessie
  /// toch weg.
  final Set<String> _seenThisSession = {};

  static String pendingKey(int userId, int teamId) =>
      'onboarding.player_intro_pending.$userId.$teamId';

  static String seenKey(int userId, int teamId) =>
      'onboarding.player_intro_seen.$userId.$teamId';

  /// Alleen spelers van een echt team: een trainer heeft "Aan de slag", een
  /// toeschouwer meldt zich niet aan of af.
  static bool appliesTo(TeamMembership membership) =>
      membership.role == TeamRole.player && !membership.team.isDemo;

  bool isSeen(int userId, int teamId) =>
      _seenThisSession.contains(seenKey(userId, teamId)) ||
      (_prefs.getBool(seenKey(userId, teamId)) ?? false);

  bool isPending(int userId, int teamId) =>
      _prefs.getBool(pendingKey(userId, teamId)) ?? false;

  /// Na een geslaagde join van [membership].
  Future<void> markJoined(int userId, TeamMembership membership) async {
    final teamId = membership.team.id;
    if (!appliesTo(membership) || isSeen(userId, teamId)) return;
    await _prefs.setBool(pendingKey(userId, teamId), true);
  }

  Future<void> markSeen(int userId, int teamId) async {
    _seenThisSession.add(seenKey(userId, teamId));
    await _prefs.setBool(seenKey(userId, teamId), true);
    await _prefs.remove(pendingKey(userId, teamId));
  }

  bool shouldShow(int userId, TeamMembership membership) =>
      appliesTo(membership) &&
      isPending(userId, membership.team.id) &&
      !isSeen(userId, membership.team.id);
}

final rsvpTipStoreProvider = Provider<RsvpTipStore>(
  (ref) => RsvpTipStore(ref.watch(sharedPreferencesProvider)),
);

/// Na een reactie (in de agenda of op het eventscherm) of een tik op de tip:
/// de tip van het huidige team is klaar en komt niet terug. Doet niets als
/// hij er niet (meer) was; een fout bij opslaan is niet erg (deze sessie
/// blijft hij weg).
Future<void> markRsvpTipSeen(WidgetRef ref) async {
  final user = ref.read(meProvider).value?.user;
  final membership = ref.read(currentMembershipProvider);
  if (user == null || membership == null) return;
  final store = ref.read(rsvpTipStoreProvider);
  if (!store.shouldShow(user.id, membership)) return;
  try {
    await store.markSeen(user.id, membership.team.id);
  } on Object {
    // Zie hierboven.
  }
}

/// De activiteit waar de tip bij hoort: de eerste in [events] (in volgorde
/// van de agenda) waarop je nog kunt reageren en dat nog niet deed. Niet bij
/// een afgelaste, al begonnen of live activiteit, en niet als je door een
/// blessure of vakantie al afgemeld staat.
AgendaEvent? rsvpTipEvent(
  Iterable<AgendaEvent> events, {
  required bool canRsvpFallback,
  required bool meInjured,
  DateTime? now,
}) {
  final clock = now ?? DateTime.now();
  for (final event in events) {
    final status = event.myStatus;
    final open = status == null || status == AttendanceStatus.pending;
    final canRsvp = event.canRsvp ?? canRsvpFallback;
    final injuredOut = meInjured && event.type != EventType.activity;
    if (open &&
        canRsvp &&
        !event.isCancelled &&
        !event.isLive &&
        !event.inVacation &&
        !injuredOut &&
        event.startsAt.toLocal().isAfter(clock) &&
        event.rsvpStatuses.any((s) => s != AttendanceStatus.pending)) {
      return event;
    }
  }
  return null;
}
