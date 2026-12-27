import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/auth/auth_repository.dart';
import '../../../core/auth/device_name.dart';
import 'models/join_models.dart';

/// De publieke "kom in een team"-endpoints (vogels3
/// `docs/api/v1/join.md` en `docs/api/v1/invites.md`). Geen token nodig
/// (behalve [joinWithAccount]); een meegestuurd token wordt wel gelezen
/// (`already_member`, `account_name`, `409`).
///
/// Ongeldige link: `404` (`NotFoundException`) of `410`
/// (`UnknownApiException`, `statusCode` 410), beide met de webzin in
/// `message`. Demo-team bij een `POST`: `403`.
class JoinRepository {
  const JoinRepository(this._api, this._deviceName);

  final ApiClient _api;
  final String _deviceName;

  static String _join(String token) => '/join/${Uri.encodeComponent(token)}';

  static String _confirm(String token, String login) =>
      '${_join(token)}/confirm/${Uri.encodeComponent(login)}';

  static String _invite(String token) =>
      '/invites/${Uri.encodeComponent(token)}';

  /// `GET /join/{token}`.
  Future<JoinLink> fetchLink(String token) async =>
      JoinLink.fromJson(_data(await _api.get(_join(token))));

  /// `POST /join/{token}`. Met [playerId] claimt de gebruiker die naam uit
  /// de selectie (`claim_confirmed` gaat dan mee: het scherm vroeg "ben jij
  /// …?"). Een leeg [email] gaat als `null`.
  ///
  /// With [nameConfirmed] `false` the server first checks whether someone with
  /// that name is in the team already: `422` with `errors.name_confirmed`, and
  /// nothing happened. `true` goes ahead anyway; `null` does not check.
  Future<JoinOutcome> join(
    String token, {
    required JoinRole role,
    int? playerId,
    String? name,
    String? email,
    bool? nameConfirmed,
  }) async {
    final claim = role == JoinRole.player ? playerId : null;
    final trimmedName = name?.trim();
    final trimmedEmail = email?.trim();
    final body = await _api.post(
      _join(token),
      data: {
        'role': role.name,
        'player_id': claim,
        'claim_confirmed': claim != null,
        'name': trimmedName == null || trimmedName.isEmpty ? null : trimmedName,
        'email': trimmedEmail == null || trimmedEmail.isEmpty
            ? null
            : trimmedEmail,
        'name_confirmed': ?_nameCheck(role, claim, nameConfirmed),
        'device_name': _deviceName,
      },
    );
    final data = _data(body);
    if (data['status'] == 'confirmation_sent') {
      return JoinConfirmationSent('${data['email'] ?? trimmedEmail ?? ''}');
    }
    return JoinSignedIn(AuthRepository.tokenFrom(body));
  }

  /// `POST /join/{token}/account`: join with the logged-in account. Only the
  /// token says who that is. [name] is only for this team; the name of the
  /// account stays. Already a member: `409`.
  Future<void> joinWithAccount(
    String token, {
    required JoinRole role,
    int? playerId,
    String? name,
    bool? nameConfirmed,
  }) async {
    final claim = role == JoinRole.player ? playerId : null;
    await _api.post(
      '${_join(token)}/account',
      data: {
        'role': role.name,
        'player_id': claim,
        'claim_confirmed': claim != null,
        if (claim == null) 'name': ?name?.trim(),
        'name_confirmed': ?_nameCheck(role, claim, nameConfirmed),
      },
    );
  }

  /// Only a player who is not on the list yet can have a double name.
  static bool? _nameCheck(JoinRole role, int? playerId, bool? confirmed) =>
      role == JoinRole.player && playerId == null ? confirmed : null;

  /// `GET /join/{token}/confirm/{login}`; [query] is de query uit de
  /// maillink (`role`, `player`, `name`), ongewijzigd.
  Future<JoinConfirmation> fetchConfirmation(
    String token,
    String login, {
    Map<String, String> query = const {},
  }) async => JoinConfirmation.fromJson(
    _data(
      await _api.get(
        _confirm(token, login),
        query: query.isEmpty ? null : query,
      ),
    ),
  );

  /// `POST /join/{token}/confirm/{login}` → het nieuwe Sanctum-token.
  /// Ongeldige link: `422` met `errors.login`.
  Future<JoinTokenResult> confirm(
    String token,
    String login, {
    required String role,
    int? playerId,
    String? name,
  }) async => _tokenResult(
    await _api.post(
      _confirm(token, login),
      data: {
        'role': role,
        'player_id': playerId,
        'name': name == null || name.isEmpty ? null : name,
        'device_name': _deviceName,
      },
    ),
  );

  /// `POST /join/{token}/code` → het nieuwe Sanctum-token. Rondt meedoen met
  /// een bestaand account af met de code uit `JoinConfirmMail` in plaats van
  /// de link; de keuze ([role], [playerId], [name]) is dezelfde als bij de
  /// `202`. Foute of verlopen code: `422` met `errors.code`; te vaak fout:
  /// `429`.
  Future<JoinTokenResult> joinWithCode(
    String token, {
    required String email,
    required String code,
    required JoinRole role,
    int? playerId,
    String? name,
  }) async {
    final trimmedName = name?.trim();
    final body = await _api.post(
      '${_join(token)}/code',
      data: {
        'email': email.trim(),
        'code': code,
        'role': role.name,
        'player_id': role == JoinRole.player ? playerId : null,
        'name': trimmedName == null || trimmedName.isEmpty ? null : trimmedName,
        'device_name': _deviceName,
      },
    );
    return _tokenResult(body);
  }

  static JoinTokenResult _tokenResult(Map<String, dynamic> body) {
    final accessToken = AuthRepository.tokenFrom(body);
    final data = _data(body);
    final user = data['user'] as Map<String, dynamic>;
    return (
      token: accessToken,
      memberName: data['already_member'] == true
          ? '${data['member_name'] ?? user['name'] ?? ''}'
          : null,
    );
  }

  /// `GET /invites/{token}`.
  Future<InviteInfo> fetchInvite(String token) async =>
      InviteInfo.fromJson(_data(await _api.get(_invite(token))));

  /// `POST /invites/{token}/accept` → het nieuwe Sanctum-token.
  Future<String> acceptInvite(String token) async => AuthRepository.tokenFrom(
    await _api.post(
      '${_invite(token)}/accept',
      data: {'device_name': _deviceName},
    ),
  );

  static Map<String, dynamic> _data(Map<String, dynamic> body) {
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const UnknownApiException(message: 'Onverwacht antwoord.');
    }
    return data;
  }
}

final joinRepositoryProvider = Provider<JoinRepository>(
  (ref) => JoinRepository(
    ref.watch(apiClientProvider),
    ref.watch(deviceNameProvider),
  ),
);
