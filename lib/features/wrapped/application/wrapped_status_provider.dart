import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/cache_for.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/session/session_providers.dart';
import '../data/wrapped_repository.dart';

/// De terugblik die voor jou klaarstaat in het actieve team, of `null`.
///
/// Voor de vaste rij onder Meer: het kaartje op de agenda verdwijnt na een
/// paar weken, de terugblik zelf blijft te bekijken.
final wrappedStatusProvider = FutureProvider.autoDispose<WrappedStatus?>((
  ref,
) async {
  final teamId = ref.watch(currentMembershipProvider.select((m) => m?.team.id));
  if (teamId == null) return null;
  // Een andere gebruiker krijgt nooit de terugblik van de vorige.
  ref.watch(authControllerProvider);
  ref.cacheFor(kScreenCacheDuration);
  return ref.watch(wrappedRepositoryProvider).fetch(teamId);
}, retry: (retryCount, error) => null);
