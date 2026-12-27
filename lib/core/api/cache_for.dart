import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show KeepAliveLink;

/// Native gevoel voor `autoDispose`-providers: bewaar de data nog even nadat
/// het laatste scherm hem loslaat.
///
/// Kom je binnen [duration] terug (weer naar dezelfde wedstrijd, speler,
/// instellingen), dan staat de bewaarde stand er meteen, zonder skeleton.
/// Is die ouder dan [staleAfter], dan ververst de provider stil op de
/// achtergrond: de schermen lezen `async.value` eerst, dus de oude stand
/// blijft staan tot de nieuwe binnen is.
///
/// Roep het aan bovenin `build` (ook na een rebuild: de keep-alive hoort bij
/// één build).
///
/// Give [refresh] (the controller's own) when a rebuild would lose something
/// the user chose, such as a period: it reloads with the current choices.
///
/// Bewust zonder timers: verlopen data wordt opgeruimd zodra een volgend
/// scherm iets loslaat. Zo blijft er nooit een timer hangen (ook niet in
/// widgettests) en kost het niets zolang je nergens heen gaat.
extension CacheForRef on Ref {
  void cacheFor(
    Duration duration, {
    Duration staleAfter = const Duration(seconds: 30),
    Future<Object?> Function()? refresh,
  }) {
    final entry = _Parked(keepAlive(), duration);
    var loadedAt = cacheClock();
    var disposed = false;

    onCancel(() {
      _sweepSoon();
      entry.since = cacheClock();
      _parked.add(entry);
    });
    onResume(() {
      _parked.remove(entry);
      if (cacheClock().difference(loadedAt) >= staleAfter) {
        // Niet midden in de `watch` van het scherm invalideren.
        scheduleMicrotask(() {
          if (disposed) return;
          if (refresh == null) return invalidateSelf();
          loadedAt = cacheClock();
          unawaited(refresh());
        });
      }
    });
    onDispose(() {
      disposed = true;
      _parked.remove(entry);
    });
  }

  /// Refetches quietly when the app comes back to the foreground and this
  /// build is older than [staleAfter]. On screen: right away; otherwise once
  /// a screen looks at it again. Call it in `build`, like [cacheFor].
  ///
  /// With [refresh] it only acts for a screen that is showing; [cacheFor] with
  /// the same [refresh] takes care of the others once they are opened.
  void refreshOnAppResume({
    Duration staleAfter = const Duration(minutes: 1),
    Future<Object?> Function()? refresh,
  }) {
    var loadedAt = cacheClock();
    var watched = true;
    if (refresh != null) {
      onCancel(() => watched = false);
      onResume(() => watched = true);
    }
    void check() {
      if (cacheClock().difference(loadedAt) < staleAfter) return;
      if (refresh == null) return invalidateSelf();
      if (!watched) return;
      loadedAt = cacheClock();
      unawaited(refresh());
    }

    _resumeChecks.add(check);
    onDispose(() => _resumeChecks.remove(check));
  }
}

/// The app is back in the foreground: see [CacheForRef.refreshOnAppResume].
void notifyAppResumed() {
  for (final check in [..._resumeChecks]) {
    check();
  }
}

final Set<void Function()> _resumeChecks = {};

/// Standaard bewaartermijn voor detailschermen.
const kScreenCacheDuration = Duration(minutes: 5);

/// Klok voor de bewaartermijn (te vervangen in tests).
@visibleForTesting
DateTime Function() cacheClock = DateTime.now;

/// Ruimt nu alle verlopen bewaarde providers op (ook voor tests).
@visibleForTesting
void sweepExpiredCache() {
  final now = cacheClock();
  final expired = [
    for (final entry in _parked)
      if (now.difference(entry.since) >= entry.ttl) entry,
  ];
  for (final entry in expired) {
    _parked.remove(entry);
    entry.link.close();
  }
}

/// Providers die niemand meer bekijkt maar die nog bewaard worden.
final Set<_Parked> _parked = {};

void _sweepSoon() => scheduleMicrotask(sweepExpiredCache);

class _Parked {
  _Parked(this.link, this.ttl);

  final KeepAliveLink link;
  final Duration ttl;
  DateTime since = DateTime.now();
}
