import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';

/// Een koppelverzoek: iemand koos op de teamlink een naam uit de selectie
/// (vogels3 `docs/api/v1/player-claims.md`).
class PlayerClaim {
  const PlayerClaim({
    required this.id,
    required this.playerName,
    required this.userName,
    this.shirtNumber,
  });

  factory PlayerClaim.fromJson(Map<String, dynamic> json) {
    final player = json['player'] as Map<String, dynamic>? ?? const {};
    final user = json['user'] as Map<String, dynamic>? ?? const {};
    return PlayerClaim(
      id: json['id'] as int,
      playerName: player['name'] as String? ?? '',
      shirtNumber: player['shirt_number'] as int?,
      userName: user['name'] as String? ?? '',
    );
  }

  final int id;
  final String playerName;
  final int? shirtNumber;
  final String userName;
}

/// De koppelverzoek-endpoints, alleen voor de trainer.
class PlayerClaimsRepository {
  const PlayerClaimsRepository(this._api);

  final ApiClient _api;

  /// `GET player-claims`: de openstaande verzoeken, oudste eerst.
  Future<List<PlayerClaim>> fetch(int teamId) async {
    final body = await _api.get('/teams/$teamId/player-claims');
    final data = body['data'];
    if (data is! List) {
      throw const UnknownApiException(message: 'Onverwacht antwoord.');
    }
    return [
      for (final row in data.whereType<Map<String, dynamic>>())
        PlayerClaim.fromJson(row),
    ];
  }

  /// `POST player-claims/{id}/approve`: koppelen.
  Future<void> approve(int teamId, int claimId) =>
      _api.post('/teams/$teamId/player-claims/$claimId/approve');

  /// `POST player-claims/{id}/reject` (204): niet koppelen.
  Future<void> reject(int teamId, int claimId) =>
      _api.post('/teams/$teamId/player-claims/$claimId/reject');
}

final playerClaimsRepositoryProvider = Provider<PlayerClaimsRepository>(
  (ref) => PlayerClaimsRepository(ref.watch(apiClientProvider)),
);
