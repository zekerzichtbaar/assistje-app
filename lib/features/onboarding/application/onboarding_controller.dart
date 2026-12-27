import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/cache_for.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/theme/theme_providers.dart';
import '../data/models/onboarding_models.dart';
import '../data/onboarding_repository.dart';

/// De onboarding-checklist van team [teamId].
///
/// Acties geven de fout terug (of `null` als het lukte), zodat het scherm hem
/// kan tonen.
class OnboardingController extends AsyncNotifier<Onboarding> {
  OnboardingController(this.teamId);

  final int teamId;

  OnboardingRepository get _repository =>
      ref.read(onboardingRepositoryProvider);

  @override
  Future<Onboarding> build() {
    // Een andere gebruiker (uit- en weer inloggen) krijgt een verse lijst.
    ref.watch(authControllerProvider);
    ref.keepAlive();
    // Someone may have joined while the app was in the background.
    ref.refreshOnAppResume();
    return ref.watch(onboardingRepositoryProvider).fetch(teamId);
  }

  /// Opnieuw laden. Met data in beeld blijft die staan bij een fout.
  Future<Object?> refresh() async {
    if (state.value == null) {
      ref.invalidateSelf();
      try {
        await future;
        return null;
      } on Object catch (error) {
        return error;
      }
    }
    try {
      state = AsyncData(await _repository.fetch(teamId));
      return null;
    } on Object catch (error) {
      return error;
    }
  }

  /// Afronden ("Naar de app" als alles gedaan is, of de stappen weghalen op de
  /// agenda). Daarna `/me` opnieuw ophalen: `onboarding_open` gaat uit en het
  /// menu-item verdwijnt.
  Future<Object?> complete() async {
    try {
      state = AsyncData(await _repository.complete(teamId));
    } on Object catch (error) {
      return error;
    }
    ref.invalidate(meProvider);
    return null;
  }
}

/// Did you share the team link of team [teamId] from "Aan de slag"? The server
/// only counts that step once someone joins; until then the app says what it is
/// waiting for. Kept on this device, per user and team.
class TeamLinkShared extends Notifier<bool> {
  TeamLinkShared(this.teamId);

  final int teamId;

  static String key(int userId, int teamId) =>
      'onboarding.link_shared.$userId.$teamId';

  int? get _userId => ref.read(meProvider).value?.user.id;

  @override
  bool build() {
    final userId = ref.watch(meProvider.select((me) => me.value?.user.id));
    return userId != null &&
        (ref.watch(sharedPreferencesProvider).getBool(key(userId, teamId)) ??
            false);
  }

  Future<void> set(bool shared) async {
    final userId = _userId;
    if (userId == null || state == shared) return;
    state = shared;
    try {
      await ref
          .read(sharedPreferencesProvider)
          .setBool(key(userId, teamId), shared);
    } on Object {
      // Not saved: this session still knows.
    }
  }
}

final teamLinkSharedProvider =
    NotifierProvider.family<TeamLinkShared, bool, int>(TeamLinkShared.new);

/// De checklist per team-id. Geen automatische retry: het scherm toont een
/// fout met "Opnieuw proberen".
final onboardingControllerProvider = AsyncNotifierProvider.autoDispose
    .family<OnboardingController, Onboarding, int>(
      OnboardingController.new,
      retry: (retryCount, error) => null,
    );
