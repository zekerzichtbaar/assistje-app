import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme_providers.dart';
import '../data/models/join_models.dart';

/// Meedoen met een adres dat al een account heeft (`202`): de mail met de
/// code is weg, maar de code is nog niet ingevuld. Bewaard op dit toestel,
/// zodat het codescherm terugkomt als de speler even naar zijn mail gaat, ook
/// als het systeem de app intussen heeft afgesloten.
///
/// De keuze (rol, gekozen naam, eigen naam) gaat met de code mee naar
/// `POST /join/{token}/code`; die staat niet in de mail.
class PendingJoin {
  const PendingJoin({
    required this.token,
    required this.email,
    required this.teamId,
    required this.teamName,
    required this.role,
    required this.playerId,
    required this.name,
    required this.savedAt,
  });

  /// Uit de opslag; `null` als die kapot of onvolledig is.
  static PendingJoin? tryParse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return null;
      final token = json['token'];
      final email = json['email'];
      final teamId = json['team_id'];
      final role = JoinRole.values
          .where((r) => r.name == json['role'])
          .firstOrNull;
      final savedAt = DateTime.tryParse('${json['saved_at']}');
      if (token is! String ||
          token.isEmpty ||
          email is! String ||
          email.isEmpty ||
          teamId is! int ||
          role == null ||
          savedAt == null) {
        return null;
      }
      final playerId = json['player_id'];
      final name = json['name'];
      return PendingJoin(
        token: token,
        email: email,
        teamId: teamId,
        teamName: '${json['team_name'] ?? ''}',
        role: role,
        playerId: playerId is int ? playerId : null,
        name: name is String ? name : null,
        savedAt: savedAt,
      );
    } on FormatException {
      return null;
    }
  }

  /// De teamlink (`/meedoen/{token}`).
  final String token;

  /// Het adres uit de `202`: daar ging de code heen.
  final String email;
  final int teamId;
  final String teamName;
  final JoinRole role;

  /// De bevestigde naam uit de selectie, of `null`.
  final int? playerId;

  /// De ingetikte naam (zonder gekozen naam), of `null`.
  final String? name;
  final DateTime savedAt;

  /// Waar het codescherm staat: het meedoenscherm van deze teamlink.
  String get path => AppRoutes.joinLink(token);

  String encode() => jsonEncode({
    'token': token,
    'email': email,
    'team_id': teamId,
    'team_name': teamName,
    'role': role.name,
    'player_id': playerId,
    'name': name,
    'saved_at': savedAt.toUtc().toIso8601String(),
  });
}

/// Hoe lang een lopende join bewaard blijft: even lang als de link en de code
/// in `JoinConfirmMail` geldig zijn (`MAILED_EXPIRES_MINUTES` op de server).
const Duration pendingJoinTtl = Duration(hours: 72);

/// Klok voor [PendingJoinNotifier] (test-naad).
final pendingJoinClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// De lopende join, of `null`. [JoinFlow] zet en ruimt hem op (code of link
/// uit de mail ingewisseld, terug, sluiten); daarnaast vervalt hij na
/// [pendingJoinTtl], bij uitloggen, en als een uitgelogde speler langs een
/// andere weg inlogt (dan is het codescherm niet meer nodig).
class PendingJoinNotifier extends Notifier<PendingJoin?> {
  static const String storageKey = 'join.pending';

  @override
  PendingJoin? build() {
    ref.listen<AuthStatus>(authControllerProvider, (previous, next) {
      final signedInNow =
          previous == AuthStatus.signedOut && next == AuthStatus.signedIn;
      final signedOutNow =
          previous == AuthStatus.signedIn && next == AuthStatus.signedOut;
      if (signedInNow || signedOutNow) unawaited(clear());
    });
    final prefs = ref.read(sharedPreferencesProvider);
    final stored = PendingJoin.tryParse(prefs.getString(storageKey));
    final now = ref.read(pendingJoinClockProvider)();
    final expired =
        stored != null && now.difference(stored.savedAt) > pendingJoinTtl;
    if (stored == null || expired) {
      if (prefs.containsKey(storageKey)) unawaited(prefs.remove(storageKey));
      return null;
    }
    return stored;
  }

  /// Na een `202`: onthouden voor het codescherm.
  Future<void> save({
    required String token,
    required String email,
    required JoinLink link,
    required JoinRole role,
    int? playerId,
    String? name,
  }) async {
    final trimmed = name?.trim();
    final pending = PendingJoin(
      token: token,
      email: email,
      teamId: link.team.id,
      teamName: link.team.name,
      role: role,
      playerId: role == JoinRole.player ? playerId : null,
      name: trimmed == null || trimmed.isEmpty ? null : trimmed,
      savedAt: ref.read(pendingJoinClockProvider)(),
    );
    state = pending;
    await ref
        .read(sharedPreferencesProvider)
        .setString(storageKey, pending.encode());
  }

  /// Na "Stuur een nieuwe code": dezelfde keuze, de wachttijd en de
  /// geldigheid tellen opnieuw.
  Future<void> renew() async {
    final current = state;
    if (current == null) return;
    final renewed = PendingJoin(
      token: current.token,
      email: current.email,
      teamId: current.teamId,
      teamName: current.teamName,
      role: current.role,
      playerId: current.playerId,
      name: current.name,
      savedAt: ref.read(pendingJoinClockProvider)(),
    );
    state = renewed;
    await ref
        .read(sharedPreferencesProvider)
        .setString(storageKey, renewed.encode());
  }

  Future<void> clear() async {
    if (state != null) state = null;
    await ref.read(sharedPreferencesProvider).remove(storageKey);
  }
}

final pendingJoinProvider = NotifierProvider<PendingJoinNotifier, PendingJoin?>(
  PendingJoinNotifier.new,
);
