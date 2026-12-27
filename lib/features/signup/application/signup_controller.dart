import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/attribution/install_referrer.dart';
import '../../../core/auth/auth_repository.dart';
import '../../../core/session/session_providers.dart';
import '../data/models/signup_models.dart';
import '../data/signup_repository.dart';

/// De drie stappen van de aanmeldflow: (1) sport, club en team op één
/// kaart, (2) wie je bent en (3) de trainingen. Kwam de sport uit de link,
/// dan vallen alleen de sportchips weg; het programma koppelen gebeurt
/// later op "Aan de slag".
enum SignupStep { team, you, trainings }

/// De stappen in volgorde; altijd alle drie.
const List<SignupStep> signupSteps = SignupStep.values;

/// Op welke stap een veldfout van de server (`422`) hoort; `null` = geen.
SignupStep? signupStepOf(String field) {
  if (const {
    'sport',
    'club_id',
    'club_name',
    'logo',
    'designation',
    'duplicate',
  }.contains(field)) {
    return SignupStep.team;
  }
  if (field == 'name' || field == 'email') return SignupStep.you;
  if (field.startsWith('trainings')) return SignupStep.trainings;
  return null;
}

/// `GET /signup[?sport=]`, per sport uit de link. Geen automatische retry:
/// het scherm toont de fout met "opnieuw".
final signupOptionsProvider = FutureProvider.autoDispose
    .family<SignupOptions, String?>(
      (ref, sport) =>
          ref.watch(signupRepositoryProvider).fetchOptions(sport: sport),
      retry: (retryCount, error) => null,
    );

/// De acties van het aanmeldscherm. Fouten (`ApiException`) gaan door naar
/// het scherm, behalve bij [findExisting] (een vriendelijkheid: de server
/// vangt een dubbel team bij het aanmaken nog een keer af).
class SignupFlow {
  SignupFlow(this._ref);

  final Ref _ref;

  SignupRepository get _repository => _ref.read(signupRepositoryProvider);

  Future<SignupClubResults> searchClubs(String query, String sport) =>
      _repository.searchClubs(query, sport);

  /// Staat dit elftal er al? Een fout leest als "nee".
  Future<SignupTeam?> findExisting({
    required int clubId,
    required String sport,
    required String designation,
  }) async {
    try {
      return await _repository.findExisting(
        clubId: clubId,
        sport: sport,
        designation: designation,
      );
    } on Object {
      return null;
    }
  }

  Future<SignupSent> submit(SignupDraft draft) => _repository.submit(draft);

  Future<SignupRequested> requestOtherSport({
    required String sport,
    required String clubName,
    required String name,
    required String email,
  }) async => _repository.requestOtherSport(
    sport: sport,
    clubName: clubName,
    name: name,
    email: email,
    attribution: (await _referrer()).attribution,
  );

  /// De herkomst uit de winkellink (alleen Android); nooit een fout.
  Future<InstallReferrer> _referrer() async {
    try {
      return await _ref.read(installReferrerProvider.future);
    } on Object {
      return InstallReferrer.empty;
    }
  }

  /// "Stuur een nieuwe code" op het codescherm na aanmelden: een nieuwe
  /// inlogmail met code voor het adres, met de slug van de (nieuwe)
  /// omgeving (`POST /auth/request` met `team`). De code uit de
  /// welkomstmail werkt daarna niet meer.
  Future<void> requestLoginCode({
    required String email,
    required String teamSlug,
  }) => _ref
      .read(authRepositoryProvider)
      .requestCode(email, team: teamSlug.isEmpty ? null : teamSlug);

  /// Signed up while logged in: open the new team. `false` if this account is
  /// not in it (signed up with another or unconfirmed address) or `/me` does
  /// not load; the screen then points to the mail.
  Future<bool> openTeam(SignupTeam team) async {
    try {
      return await _ref.read(currentTeamIdProvider.notifier).enter(team.id);
    } on Object {
      return false;
    }
  }
}

final signupFlowProvider = Provider<SignupFlow>(SignupFlow.new);
