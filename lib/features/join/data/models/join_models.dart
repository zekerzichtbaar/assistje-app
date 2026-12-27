import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../../core/session/models/team.dart';

part 'join_models.freezed.dart';
part 'join_models.g.dart';

/// Een naam uit de selectie die nog van niemand is (`players[]`).
@freezed
abstract class JoinPlayer with _$JoinPlayer {
  const factory JoinPlayer({
    required int id,
    @Default('') String name,
    int? shirtNumber,
  }) = _JoinPlayer;

  factory JoinPlayer.fromJson(Map<String, dynamic> json) =>
      _$JoinPlayerFromJson(json);
}

Object? _hasMemberName(Map<dynamic, dynamic> json, String _) =>
    json.containsKey('member_name');

/// `GET /join/{token}`: het aanmeldscherm van de teamlink.
@freezed
abstract class JoinLink with _$JoinLink {
  const factory JoinLink({
    required Team team,
    String? expiresAt,

    /// De ingelogde gebruiker is al lid: meteen naar het team.
    @Default(false) bool alreadyMember,

    /// Name of the logged-in account, if it can join with `POST
    /// /join/{token}/account`. `null` = logged out, not possible, or an older
    /// server: use the regular route.
    String? accountName,
    @Default(<JoinPlayer>[]) List<JoinPlayer> players,

    /// Your name as a player of this team, when you are already in it.
    String? memberName,

    /// Whether an account can have its own name in this team. An older server
    /// does not send `member_name` and always uses the name of the account.
    @JsonKey(readValue: _hasMemberName, includeToJson: false)
    @Default(false)
    bool ownNamePerTeam,
  }) = _JoinLink;

  factory JoinLink.fromJson(Map<String, dynamic> json) =>
      _$JoinLinkFromJson(json);
}

/// `GET /join/{token}/confirm/{login}`: het bevestigscherm voor de link uit
/// `JoinConfirmMail`. [valid] `false` = inlogtoken onbekend of verlopen.
@freezed
abstract class JoinConfirmation with _$JoinConfirmation {
  const factory JoinConfirmation({
    required Team team,
    @Default(false) bool valid,
    String? userName,
    @Default('player') String role,
    int? playerId,
    String? playerName,
    String? name,
  }) = _JoinConfirmation;

  const JoinConfirmation._();

  factory JoinConfirmation.fromJson(Map<String, dynamic> json) =>
      _$JoinConfirmationFromJson(json);

  bool get isSpectator => role == JoinRole.spectator.name;
}

/// `GET /invites/{token}`: je naam en het team, voor de begroeting.
@freezed
abstract class InviteInfo with _$InviteInfo {
  const factory InviteInfo({
    @Default('') String name,
    @Default(true) bool valid,

    /// The team that invites you; `null` with an older server.
    String? teamName,
  }) = _InviteInfo;

  factory InviteInfo.fromJson(Map<String, dynamic> json) =>
      _$InviteInfoFromJson(json);
}

/// Meedoen als speler of als toeschouwer.
enum JoinRole { player, spectator }

/// Outcome of `POST /join/{token}/code` and `…/confirm/{login}`: the new
/// token. [memberName] is the
/// name in this team if the account was already in it (`already_member`);
/// `null` = just joined, or an older server.
typedef JoinTokenResult = ({String token, String? memberName});

/// Afloop van `POST /join/{token}`.
sealed class JoinOutcome {
  const JoinOutcome();
}

/// `200`: nieuw account, meteen binnen met [token].
final class JoinSignedIn extends JoinOutcome {
  const JoinSignedIn(this.token);

  final String token;
}

/// `202`: het adres hoort al bij een account; er ging een bevestigingsmail
/// naar [email].
final class JoinConfirmationSent extends JoinOutcome {
  const JoinConfirmationSent(this.email);

  final String email;
}
