import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/session/session_providers.dart';
import '../../player_management/application/player_management_controller.dart';
import '../../team/application/roster_controller.dart';
import '../data/player_claims_repository.dart';

/// De openstaande koppelverzoeken van team [teamId] (trainer).
final playerClaimsProvider = FutureProvider.autoDispose
    .family<List<PlayerClaim>, int>(
      (ref, teamId) => ref.watch(playerClaimsRepositoryProvider).fetch(teamId),
      retry: (retryCount, error) => null,
    );

/// Goedkeuren of afwijzen, daarna alles wat ervan afhangt opnieuw: de lijst,
/// het spelersbeheer, `/team` en `/me` (rol en `open_claims_count`). Geeft de
/// fout terug, of `null`.
Future<Object?> decidePlayerClaim(
  WidgetRef ref, {
  required int teamId,
  required int claimId,
  required bool approve,
}) async {
  final repository = ref.read(playerClaimsRepositoryProvider);
  try {
    if (approve) {
      await repository.approve(teamId, claimId);
    } else {
      await repository.reject(teamId, claimId);
    }
  } on Object catch (error) {
    ref.invalidate(playerClaimsProvider(teamId));
    return error;
  }
  ref
    ..invalidate(playerClaimsProvider(teamId))
    ..invalidate(playerManagementControllerProvider(teamId))
    ..invalidate(rosterControllerProvider(teamId))
    ..invalidate(meProvider);
  return null;
}
