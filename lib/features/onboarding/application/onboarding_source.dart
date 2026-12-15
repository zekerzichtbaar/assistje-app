import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/attribution/install_referrer.dart';
import '../../../core/session/models/team_membership.dart';
import '../../../core/theme/theme_providers.dart';
import '../data/onboarding_repository.dart';

/// "Hoe ken je Assistje?": Daan vraagt het één keer op "Aan de slag" (de
/// vraag zit niet meer in de aanmelding), en het antwoord gaat als herkomst
/// van het team naar vogels3 (`POST onboarding/attribution`).
///
/// Per gebruiker en team lokaal onthouden, zoals [OnboardingLandingStore]:
/// gekozen of overgeslagen, de vraag komt niet terug. Ook niet als de server
/// daarna faalt: we blijven niet zeuren. Alleen bij een netwerkfout bewaren
/// we de keuze, en die gaat bij het volgende bezoek stil alsnog mee.
///
/// Niet gevraagd als de winkellink (Play Install Referrer) al een bron had:
/// die ging bij het aanmelden al mee, en de server houdt de eerste.
class OnboardingSource {
  OnboardingSource(this._prefs, this._repository, this._referrer);

  final SharedPreferences _prefs;
  final OnboardingRepository _repository;
  final InstallReferrer? Function() _referrer;

  /// Ook in het geheugen: lukt opslaan niet, dan komt de vraag deze sessie
  /// toch niet terug.
  final Set<String> _askedThisSession = {};

  static String askedKey(int userId, int teamId) =>
      'onboarding.source_asked.$userId.$teamId';

  static String pendingKey(int userId, int teamId) =>
      'onboarding.source_pending.$userId.$teamId';

  bool isAsked(int userId, int teamId) =>
      _askedThisSession.contains(askedKey(userId, teamId)) ||
      (_prefs.getBool(askedKey(userId, teamId)) ?? false);

  /// Moet Daan het [membership] nog vragen? Alleen een trainer van een echt
  /// (geen demo-)team, als de winkellink het niet al vertelde.
  bool shouldAsk(int userId, TeamMembership membership) =>
      membership.isTrainer &&
      !membership.team.isDemo &&
      !(_referrer()?.hasSource ?? false) &&
      !isAsked(userId, membership.team.id);

  /// Overgeslagen: niet meer vragen, niets versturen.
  Future<void> skip(int userId, int teamId) => _markAsked(userId, teamId);

  /// Gekozen: niet meer vragen en de bron versturen (met wat de winkellink
  /// verder nog meegaf). Nooit een fout naar buiten: dit is een gunst van de
  /// trainer, geen taak.
  Future<void> answer(int userId, int teamId, SignupSource source) async {
    final attribution = {...?_referrer()?.attribution, ...source.attribution};
    await _markAsked(userId, teamId);
    try {
      await _prefs.setString(
        pendingKey(userId, teamId),
        jsonEncode(attribution),
      );
    } on Object {
      // Niet kunnen bewaren: dan alleen deze ene poging.
    }
    await _send(userId, teamId, attribution);
  }

  /// Een keuze die eerder door een netwerkfout bleef hangen, stil alsnog
  /// versturen.
  Future<void> sendPending(int userId, int teamId) async {
    final raw = _prefs.getString(pendingKey(userId, teamId));
    if (raw == null) return;
    Map<String, String>? attribution;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        attribution = {
          for (final entry in decoded.entries)
            if (entry.value is String) '${entry.key}': entry.value as String,
        };
      }
    } on FormatException {
      attribution = null;
    }
    if (attribution == null || attribution.isEmpty) {
      await _clearPending(userId, teamId);
      return;
    }
    await _send(userId, teamId, attribution);
  }

  Future<void> _send(
    int userId,
    int teamId,
    Map<String, String> attribution,
  ) async {
    try {
      await _repository.recordAttribution(teamId, attribution);
    } on NetworkException {
      return; // Blijft bewaard: volgende keer stil opnieuw.
    } on Object {
      // Geweigerd of een serverfout: niet blijven proberen.
    }
    await _clearPending(userId, teamId);
  }

  Future<void> _markAsked(int userId, int teamId) async {
    _askedThisSession.add(askedKey(userId, teamId));
    try {
      await _prefs.setBool(askedKey(userId, teamId), true);
    } on Object {
      // Zie [_askedThisSession].
    }
  }

  Future<void> _clearPending(int userId, int teamId) async {
    try {
      await _prefs.remove(pendingKey(userId, teamId));
    } on Object {
      // Hooguit nog één stille poging bij het volgende bezoek.
    }
  }
}

final onboardingSourceProvider = Provider<OnboardingSource>(
  (ref) => OnboardingSource(
    ref.watch(sharedPreferencesProvider),
    ref.watch(onboardingRepositoryProvider),
    () => ref.read(installReferrerProvider).value,
  ),
);
