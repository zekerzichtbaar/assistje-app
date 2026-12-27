import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/cache_for.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/session/models/team_membership.dart';
import '../../../core/session/session_providers.dart';
import '../data/models/notification_models.dart';
import '../data/notifications_repository.dart';

/// Wat de inbox van één team op dit moment weet.
class NotificationsState {
  const NotificationsState({
    required this.items,
    this.page = 1,
    this.lastPage = 1,
    this.total = 0,
    this.unreadCount = 0,
    this.loadingMore = false,
  });

  final List<AppNotification> items;

  /// De laatst geladen pagina.
  final int page;
  final int lastPage;
  final int total;
  final int unreadCount;

  /// Loopt er een volgende pagina bij de server?
  final bool loadingMore;

  /// Zijn er nog oudere meldingen bij de server?
  bool get hasMore => page < lastPage;

  NotificationsState copyWith({
    List<AppNotification>? items,
    int? page,
    int? lastPage,
    int? total,
    int? unreadCount,
    bool? loadingMore,
  }) => NotificationsState(
    items: items ?? this.items,
    page: page ?? this.page,
    lastPage: lastPage ?? this.lastPage,
    total: total ?? this.total,
    unreadCount: unreadCount ?? this.unreadCount,
    loadingMore: loadingMore ?? this.loadingMore,
  );
}

/// De inbox van team [teamId]: laden, verversen, doorbladeren (`?page=`),
/// als gelezen markeren (één of alles) en weghalen (één of alles) — alles optimistisch, met
/// terugdraaien bij een fout. Methodes geven de fout terug (of `null`).
///
/// Na een geslaagde wijziging wordt [meProvider] ververst, zodat
/// `unread_notifications_count` (de bel) meeloopt.
class NotificationsController extends AsyncNotifier<NotificationsState> {
  NotificationsController(this.teamId);

  final int teamId;

  /// Wat er nu in beeld is; `null` als deze provider al weg is.
  NotificationsState? get _current => ref.mounted ? state.value : null;

  NotificationsRepository get _repository =>
      ref.read(notificationsRepositoryProvider);

  /// How many pages are loaded: a quiet refresh fetches as many again, so the
  /// list does not jump.
  int _pages = 1;

  /// Counts your own changes: a list fetched before one is fetched again.
  int _writeSeq = 0;

  @override
  Future<NotificationsState> build() async {
    // Andere gebruiker = verse inbox.
    ref.watch(authControllerProvider);
    // Every time you open it: the previous list right away, then the new one.
    ref.cacheFor(kScreenCacheDuration, staleAfter: Duration.zero);
    ref.refreshOnAppResume();
    final repository = ref.watch(notificationsRepositoryProvider);
    NotificationsState loaded;
    int seq;
    do {
      seq = _writeSeq;
      loaded = _fromPage(await repository.fetch(teamId));
      while (loaded.page < _pages && loaded.hasMore) {
        loaded = _append(
          loaded,
          await repository.fetch(teamId, page: loaded.page + 1),
        );
      }
    } while (ref.mounted && seq != _writeSeq);
    if (ref.mounted) _syncBell(loaded.unreadCount);
    return loaded;
  }

  /// The bell counts from `/me`; refresh that when the list says otherwise.
  void _syncBell(int unread) {
    final teams = ref.read(meProvider).value?.teams;
    for (final m in teams ?? const <TeamMembership>[]) {
      if (m.team.id == teamId && m.unreadNotificationsCount != unread) {
        unawaited(ref.read(meProvider.notifier).refreshQuietly());
      }
    }
  }

  /// [page] onder [current], zonder dubbele id's.
  static NotificationsState _append(
    NotificationsState current,
    NotificationsPage page,
  ) {
    final seen = {for (final n in current.items) n.id};
    return current.copyWith(
      items: [
        ...current.items,
        for (final n in page.items)
          if (!seen.contains(n.id)) n,
      ],
      page: page.meta.currentPage,
      lastPage: page.meta.lastPage,
      total: page.meta.total,
      unreadCount: page.meta.unreadCount,
      loadingMore: false,
    );
  }

  static NotificationsState _fromPage(NotificationsPage page) =>
      NotificationsState(
        items: page.items,
        page: page.meta.currentPage,
        lastPage: page.meta.lastPage,
        total: page.meta.total,
        unreadCount: page.meta.unreadCount,
      );

  /// Opnieuw vanaf pagina 1. Met data in beeld blijft die staan bij een
  /// fout; de fout komt terug zodat het scherm hem kan melden.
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
    try {
      final page = await _repository.fetch(teamId);
      if (!ref.mounted) return null;
      _pages = 1;
      state = AsyncData(_fromPage(page));
      _syncBell(page.meta.unreadCount);
      return null;
    } on Object catch (error) {
      return error;
    }
  }

  /// Haalt de volgende pagina op en plakt hem eronder (dubbele id's — door
  /// nieuwe of weggehaalde meldingen schuift de paginering — vallen weg).
  Future<Object?> loadMore() async {
    final current = state.value;
    if (current == null || current.loadingMore || !current.hasMore) {
      return null;
    }
    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final page = await _repository.fetch(teamId, page: current.page + 1);
      if (!ref.mounted) return null;
      final loaded = _append(state.value ?? current, page);
      _pages = loaded.page;
      state = AsyncData(loaded);
      return null;
    } on Object catch (error) {
      final latest = _current;
      if (latest != null) {
        state = AsyncData(latest.copyWith(loadingMore: false));
      }
      return error;
    }
  }

  /// Markeert melding [id] als gelezen. Al gelezen = niets te doen.
  Future<Object?> markRead(String id) async {
    final current = state.value;
    final before = current == null ? null : _find(current, id);
    if (current == null || before == null) return const NotFoundException();
    if (before.read) return null;

    _writeSeq++;
    _replace(
      before.copyWith(read: true, readAt: DateTime.now()),
      unreadDelta: -1,
    );
    try {
      final result = await _repository.markRead(teamId, id);
      final latest = _current;
      if (latest != null) {
        state = AsyncData(
          latest.copyWith(
            items: [
              for (final n in latest.items)
                n.id == id ? result.notification : n,
            ],
            unreadCount: result.unreadCount ?? latest.unreadCount,
          ),
        );
      }
      _refreshBell();
      return null;
    } on Object catch (error) {
      final latest = _current;
      // Alleen terugzetten als de melding er nog (als gelezen) staat.
      if (latest != null && (_find(latest, id)?.read ?? false)) {
        _replace(before, unreadDelta: 1);
      }
      return error;
    }
  }

  /// Markeert alle meldingen van dit team als gelezen.
  Future<Object?> markAllRead() async {
    final current = state.value;
    if (current == null) return null;
    final now = DateTime.now();
    _writeSeq++;
    state = AsyncData(
      current.copyWith(
        items: [
          for (final n in current.items)
            n.read ? n : n.copyWith(read: true, readAt: now),
        ],
        unreadCount: 0,
      ),
    );
    try {
      final unread = await _repository.markAllRead(teamId);
      final latest = _current;
      if (latest != null) {
        state = AsyncData(latest.copyWith(unreadCount: unread));
      }
      _refreshBell();
      return null;
    } on Object catch (error) {
      final latest = _current;
      if (latest == null) return error;
      final previous = {for (final n in current.items) n.id: n};
      state = AsyncData(
        latest.copyWith(
          items: [for (final n in latest.items) previous[n.id] ?? n],
          unreadCount: current.unreadCount,
        ),
      );
      return error;
    }
  }

  /// Haalt melding [id] weg. Hij verdwijnt meteen uit de lijst (zodat een
  /// veeg klopt) en komt op zijn plek terug als de server weigert.
  Future<Object?> delete(String id) async {
    final current = state.value;
    if (current == null) return const NotFoundException();
    final index = current.items.indexWhere((n) => n.id == id);
    if (index < 0) return const NotFoundException();
    final removed = current.items[index];
    _writeSeq++;

    state = AsyncData(
      current.copyWith(
        items: [...current.items]..removeAt(index),
        total: current.total > 0 ? current.total - 1 : 0,
        unreadCount: _clampUnread(current.unreadCount, removed.read ? 0 : -1),
      ),
    );
    try {
      await _repository.delete(teamId, id);
      _refreshBell();
      return null;
    } on Object catch (error) {
      final latest = _current;
      if (latest != null && !latest.items.any((n) => n.id == id)) {
        final items = [...latest.items];
        items.insert(index.clamp(0, items.length), removed);
        state = AsyncData(
          latest.copyWith(
            items: items,
            total: latest.total + 1,
            unreadCount: latest.unreadCount + (removed.read ? 0 : 1),
          ),
        );
      }
      return error;
    }
  }

  /// Maakt de inbox van dit team leeg. De lijst is meteen leeg; bij een
  /// fout komt alles (met paginering en telling) terug zoals het stond.
  Future<Object?> deleteAll() async {
    final current = state.value;
    if (current == null) return null;
    _writeSeq++;
    state = AsyncData(
      current.copyWith(
        items: const [],
        page: 1,
        lastPage: 1,
        total: 0,
        unreadCount: 0,
      ),
    );
    try {
      await _repository.deleteAll(teamId);
      _refreshBell();
      return null;
    } on Object catch (error) {
      if (ref.mounted) state = AsyncData(current);
      return error;
    }
  }

  void _refreshBell() {
    if (ref.mounted) ref.invalidate(meProvider);
  }

  static AppNotification? _find(NotificationsState state, String id) {
    for (final n in state.items) {
      if (n.id == id) return n;
    }
    return null;
  }

  static int _clampUnread(int count, int delta) {
    final next = count + delta;
    return next < 0 ? 0 : next;
  }

  void _replace(AppNotification notification, {int unreadDelta = 0}) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        items: [
          for (final n in current.items)
            n.id == notification.id ? notification : n,
        ],
        unreadCount: _clampUnread(current.unreadCount, unreadDelta),
      ),
    );
  }
}

/// De inbox per team-id; nog even bewaard na het sluiten (`cacheFor`), en weg
/// na uitloggen of wisselen van gebruiker. Geen automatische retry: het
/// scherm toont een fout met "Opnieuw proberen".
final notificationsControllerProvider = AsyncNotifierProvider.autoDispose
    .family<NotificationsController, NotificationsState, int>(
      NotificationsController.new,
      retry: (retryCount, error) => null,
    );
