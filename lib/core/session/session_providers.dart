import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/cache_for.dart';
import '../auth/auth_controller.dart';
import '../offline/offline_store.dart';
import '../theme/team_color.dart';
import '../theme/theme_providers.dart';
import 'me_repository.dart';
import 'models/me.dart';
import 'models/team_membership.dart';

/// De bootstrap uit `/me`; `null` zolang niemand is ingelogd. Laadt opnieuw
/// bij elke wissel van [authControllerProvider].
///
/// Geen automatische retry: een fout toont een scherm met "Opnieuw proberen".
final meProvider = AsyncNotifierProvider<MeNotifier, Me?>(
  MeNotifier.new,
  retry: (retryCount, error) => null,
);

class MeNotifier extends AsyncNotifier<Me?> {
  DateTime? _fetchedAt;

  /// Telt elke [build]: een stille verversing die nog onderweg was toen je
  /// uitlogde of wisselde, telt dan niet meer mee.
  int _generation = 0;
  Future<bool>? _refreshing;

  @override
  Future<Me?> build() async {
    final generation = ++_generation;
    _refreshing = null;
    _fetchedAt = null;
    final status = ref.watch(authControllerProvider);
    if (status != AuthStatus.signedIn) return null;
    final store = ref.watch(offlineStoreProvider);
    final session = store.session;
    void loaded(Me me) {
      if (generation != _generation) return;
      _fetchedAt = meClock();
      _keepCopy(me, session);
    }

    final result = await freshOrCopy(
      ref.watch(meRepositoryProvider).fetch(),
      // Only to open the app with: after that, reloading means fresh or not.
      copy: state.value == null ? store.read(_copyName, Me.fromJson) : null,
      onLate: (me) {
        if (!ref.mounted || generation != _generation) return;
        loaded(me);
        state = AsyncData(me);
      },
    );
    final copyFrom = result.at;
    if (copyFrom == null) {
      loaded(result.value);
    } else if (generation == _generation) {
      _fetchedAt = copyFrom;
    }
    return result.value;
  }

  static const String _copyName = 'me';

  /// Keeps [me] for a start without internet, and drops the agendas of teams
  /// you are no longer in.
  void _keepCopy(Me me, int session) {
    final store = ref.read(offlineStoreProvider);
    if (session != store.session) return;
    store
      ..save(_copyName, me.toJson(), session: session, at: meClock())
      ..keepOnly({
        _copyName,
        for (final membership in me.teams)
          agendaCopyName(me.user.id, membership.team.id),
      });
  }

  /// Haalt `/me` opnieuw op zonder dat het scherm er iets van merkt: geen
  /// laadstand, en bij een fout blijft staan wat er stond. `true` = gelukt.
  ///
  /// Rollen, teams en functies veranderen ook buiten deze app (de trainer zet
  /// iets aan, je wordt aan een team toegevoegd). Met [ifOlderThan] alleen als
  /// de gegevens ouder zijn dan dat.
  Future<bool> refreshQuietly({Duration ifOlderThan = Duration.zero}) {
    final fetchedAt = _fetchedAt;
    if (fetchedAt == null) {
      // Failed to load: try again behind the error screen. Signed out or still
      // loading: that is up to `build`.
      return state.hasError && !state.isLoading
          ? _refreshing ??= _refresh(_generation)
          : Future.value(false);
    }
    if (meClock().difference(fetchedAt) < ifOlderThan) {
      return Future.value(false);
    }
    return _refreshing ??= _refresh(_generation);
  }

  Future<bool> _refresh(int generation) async {
    final session = ref.read(offlineStoreProvider).session;
    try {
      final me = await ref.read(meRepositoryProvider).fetch();
      if (!ref.mounted || generation != _generation) return false;
      _fetchedAt = meClock();
      _keepCopy(me, session);
      state = AsyncData(me);
      return true;
    } on Object {
      return false;
    } finally {
      if (generation == _generation) _refreshing = null;
    }
  }
}

/// The agenda copy of one account in one team ([OfflineStore]).
String agendaCopyName(int userId, int teamId) => 'agenda-$userId-$teamId';

/// Klok voor de leeftijd van `/me` (te vervangen in tests).
@visibleForTesting
DateTime Function() meClock = DateTime.now;

/// Hoe oud `/me` mag zijn als je terugkomt in de app.
const Duration meResumeMaxAge = Duration(minutes: 1);

/// Ververst `/me` en de schermen met `refreshOnAppResume` stil als de app weer
/// naar voren komt; `AssistjeApp` houdt hem aan.
final meResumeSyncProvider = Provider<void>((ref) {
  final lifecycle = AppLifecycleListener(
    onResume: () {
      unawaited(
        ref
            .read(meProvider.notifier)
            .refreshQuietly(ifOlderThan: meResumeMaxAge),
      );
      notifyAppResumed();
    },
  );
  ref.onDispose(lifecycle.dispose);
});

/// Het gekozen team-id, bewaard in shared_preferences zodat de app na een
/// herstart bij hetzelfde team opent.
class CurrentTeamIdNotifier extends Notifier<int?> {
  static const String storageKey = 'current_team_id';

  @override
  int? build() => ref.read(sharedPreferencesProvider).getInt(storageKey);

  /// Wisselt van team (zonder roundtrip: alles staat al in `/me`).
  Future<void> select(int teamId) async {
    state = teamId;
    final teams = ref.read(meProvider).value?.teams ?? const [];
    for (final membership in teams) {
      if (membership.team.id == teamId) {
        ref
            .read(teamColorProvider.notifier)
            .set(membership.team.primaryColor ?? TeamColor.fallbackHex);
      }
    }
    await ref.read(sharedPreferencesProvider).setInt(storageKey, teamId);
  }

  /// Opens a team you just became part of (join, sign-up): if `/me` does not
  /// know it yet, fetch that again first. `false` = this account is not in it,
  /// and nothing changes. An error from `/me` propagates.
  Future<bool> enter(int teamId) async {
    bool knows(Me? me) => me?.teams.any((m) => m.team.id == teamId) ?? false;
    var me = await ref.read(meProvider.future);
    if (!knows(me)) {
      ref.invalidate(meProvider);
      me = await ref.read(meProvider.future);
    }
    if (!knows(me)) return false;
    await select(teamId);
    return true;
  }
}

final currentTeamIdProvider = NotifierProvider<CurrentTeamIdNotifier, int?>(
  CurrentTeamIdNotifier.new,
);

/// Het actieve team: het bewaarde team als de gebruiker daar nog lid van is,
/// anders het eerste. `null` = (nog) geen `/me` of geen teams.
///
/// Rol, abilities en features voor de navigatie komen hier vandaan.
final currentMembershipProvider = Provider<TeamMembership?>((ref) {
  final teams = ref.watch(meProvider).value?.teams;
  if (teams == null || teams.isEmpty) return null;
  final selected = ref.watch(currentTeamIdProvider);
  for (final membership in teams) {
    if (membership.team.id == selected) return membership;
  }
  return teams.first;
});

/// Houdt [teamColorProvider] gelijk aan het actieve team (standaardkleur als
/// er geen team is). `AssistjeApp` houdt deze provider actief.
final teamColorSyncProvider = Provider<void>((ref) {
  ref.listen<TeamMembership?>(currentMembershipProvider, (previous, next) {
    final hex = next?.team.primaryColor ?? TeamColor.fallbackHex;
    if (ref.read(teamColorProvider) != hex) {
      ref.read(teamColorProvider.notifier).set(hex);
    }
  });
});
