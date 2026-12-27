import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../offline/offline_store.dart';
import 'auth_repository.dart';
import 'device_name.dart';
import 'token_store.dart';

/// Waar de app staat qua inloggen.
enum AuthStatus {
  /// Bij opstart: het token wordt nog gelezen.
  unknown,
  signedOut,
  signedIn,
}

/// Houdt [AuthStatus] bij. Bij opstart: token aanwezig → ingelogd (een
/// ongeldig token valt via de 401 van `/me` alsnog terug naar uitgelogd).
class AuthController extends Notifier<AuthStatus> {
  @override
  AuthStatus build() {
    unawaited(_restore());
    return AuthStatus.unknown;
  }

  Future<void> _restore() async {
    String? token;
    try {
      token = await ref.read(tokenStoreProvider).read();
    } on Object {
      token = null;
    }
    if (state == AuthStatus.unknown) {
      state = token == null || token.isEmpty
          ? AuthStatus.signedOut
          : AuthStatus.signedIn;
    }
  }

  /// Vraagt een inlogmail met code aan. Gooit een `ApiException`.
  Future<void> requestCode(String email) =>
      ref.read(authRepositoryProvider).requestCode(email);

  /// Logt in met e-mail + code. Gooit een `ApiException` (422/429).
  Future<void> signInWithCode({
    required String email,
    required String code,
  }) async {
    await ref
        .read(authRepositoryProvider)
        .exchangeCode(
          email: email,
          code: code,
          deviceName: ref.read(deviceNameProvider),
        );
    ref.read(sessionExpiredProvider.notifier).clear();
    state = AuthStatus.signedIn;
  }

  /// Logt in met het token uit een inloglink (`/magic/{token}`, via een
  /// Universal/App Link). Gooit een `ApiException` (422: link verlopen of al
  /// gebruikt).
  Future<void> signInWithToken(String token) async {
    await ref
        .read(authRepositoryProvider)
        .exchangeToken(token, deviceName: ref.read(deviceNameProvider));
    ref.read(sessionExpiredProvider.notifier).clear();
    state = AuthStatus.signedIn;
  }

  /// Neemt een al uitgegeven token over (antwoord van meedoen via de
  /// teamlink of een uitnodiging, in de vorm van `auth/exchange`) en zet de
  /// status op ingelogd. Was er al iemand ingelogd, dan vervangt dit token
  /// het oude (het kan een ander account zijn): de status gaat kort via
  /// [AuthStatus.unknown], zodat `/me` en alle teamdata opnieuw laden.
  Future<void> adoptToken(String accessToken) async {
    if (accessToken.isEmpty) {
      throw ArgumentError.value(accessToken, 'accessToken', 'leeg token');
    }
    await ref.read(authRepositoryProvider).adoptToken(accessToken);
    ref.read(sessionExpiredProvider.notifier).clear();
    if (state == AuthStatus.signedIn) state = AuthStatus.unknown;
    state = AuthStatus.signedIn;
  }

  /// Uitloggen: token intrekken bij de server en lokaal wissen.
  Future<void> logout() async {
    state = AuthStatus.signedOut;
    await ref.read(authRepositoryProvider).logout();
  }

  /// Een API-aanroep gaf 401: het token is ongeldig → uitloggen zonder
  /// serveraanroep. Het inlogscherm zegt dan waarom ([sessionExpiredProvider]):
  /// de server laat een token na 90 dagen zonder gebruik vallen, en anders
  /// staat iemand ineens zonder uitleg op de deur. [expired] is `false` als
  /// de gebruiker het zelf deed (account verwijderd).
  void handleUnauthorized({bool expired = true}) {
    if (state == AuthStatus.signedOut) return;
    if (expired) ref.read(sessionExpiredProvider.notifier).mark();
    state = AuthStatus.signedOut;
    ref.read(offlineStoreProvider).clear();
    unawaited(ref.read(tokenStoreProvider).clear());
  }
}

/// Data that belongs to an account watches this, in an `autoDispose` provider
/// (add `ref.keepAlive()` to keep it while logged in). Then it is really gone
/// at the next login. Without `autoDispose` Riverpod hands the rebuilding
/// provider its old value, and the next person sees the previous one's data.
final authControllerProvider = NotifierProvider<AuthController, AuthStatus>(
  AuthController.new,
);

/// `true` als de app uitlogde door een 401 (niet door de gebruiker): het
/// inlogscherm toont dan een korte uitleg. Weg zodra er weer ingelogd is.
class SessionExpiredNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void mark() => state = true;

  void clear() => state = false;
}

final sessionExpiredProvider = NotifierProvider<SessionExpiredNotifier, bool>(
  SessionExpiredNotifier.new,
);
