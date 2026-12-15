import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// "Open je mail" op het codescherm: opent de mail-app op de inbox, zonder
/// een nieuw bericht te beginnen.
///
/// - iOS: de `message://`-URL opent Mail. Geen `canLaunchUrl` vooraf (dat
///   vraagt een vermelding in `LSApplicationQueriesSchemes`); mislukt het
///   openen, dan geeft [open] `false`.
/// - Android: een eigen kanaalaanroep (`openMailApp` in `MainActivity`) met
///   een `ACTION_MAIN`-intent in de categorie `APP_EMAIL`. Dat is wat
///   Gmail en andere mail-apps aanbieden; staan er meerdere, dan kiest
///   Android of de gebruiker. Geen extra package nodig.
class MailAppLauncher {
  const MailAppLauncher([
    this._channel = const MethodChannel('nl.assistje.app/device'),
  ]);

  final MethodChannel _channel;

  /// Heeft dit platform een mail-app om te openen?
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  /// `true` als de mail-app openging.
  Future<bool> open() async {
    if (!isSupported) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        return await launchUrl(
          Uri.parse('message://'),
          mode: LaunchMode.externalApplication,
        );
      }
      return await _channel.invokeMethod<bool>('openMailApp') ?? false;
    } on Object {
      return false;
    }
  }
}

final mailAppLauncherProvider = Provider<MailAppLauncher>(
  (ref) => const MailAppLauncher(),
);
