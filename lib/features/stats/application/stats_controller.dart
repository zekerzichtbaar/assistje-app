import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/cache_for.dart';
import '../../../core/auth/auth_controller.dart';
import '../data/models/stats_models.dart';
import '../data/stats_repository.dart';

/// Welke tijd de statistieken beslaan: het seizoen, een badge-periode of
/// de laatste 5/10 wedstrijden (één keuze in de periodekiezer).
@immutable
class StatsScope {
  const StatsScope.window(this.window) : periodId = null;
  const StatsScope.period(int this.periodId) : window = StatsWindow.season;

  static const season = StatsScope.window(StatsWindow.season);

  final StatsWindow window;

  /// De gekozen badge-periode; `null` = geen (seizoen of laatste N).
  final int? periodId;

  @override
  bool operator ==(Object other) =>
      other is StatsScope &&
      other.window == window &&
      other.periodId == periodId;

  @override
  int get hashCode => Object.hash(window, periodId);
}

/// Wat het statistiekenscherm van één team nu weet.
class StatsState {
  const StatsState({
    required this.stats,
    this.window = StatsWindow.season,
    this.periodId,
    this.selectedSeasonId,
    this.switching = false,
  });

  final TeamStats stats;
  final StatsWindow window;

  /// De gekozen badge-periode (dan is [window] altijd het seizoen).
  final int? periodId;

  StatsScope get scope => periodId != null
      ? StatsScope.period(periodId!)
      : StatsScope.window(window);

  /// Het gekozen seizoen; `null` = het lopende (standaard van de server).
  final int? selectedSeasonId;

  /// Loopt er een wissel (venster/seizoen) bij de server?
  final bool switching;

  StatsState copyWith({TeamStats? stats, bool? switching}) => StatsState(
    stats: stats ?? this.stats,
    window: window,
    periodId: periodId,
    selectedSeasonId: selectedSeasonId,
    switching: switching ?? this.switching,
  );
}

/// De statistieken van team [teamId]: laden, verversen, venster en seizoen
/// kiezen. Acties geven de fout terug (of `null`), zodat het scherm hem kan
/// tonen; bij een fout blijft de vorige stand in beeld.
class StatsController extends AsyncNotifier<StatsState> {
  StatsController(this.teamId);

  final int teamId;

  StatsRepository get _repository => ref.read(statsRepositoryProvider);

  /// Number of the newest request. An older answer that arrives later is
  /// ignored, so tapping twice always ends on the last choice.
  int _request = 0;

  @override
  Future<StatsState> build() async {
    // Een andere gebruiker (uit- en weer inloggen) krijgt verse cijfers.
    ref.watch(authControllerProvider);
    ref.cacheFor(kScreenCacheDuration, refresh: refresh);
    ref.refreshOnAppResume(refresh: refresh);
    // A switch that still runs belongs to the previous session.
    _request++;
    final stats = await ref.watch(statsRepositoryProvider).fetchStats(teamId);
    return StatsState(
      stats: stats,
      window: StatsWindow.parse(stats.window),
      periodId: stats.periodId,
    );
  }

  /// Opnieuw laden met de huidige keuzes.
  Future<Object?> refresh() async {
    final current = state.value;
    if (current == null) {
      ref.invalidateSelf();
      try {
        await future;
        return null;
      } on Object catch (error) {
        return error;
      }
    }
    final request = _request;
    try {
      final stats = await _repository.fetchStats(
        teamId,
        window: current.window,
        seasonId: current.selectedSeasonId,
        periodId: current.periodId,
      );
      // Switched in the meantime: that request brings newer numbers.
      if (request != _request) return null;
      state = AsyncData((state.value ?? current).copyWith(stats: stats));
      return null;
    } on Object catch (error) {
      return error;
    }
  }

  /// Naar venster [window] (seizoen of laatste 5/10).
  Future<Object?> selectWindow(StatsWindow window) =>
      selectScope(StatsScope.window(window));

  /// Naar [scope]: het seizoen, een periode of de laatste 5/10.
  Future<Object?> selectScope(StatsScope scope) {
    final current = state.value;
    if (current == null || current.scope == scope) {
      _keepCurrent();
      return Future.value();
    }
    return _switch(scope, current.selectedSeasonId);
  }

  /// Naar seizoen [seasonId]. Periodes horen bij een seizoen: een gekozen
  /// periode valt terug op het hele seizoen.
  Future<Object?> selectSeason(int seasonId) {
    final current = state.value;
    if (current == null || current.stats.seasonId == seasonId) {
      _keepCurrent();
      return Future.value();
    }
    return _switch(StatsScope.window(current.window), seasonId);
  }

  /// Back to what is already on screen: drop a switch that is still running.
  void _keepCurrent() {
    final current = state.value;
    if (current == null || !current.switching) return;
    _request++;
    state = AsyncData(current.copyWith(switching: false));
  }

  Future<Object?> _switch(StatsScope scope, int? seasonId) async {
    final request = ++_request;
    final current = state.value!;
    state = AsyncData(current.copyWith(switching: true));
    try {
      final stats = await _repository.fetchStats(
        teamId,
        window: scope.window,
        seasonId: seasonId,
        periodId: scope.periodId,
      );
      if (request != _request) return null;
      state = AsyncData(
        StatsState(
          stats: stats,
          window: scope.window,
          // Wat de server werkelijk gebruikte (een onbekende periode valt
          // terug op het seizoen).
          periodId: stats.periodId,
          selectedSeasonId: seasonId,
        ),
      );
      return null;
    } on Object catch (error) {
      if (request != _request) return null;
      state = AsyncData((state.value ?? current).copyWith(switching: false));
      return error;
    }
  }
}

/// De statistieken per team-id. Geen automatische retry: het scherm toont
/// een fout met "Opnieuw proberen".
final statsControllerProvider = AsyncNotifierProvider.autoDispose
    .family<StatsController, StatsState, int>(
      StatsController.new,
      retry: (retryCount, error) => null,
    );
