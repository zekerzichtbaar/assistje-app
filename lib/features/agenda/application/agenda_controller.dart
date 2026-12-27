import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/cache_for.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/offline/offline_store.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/store/review_prompt.dart';
import '../data/agenda_repository.dart';
import '../data/models/agenda_models.dart';

/// Wat de agenda van één team op dit moment weet.
class AgendaState {
  const AgendaState({
    required this.data,
    required this.meta,
    this.limit = AgendaRepository.pageSize,
    this.loadingMore = false,
    this.copyFrom,
  });

  final AgendaData data;
  final AgendaMeta meta;

  /// Het venster dat de server nu per tabblad stuurt (`?limit=`).
  final int limit;

  /// Loopt er een ronde "Nog 30 tonen" bij de server?
  final bool loadingMore;

  /// Set when this is the copy on this device instead of what the server says
  /// now: the moment it was fetched.
  final DateTime? copyFrom;

  AgendaState copyWith({
    AgendaData? data,
    AgendaMeta? meta,
    int? limit,
    bool? loadingMore,
  }) => AgendaState(
    data: data ?? this.data,
    meta: meta ?? this.meta,
    limit: limit ?? this.limit,
    loadingMore: loadingMore ?? this.loadingMore,
    copyFrom: copyFrom,
  );

  /// Hoeveel events er in totaal in Aankomend/Verleden staan.
  int get upcomingTotal => meta.upcomingTotal < data.upcoming.length
      ? data.upcoming.length
      : meta.upcomingTotal;
  int get pastTotal =>
      meta.pastTotal < data.past.length ? data.past.length : meta.pastTotal;
}

/// Uitkomst van een RSVP-tik.
sealed class RsvpOutcome {
  const RsvpOutcome();
}

/// Opgeslagen (de optimistische stand blijft staan).
final class RsvpSaved extends RsvpOutcome {
  const RsvpSaved(this.status);

  final AttendanceStatus status;
}

/// Je tikte op het antwoord dat je al had: er verandert niets.
final class RsvpUnchanged extends RsvpOutcome {
  const RsvpUnchanged();
}

/// Er hoort eerst een reden bij (team-feature `absence_reason`, of de
/// server zei `422` met `errors.reason`). Vraag hem en probeer opnieuw met
/// [option] + reden.
final class RsvpNeedsReason extends RsvpOutcome {
  const RsvpNeedsReason(this.option, {this.message});

  /// Het antwoord waarop getikt is (`absent` of `nonplay`).
  final AttendanceStatus option;
  final String? message;
}

/// Mislukt; de stand is teruggedraaid.
final class RsvpFailed extends RsvpOutcome {
  const RsvpFailed(this.error);

  final Object error;

  /// Laravels `message`, als die er was (bv. "De aanvang is geweest.").
  String? get message => switch (error) {
    final ApiException e => e.message,
    _ => null,
  };
}

/// De optimistische stand van [event] na jouw antwoord [status], met de
/// tellers verschoven zoals de server het straks terugrekent (zie `Row` in
/// de PWA): een gast verschuift de gast-teller, een speler de breuk én de
/// spelers-telling, staf alleen de breuk, een toeschouwer (`me == null`)
/// niets.
AgendaEvent applyOwnRsvp(
  AgendaEvent event,
  AttendanceStatus status,
  AgendaMe? me,
) {
  final previous = event.myStatus;
  final isGuest = me?.isGuest ?? false;
  final isPlayer = me != null && !isGuest;
  return event.copyWith(
    myStatus: status,
    counts: isPlayer ? event.counts.shift(previous, status) : event.counts,
    playerCounts: isPlayer && !me.isStaff
        ? event.effectivePlayerCounts.shift(previous, status)
        : event.playerCounts,
    guestCounts: isGuest
        ? event.guestCounts.shift(previous, status)
        : event.guestCounts,
  );
}

/// De agenda van team [teamId]: laden, verversen, bijladen en je eigen RSVP
/// (optimistisch, met terugdraaien bij een fout).
class AgendaController extends AsyncNotifier<AgendaState> {
  AgendaController(this.teamId);

  final int teamId;

  AgendaRepository get _repository => ref.read(agendaRepositoryProvider);

  /// The window to ask for; survives a rebuild, so a quiet refresh never
  /// shortens the list.
  int _limit = AgendaRepository.pageSize;

  /// Counts fetches and answers: a response that was overtaken is dropped.
  int _seq = 0;

  /// Answers still being saved.
  int _writes = 0;

  @override
  Future<AgendaState> build() async {
    // Een andere gebruiker (uit- en weer inloggen) krijgt een verse agenda.
    ref.watch(authControllerProvider);
    ref.keepAlive();
    ref.refreshOnAppResume();
    final opened = ref.read(openedEventTeamsProvider)..remove(teamId);
    ref.onResume(() {
      // Back from an event; a mere tab switch does not refetch.
      if (!opened.remove(teamId)) return;
      // Not in the middle of the screen's own `watch`.
      scheduleMicrotask(() {
        if (ref.mounted) ref.invalidateSelf();
      });
    });
    final seq = ++_seq;
    final limit = _limit;
    final store = ref.watch(offlineStoreProvider);
    final session = store.session;
    final result = await freshOrCopy(
      ref.watch(agendaRepositoryProvider).fetch(teamId, limit: limit),
      copy: state.value == null ? _readCopy(store) : null,
      onLate: (page) {
        if (!ref.mounted || seq != _seq) return;
        _show(page, limit, session);
      },
    );
    if (seq != _seq || _writes > 0) {
      // You answered in the meantime: keep that, [rsvp] refreshes afterwards.
      final current = ref.mounted ? state.value : null;
      if (current != null) return current;
    }
    final page = result.value;
    final loaded = AgendaState(
      data: page.data,
      meta: page.meta,
      limit: limit,
      copyFrom: result.at,
    );
    if (ref.mounted && loaded.copyFrom == null) _keepCopy(loaded, session);
    return loaded;
  }

  /// `null` as long as it is not certain who is logged in: while `/me` reloads
  /// after a switch of accounts, it still holds the previous person.
  String? get _copyName => switch (ref.read(meProvider)) {
    AsyncData(:final value?, isLoading: false) => agendaCopyName(
      value.user.id,
      teamId,
    ),
    _ => null,
  };

  ({AgendaPage value, DateTime at})? _readCopy(OfflineStore store) {
    final name = _copyName;
    if (name == null) return null;
    return store.read(name, (body) {
      final data = AgendaData.fromJson(body['data'] as Map<String, dynamic>);
      return AgendaPage(
        data: data.copyWith(
          // A clock that keeps running on an old score says nothing, and
          // without the clock the score would read as the final one.
          upcoming: [
            for (final e in data.upcoming)
              e.isLive
                  ? e.copyWith(live: null, homeScore: null, awayScore: null)
                  : e,
          ],
        ),
        meta: AgendaMeta.fromJson(body['meta'] as Map<String, dynamic>),
      );
    });
  }

  void _keepCopy(AgendaState shown, int session) {
    final name = _copyName;
    if (name == null) return;
    ref
        .read(offlineStoreProvider)
        .save(
          name,
          {
            // The feed address opens the agenda without logging in: not on disk.
            'data': shown.data.copyWith(agendaFeedUrl: null).toJson(),
            'meta': shown.meta.toJson(),
          },
          session: session,
          at: shown.copyFrom ?? DateTime.now(),
        );
  }

  void _show(AgendaPage page, int limit, int session) {
    final shown = AgendaState(
      data: page.data,
      meta: page.meta,
      limit: limit,
      loadingMore: state.value?.loadingMore ?? false,
    );
    state = AsyncData(shown);
    _keepCopy(shown, session);
  }

  /// Opnieuw laden met het huidige venster. Met data in beeld blijft die
  /// staan bij een fout; de fout komt terug zodat het scherm hem kan melden.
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
    // [rsvp] refreshes once the last answer is saved.
    if (_writes > 0) return null;
    final seq = ++_seq;
    final limit = _limit;
    final session = ref.read(offlineStoreProvider).session;
    try {
      final page = await _repository.fetch(teamId, limit: limit);
      if (seq != _seq || state.value == null) return null;
      _show(page, limit, session);
      return null;
    } on Object catch (error) {
      return error;
    }
  }

  /// Vraagt de server om [AgendaRepository.pageSize] events meer per
  /// tabblad. Geeft de fout terug als het mislukt.
  Future<Object?> loadMore() async {
    final current = state.value;
    if (current == null || current.loadingMore) return null;
    _limit = current.limit + AgendaRepository.pageSize;
    state = AsyncData(current.copyWith(loadingMore: true));
    final error = await refresh();
    if (error != null) _limit = current.limit;
    final latest = state.value;
    if (latest != null) state = AsyncData(latest.copyWith(loadingMore: false));
    return error;
  }

  /// Je eigen antwoord op event [eventId] na een tik op [status]. Tikken op
  /// het antwoord dat er al staat doet niets, ook niet tijdens het opslaan:
  /// dubbel tikken mag je aanmelding niet weghalen.
  ///
  /// [askReasonFirst]: het team heeft `absence_reason` aan, dus bij afwezig
  /// of kijken eerst een reden vragen (zonder iets te versturen).
  Future<RsvpOutcome> rsvp(
    int eventId,
    AttendanceStatus status, {
    String? reason,
    bool askReasonFirst = false,
  }) async {
    final current = state.value;
    final before = current == null ? null : _find(current.data, eventId);
    if (current == null || before == null) {
      return const RsvpFailed(NotFoundException());
    }

    if (status == before.myStatus) return const RsvpUnchanged();
    if (askReasonFirst && reason == null && status.needsReason) {
      return RsvpNeedsReason(status);
    }

    _seq++;
    _writes++;
    final session = ref.read(offlineStoreProvider).session;
    _replace(applyOwnRsvp(before, status, current.data.me));
    try {
      await _repository.setAttendance(
        teamId,
        eventId,
        status,
        reason: status.needsReason ? reason : null,
      );
      if (status == AttendanceStatus.present) {
        unawaited(ref.read(reviewPromptProvider).positiveMoment());
      }
      final answered = state.value;
      if (answered != null) _keepCopy(answered, session);
      return RsvpSaved(status);
    } on ValidationException catch (error) {
      _replace(before);
      final reasonError = error.fieldError('reason');
      if (reasonError != null && status.needsReason) {
        return RsvpNeedsReason(status, message: reasonError);
      }
      return RsvpFailed(error);
    } on Object catch (error) {
      _replace(before);
      return RsvpFailed(error);
    } finally {
      // The real counts, quietly.
      if (--_writes == 0) unawaited(refresh());
    }
  }

  static AgendaEvent? _find(AgendaData data, int eventId) {
    for (final e in data.upcoming) {
      if (e.id == eventId) return e;
    }
    for (final e in data.past) {
      if (e.id == eventId) return e;
    }
    return null;
  }

  void _replace(AgendaEvent event) {
    final current = state.value;
    if (current == null) return;
    List<AgendaEvent> swap(List<AgendaEvent> list) => [
      for (final e in list) e.id == event.id ? event : e,
    ];
    state = AsyncData(
      current.copyWith(
        data: current.data.copyWith(
          upcoming: swap(current.data.upcoming),
          past: swap(current.data.past),
        ),
      ),
    );
  }
}

/// Teams with an event page opened since their agenda was last loaded.
final openedEventTeamsProvider = Provider<Set<int>>((ref) => {});

/// De agenda per team-id. Geen automatische retry: het scherm toont een fout
/// met "Opnieuw proberen".
final agendaControllerProvider = AsyncNotifierProvider.autoDispose
    .family<AgendaController, AgendaState, int>(
      AgendaController.new,
      retry: (retryCount, error) => null,
    );
