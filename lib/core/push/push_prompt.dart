import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../session/session_providers.dart';
import '../theme/theme_providers.dart';
import 'push_controller.dart';
import 'push_messaging.dart';

/// Wanneer de app om pushtoestemming vraagt: nooit koud, altijd na een
/// uitleg van Daan in de app (`offerPush`). Dat gebeurt eenmalig op een
/// logisch moment: nadat de trainer de teamlink deelde op "Aan de slag", of
/// na de eerste aan- of afmelding voor een event.
///
/// Alleen als push hier werkt (Firebase geconfigureerd, ingelogd), het geen
/// demoteam is, er nog niets besloten is en de app het op dit toestel nog
/// niet eerder vroeg ([askedKey]). Al gegeven of geweigerde toestemming
/// blijft zo. Een fout is nooit erg: dan wordt er gewoon niets gevraagd.
class PushPrompt {
  PushPrompt(this._ref);

  final Ref _ref;

  /// Per toestel: de OS-toestemming is dat ook.
  static const String askedKey = 'push.permission_asked';

  SharedPreferences get _prefs => _ref.read(sharedPreferencesProvider);
  PushController? get _controller => _ref.read(pushControllerProvider);

  /// Mag de app nu uitleggen en om toestemming vragen?
  Future<bool> shouldOffer() async {
    try {
      final controller = _controller;
      if (controller == null || !controller.isActive) return false;
      if (_ref.read(currentMembershipProvider)?.team.isDemo ?? true) {
        return false;
      }
      if (_prefs.getBool(askedKey) ?? false) return false;
      final status = await controller.permissionStatus();
      return status == PushPermissionStatus.undecided;
    } on Object {
      return false;
    }
  }

  /// Loopt er al een [claimOffer] of gaf die al `true`? Synchroon gezet,
  /// vóór de asynchrone check, zodat twee snelle aanroepen niet allebei
  /// doorkomen.
  bool _claimed = false;

  /// Als [shouldOffer]: meteen op "gevraagd" zetten (zodat de uitleg ook
  /// bij twee snelle tikken maar één keer komt) en `true` teruggeven.
  Future<bool> claimOffer() async {
    if (_claimed) return false;
    _claimed = true;
    if (!await shouldOffer()) {
      _claimed = false;
      return false;
    }
    try {
      await _prefs.setBool(askedKey, true);
    } on Object {
      // Niet kunnen opslaan: dan komt de uitleg later misschien nog eens.
    }
    return true;
  }

  /// De systeemvraag, na de uitleg. Bij "ja" wordt het token meteen
  /// aangemeld (zie [PushController.requestPermission]).
  Future<PushPermission> ask() async {
    try {
      await _prefs.setBool(askedKey, true);
    } on Object {
      // Zie [claimOffer].
    }
    final controller = _controller;
    if (controller == null) return PushPermission.denied;
    return controller.requestPermission();
  }
}

final pushPromptProvider = Provider<PushPrompt>(PushPrompt.new);
