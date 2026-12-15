import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/theme/theme_providers.dart';
import '../data/models/signup_models.dart';

/// Een aanmelding die verstuurd is, maar waarvan de code nog niet is
/// ingevuld. Bewaard op dit toestel, zodat het codescherm terugkomt als de
/// trainer even naar zijn mail gaat, ook als het systeem de app intussen
/// heeft afgesloten.
class PendingSignup {
  const PendingSignup({
    required this.email,
    required this.teamName,
    required this.teamSlug,
    required this.already,
    required this.savedAt,
  });

  factory PendingSignup.fromSent(SignupSent sent, DateTime now) =>
      PendingSignup(
        email: sent.email,
        teamName: sent.team.name,
        teamSlug: sent.team.slug,
        already: sent.already,
        savedAt: now,
      );

  /// Uit de opslag; `null` als die kapot of onvolledig is.
  static PendingSignup? tryParse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return null;
      final email = json['email'];
      final savedAt = DateTime.tryParse('${json['saved_at']}');
      if (email is! String || email.isEmpty || savedAt == null) return null;
      return PendingSignup(
        email: email,
        teamName: '${json['team_name'] ?? ''}',
        teamSlug: '${json['team_slug'] ?? ''}',
        already: json['already'] == true,
        savedAt: savedAt,
      );
    } on FormatException {
      return null;
    }
  }

  final String email;
  final String teamName;
  final String teamSlug;

  /// Het adres was al trainer van dit elftal: er ging een inlogmail met code
  /// heen, geen welkomstmail.
  final bool already;
  final DateTime savedAt;

  String encode() => jsonEncode({
    'email': email,
    'team_name': teamName,
    'team_slug': teamSlug,
    'already': already,
    'saved_at': savedAt.toUtc().toIso8601String(),
  });
}

/// Hoe lang een lopende aanmelding bewaard blijft: even lang als de link en
/// de code in de welkomstmail geldig zijn (`MAILED_EXPIRES_MINUTES` op de
/// server). Daarna werkt de code toch niet meer.
const Duration pendingSignupTtl = Duration(hours: 72);

/// Klok voor [PendingSignupNotifier] (test-naad).
final pendingSignupClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// De lopende aanmelding, of `null`. Ruimt zichzelf op zodra er ingelogd is
/// (met de code, of met de link uit de mail) en na [pendingSignupTtl].
class PendingSignupNotifier extends Notifier<PendingSignup?> {
  static const String storageKey = 'signup.pending';

  @override
  PendingSignup? build() {
    ref.listen<AuthStatus>(authControllerProvider, (_, next) {
      if (next == AuthStatus.signedIn) unawaited(clear());
    });
    final prefs = ref.read(sharedPreferencesProvider);
    final stored = PendingSignup.tryParse(prefs.getString(storageKey));
    final now = ref.read(pendingSignupClockProvider)();
    final expired =
        stored != null && now.difference(stored.savedAt) > pendingSignupTtl;
    final signedIn = ref.read(authControllerProvider) == AuthStatus.signedIn;
    if (stored == null || expired || signedIn) {
      if (prefs.containsKey(storageKey)) unawaited(prefs.remove(storageKey));
      return null;
    }
    return stored;
  }

  /// Na een geslaagde aanmelding (uitgelogd): onthouden voor het codescherm.
  Future<void> save(SignupSent sent) async {
    final pending = PendingSignup.fromSent(
      sent,
      ref.read(pendingSignupClockProvider)(),
    );
    state = pending;
    await ref
        .read(sharedPreferencesProvider)
        .setString(storageKey, pending.encode());
  }

  Future<void> clear() async {
    if (state != null) state = null;
    await ref.read(sharedPreferencesProvider).remove(storageKey);
  }
}

final pendingSignupProvider =
    NotifierProvider<PendingSignupNotifier, PendingSignup?>(
      PendingSignupNotifier.new,
    );
