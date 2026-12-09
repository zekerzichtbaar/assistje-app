import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/theme_providers.dart';

/// Of Daan al naar het rugnummer vroeg (en je het invulde of wegklikte), per
/// gebruiker en team, lokaal op dit toestel. Zolang dat niet zo is, kijkt de
/// agenda in je profiel of je nog geen nummer hebt.
class ShirtNumberAskStore {
  ShirtNumberAskStore(this._prefs);

  final SharedPreferences _prefs;

  /// Ook in het geheugen: lukt opslaan niet, dan blijft het kaartje deze
  /// sessie toch weg.
  final Set<String> _doneThisSession = {};

  static String key(int userId, int teamId) =>
      'profile.shirt_ask_done.$userId.$teamId';

  bool isDone(int userId, int teamId) =>
      _doneThisSession.contains(key(userId, teamId)) ||
      (_prefs.getBool(key(userId, teamId)) ?? false);

  Future<void> markDone(int userId, int teamId) async {
    _doneThisSession.add(key(userId, teamId));
    await _prefs.setBool(key(userId, teamId), true);
  }
}

final shirtNumberAskStoreProvider = Provider<ShirtNumberAskStore>(
  (ref) => ShirtNumberAskStore(ref.watch(sharedPreferencesProvider)),
);
