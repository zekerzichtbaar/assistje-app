import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/cache_for.dart';
import '../../../core/auth/auth_controller.dart';
import '../data/hall_of_fame_repository.dart';
import '../data/models/hall_of_fame_models.dart';

/// Wat de Hall of Fame van één team nu weet.
class HallOfFameState {
  const HallOfFameState({
    required this.hallOfFame,
    this.selectedSeasonId,
    this.switching = false,
  });

  final HallOfFame hallOfFame;

  /// Het gekozen seizoen; `null` = het lopende (standaard van de server).
  final int? selectedSeasonId;

  /// De gekozen periode komt uit het antwoord (`period_id`, `null` = heel
  /// seizoen): een onbekende periode valt bij de server zo terug.
  int? get selectedPeriodId => hallOfFame.periodId;

  /// Loopt er een wissel (seizoen/periode) bij de server?
  final bool switching;

  HallOfFameState copyWith({HallOfFame? hallOfFame, bool? switching}) =>
      HallOfFameState(
        hallOfFame: hallOfFame ?? this.hallOfFame,
        selectedSeasonId: selectedSeasonId,
        switching: switching ?? this.switching,
      );
}

/// De Hall of Fame van team [teamId]: laden, verversen, seizoen en periode
/// kiezen. Acties geven de fout terug (of `null`); bij een fout blijft de
/// vorige stand in beeld.
class HallOfFameController extends AsyncNotifier<HallOfFameState> {
  HallOfFameController(this.teamId);

  final int teamId;

  HallOfFameRepository get _repository =>
      ref.read(hallOfFameRepositoryProvider);

  /// Number of the newest request. An older answer that arrives later is
  /// ignored, so tapping twice always ends on the last choice.
  int _request = 0;

  @override
  Future<HallOfFameState> build() async {
    ref.watch(authControllerProvider);
    ref.cacheFor(kScreenCacheDuration, refresh: refresh);
    ref.refreshOnAppResume(refresh: refresh);
    // A switch that still runs belongs to the previous session.
    _request++;
    final hallOfFame = await ref
        .watch(hallOfFameRepositoryProvider)
        .fetch(teamId);
    return HallOfFameState(hallOfFame: hallOfFame);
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
      final hallOfFame = await _repository.fetch(
        teamId,
        seasonId: current.selectedSeasonId,
        periodId: current.selectedPeriodId,
      );
      // Switched in the meantime: that request brings newer numbers.
      if (request != _request) return null;
      state = AsyncData(
        (state.value ?? current).copyWith(hallOfFame: hallOfFame),
      );
      return null;
    } on Object catch (error) {
      return error;
    }
  }

  /// Naar seizoen [seasonId]; de periode gaat terug naar het hele seizoen
  /// (periodes horen bij één seizoen).
  Future<Object?> selectSeason(int seasonId) {
    final current = state.value;
    if (current == null || current.hallOfFame.seasonId == seasonId) {
      _keepCurrent();
      return Future.value();
    }
    return _switch(seasonId, null);
  }

  /// Naar periode [periodId]; `null` = het hele seizoen.
  Future<Object?> selectPeriod(int? periodId) {
    final current = state.value;
    if (current == null || current.selectedPeriodId == periodId) {
      _keepCurrent();
      return Future.value();
    }
    return _switch(current.selectedSeasonId, periodId);
  }

  /// Back to what is already on screen: drop a switch that is still running.
  void _keepCurrent() {
    final current = state.value;
    if (current == null || !current.switching) return;
    _request++;
    state = AsyncData(current.copyWith(switching: false));
  }

  Future<Object?> _switch(int? seasonId, int? periodId) async {
    final request = ++_request;
    final current = state.value!;
    state = AsyncData(current.copyWith(switching: true));
    try {
      final hallOfFame = await _repository.fetch(
        teamId,
        seasonId: seasonId,
        periodId: periodId,
      );
      if (request != _request) return null;
      state = AsyncData(
        HallOfFameState(hallOfFame: hallOfFame, selectedSeasonId: seasonId),
      );
      return null;
    } on Object catch (error) {
      if (request != _request) return null;
      state = AsyncData((state.value ?? current).copyWith(switching: false));
      return error;
    }
  }
}

/// De Hall of Fame per team-id. Geen automatische retry: het scherm toont
/// een fout met "Opnieuw proberen".
final hallOfFameControllerProvider = AsyncNotifierProvider.autoDispose
    .family<HallOfFameController, HallOfFameState, int>(
      HallOfFameController.new,
      retry: (retryCount, error) => null,
    );
