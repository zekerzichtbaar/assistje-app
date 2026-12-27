import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_repository.dart';
import '../../../core/session/session_providers.dart';
import '../../agenda/application/rsvp_tip.dart';
import '../data/join_repository.dart';
import '../data/models/join_models.dart';
import 'pending_join.dart';

/// Sleutel voor [joinConfirmationProvider]: de query als string, zodat twee
/// gelijke links dezelfde provider geven.
typedef JoinConfirmKey = ({String token, String login, String query});

/// `GET /join/{token}`. Geen automatische retry: het scherm toont de fout.
final joinLinkProvider = FutureProvider.autoDispose.family<JoinLink, String>(
  (ref, token) => ref.watch(joinRepositoryProvider).fetchLink(token),
  retry: (retryCount, error) => null,
);

/// `GET /join/{token}/confirm/{login}?{query}`.
final joinConfirmationProvider = FutureProvider.autoDispose
    .family<JoinConfirmation, JoinConfirmKey>(
      (ref, key) => ref
          .watch(joinRepositoryProvider)
          .fetchConfirmation(
            key.token,
            key.login,
            query: key.query.isEmpty
                ? const {}
                : Uri.splitQueryString(key.query),
          ),
      retry: (retryCount, error) => null,
    );

/// `GET /invites/{token}`.
final inviteInfoProvider = FutureProvider.autoDispose
    .family<InviteInfo, String>(
      (ref, token) => ref.watch(joinRepositoryProvider).fetchInvite(token),
      retry: (retryCount, error) => null,
    );

/// De acties van de publieke schermen. Elke actie die een token oplevert
/// eindigt ingelogd, met `/me` geladen en het team van de link gekozen; het
/// scherm gaat daarna naar `AppRoutes.home`. Een `202` (bestaand account)
/// bewaart de keuze als lopende join ([pendingJoinProvider]) voor het
/// codescherm; inwisselen met code of maillink ruimt hem op. Een speler die zo net lid
/// werd, krijgt daar eenmalig de Daan-tip bij zijn eerste activiteit
/// ([RsvpTipStore]).
///
/// Fouten (`ApiException`) gaan door naar het scherm.
class JoinFlow {
  JoinFlow(this._ref);

  final Ref _ref;

  JoinRepository get _repository => _ref.read(joinRepositoryProvider);

  /// `POST /join/{token}`. Bij [JoinSignedIn] is de gebruiker daarna
  /// ingelogd in het team van [link]; bij [JoinConfirmationSent] staat de
  /// keuze klaar voor [joinWithCode] (ook na een herstart).
  Future<JoinOutcome> join(
    String token,
    JoinLink link, {
    required JoinRole role,
    int? playerId,
    String? name,
    String? email,
    bool? nameConfirmed,
  }) async {
    final outcome = await _repository.join(
      token,
      role: role,
      playerId: playerId,
      name: name,
      email: email,
      nameConfirmed: nameConfirmed,
    );
    switch (outcome) {
      case JoinSignedIn(token: final accessToken):
        await _signIn(accessToken, teamId: link.team.id);
      case JoinConfirmationSent(:final email):
        await _ref
            .read(pendingJoinProvider.notifier)
            .save(
              token: token,
              email: email,
              link: link,
              role: role,
              playerId: playerId,
              name: name,
            );
    }
    return outcome;
  }

  /// `POST /join/{token}/account`: adds the team of [link] to the logged-in
  /// account, without a new login, and then opens it.
  Future<void> joinWithAccount(
    String token,
    JoinLink link, {
    required JoinRole role,
    int? playerId,
    String? name,
    bool? nameConfirmed,
  }) async {
    await _repository.joinWithAccount(
      token,
      role: role,
      playerId: playerId,
      name: name,
      nameConfirmed: nameConfirmed,
    );
    await enterTeam(link.team.id);
    await _markJoined(link.team.id);
  }

  /// `POST /join/{token}/code` met de code uit `JoinConfirmMail` en de keuze
  /// van de lopende join. Daarna ingelogd in dat team, met de agenda-tip
  /// klaar. Fouten (`ApiException`) gaan door; de lopende join blijft dan
  /// staan.
  ///
  /// Zat het account al in dit team, dan komt het antwoord terug en is er nog
  /// niemand ingelogd: het scherm vraagt eerst "ben jij dat?" en kiest
  /// [enterAsMember] of [declineMember]. Anders `null`.
  Future<JoinTokenResult?> joinWithCode(String code) async {
    final pending = _ref.read(pendingJoinProvider);
    if (pending == null) throw StateError('Geen lopende join');
    final result = await _repository.joinWithCode(
      pending.token,
      email: pending.email,
      code: code,
      role: pending.role,
      playerId: pending.playerId,
      name: pending.name,
    );
    if (result.memberName != null) {
      // The code is used up: the code screen must not come back.
      await cancelPending();
      return result;
    }
    await _signIn(result.token, teamId: pending.teamId);
    await cancelPending();
    return null;
  }

  /// "Ja, dat ben ik": log in as the person who was already in the team.
  Future<void> enterAsMember(JoinTokenResult member, int teamId) =>
      _signIn(member.token, teamId: teamId);

  /// "Nee, iemand anders": discard the token unused. Whoever was logged in on
  /// this device stays logged in.
  Future<void> declineMember(JoinTokenResult member) =>
      _ref.read(authRepositoryProvider).revokeToken(member.token);

  /// "Stuur een nieuwe code": dezelfde `POST /join/{token}` nog eens, met de
  /// keuze van de lopende join. Er gaat een nieuwe mail; de vorige code werkt
  /// dan niet meer. `true` als je daardoor meteen binnen bent.
  Future<bool> resendCode() async {
    final pending = _ref.read(pendingJoinProvider);
    if (pending == null) throw StateError('Geen lopende join');
    final outcome = await _repository.join(
      pending.token,
      role: pending.role,
      playerId: pending.playerId,
      name: pending.name,
      email: pending.email,
    );
    switch (outcome) {
      case JoinConfirmationSent():
        await _ref.read(pendingJoinProvider.notifier).renew();
        return false;
      case JoinSignedIn(token: final accessToken):
        // Het account bestond intussen niet meer: gewoon binnen.
        await _signIn(accessToken, teamId: pending.teamId);
        await cancelPending();
        return true;
    }
  }

  /// Het codescherm verlaten (terug, sluiten): niet meer terugkomen.
  Future<void> cancelPending() =>
      _ref.read(pendingJoinProvider.notifier).clear();

  /// `POST /join/{token}/confirm/{login}` met de keuze uit de maillink.
  /// Gives your name in the team if you were already in it: then nothing was
  /// added.
  Future<String?> confirm(
    String token,
    String login,
    JoinConfirmation confirmation,
  ) async {
    final result = await _repository.confirm(
      token,
      login,
      role: confirmation.role,
      playerId: confirmation.playerId,
      name: confirmation.name,
    );
    await _signIn(result.token, teamId: confirmation.team.id);
    // De link uit de mail is de reserve voor de code: het codescherm hoeft
    // niet meer terug te komen.
    await cancelPending();
    return result.memberName;
  }

  /// `POST /invites/{token}/accept`. De uitnodiging noemt geen team: `/me`
  /// kiest het (bewaarde of eerste) team. Daarom krijgt alleen wie daarna in
  /// precies één team zit de agenda-tip; bij meer teams is niet zeker welk
  /// team nieuw is.
  Future<void> acceptInvite(String token) async {
    final accessToken = await _repository.acceptInvite(token);
    await _signIn(accessToken);
  }

  /// Al lid (`already_member` of `409`): alleen naar dat team wisselen.
  Future<void> enterTeam(int teamId) =>
      _ref.read(currentTeamIdProvider.notifier).enter(teamId);

  Future<void> _signIn(String accessToken, {int? teamId}) async {
    await _ref.read(authControllerProvider.notifier).adoptToken(accessToken);
    if (teamId == null) {
      await _ref.read(meProvider.future);
    } else {
      await enterTeam(teamId);
    }
    await _markJoined(teamId);
  }

  /// Net lid geworden van het gekozen team ([teamId], of bij een
  /// uitnodiging het enige team): de agenda-tip moet nog.
  Future<void> _markJoined(int? teamId) async {
    try {
      final me = _ref.read(meProvider).value;
      final user = me?.user;
      final membership = _ref.read(currentMembershipProvider);
      if (user == null || membership == null) return;
      if (teamId == null) {
        if (me!.teams.length != 1) return;
      } else if (membership.team.id != teamId) {
        return;
      }
      await _ref.read(rsvpTipStoreProvider).markJoined(user.id, membership);
    } on Object {
      // Niet kunnen opslaan is niet erg: dan geen tip.
    }
  }
}

final joinFlowProvider = Provider<JoinFlow>(JoinFlow.new);
