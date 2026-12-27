import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../offline/offline_store.dart';
import '../session/models/user.dart';
import 'token_store.dart';

/// Inloggen via mail + zescijferige code of via de link uit de mail, en
/// uitloggen.
class AuthRepository {
  const AuthRepository(this._api, this._tokens, this._offline);

  final ApiClient _api;
  final TokenStore _tokens;
  final OfflineStore _offline;

  /// `POST /auth/request` — stuurt de inlogmail met link en code.
  Future<void> requestCode(String email, {String? team}) async {
    await _api.post('/auth/request', data: {'email': email, 'team': ?team});
  }

  /// `POST /auth/exchange` — wisselt e-mail + code in voor een token, en
  /// bewaart dat token.
  Future<User> exchangeCode({
    required String email,
    required String code,
    required String deviceName,
  }) => _exchange({'email': email, 'code': code, 'device_name': deviceName});

  /// `POST /auth/exchange` — wisselt het token uit een inloglink
  /// (`/magic/{token}`) in voor een Sanctum-token, en bewaart dat token.
  /// Verlopen of al gebruikte link → `ValidationException` (`errors.token`).
  Future<User> exchangeToken(String token, {required String deviceName}) =>
      _exchange({'token': token, 'device_name': deviceName});

  Future<User> _exchange(Map<String, String> body) async {
    final response = await _api.post('/auth/exchange', data: body);
    final token = tokenFrom(response);
    await adoptToken(token);
    return User.fromJson(
      (response['data'] as Map<String, dynamic>)['user']
          as Map<String, dynamic>,
    );
  }

  /// Het Sanctum-token uit een antwoord in de vorm van `POST /auth/exchange`
  /// (`{data: {token, token_type, user}}`) — ook de vorm van meedoen via de
  /// teamlink en een uitnodiging accepteren. Anders `UnknownApiException`.
  static String tokenFrom(Map<String, dynamic> body) {
    final data = body['data'];
    if (data is! Map<String, dynamic> ||
        data['token'] is! String ||
        (data['token'] as String).isEmpty ||
        data['user'] is! Map<String, dynamic>) {
      throw const UnknownApiException(message: 'Onverwacht antwoord.');
    }
    return data['token'] as String;
  }

  /// Bewaart een token dat de server al uitgaf (meedoen, uitnodiging) als
  /// het token van dit toestel.
  Future<void> adoptToken(String token) {
    // First: a new token never sees the copy of the previous account.
    _offline.clear();
    return _tokens.write(token);
  }

  /// Revokes an issued token this device is not going to use. Who is logged in
  /// does not change; failing is harmless.
  Future<void> revokeToken(String token) async {
    try {
      await _api.post('/auth/logout', bearer: token);
    } on ApiException {
      // Nobody holds this token any more; the server lets it expire.
    }
  }

  /// `POST /auth/logout` — wist het token en trekt het daarna in. In die
  /// volgorde: op een trage lijn kan er intussen al iemand anders inloggen, en
  /// diens token mag niet mee weg. Intrekken mag mislukken (offline).
  Future<void> logout() async {
    _offline.clear();
    String? token;
    try {
      token = await _tokens.read();
    } finally {
      await _tokens.clear();
    }
    if (token != null) await revokeToken(token);
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(tokenStoreProvider),
    ref.watch(offlineStoreProvider),
  ),
);
