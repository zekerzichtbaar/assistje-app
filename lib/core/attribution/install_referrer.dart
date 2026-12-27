import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../router/app_routes.dart';

/// Wat de winkellink meegaf bij het installeren.
///
/// Alleen Android kent dit (de Play Install Referrer). Apple geeft niet door
/// via welke link iemand de app vond; op iOS is dit altijd leeg, en vraagt het
/// aanmelden zelf waar iemand ons van kent (zie [SignupSource]).
@immutable
class InstallReferrer {
  const InstallReferrer({this.attribution = const {}, this.joinToken});

  static const empty = InstallReferrer();

  /// De sleutels die vogels3 aanneemt (`SignupAttribution::KEYS`); de rest
  /// valt hier al weg.
  static const keys = [
    'utm_source',
    'utm_medium',
    'utm_campaign',
    'utm_content',
    'utm_term',
    'gclid',
    'fbclid',
    'ttclid',
  ];

  /// De herkomst voor `POST /signup` (`attribution`); leeg als er geen is.
  final Map<String, String> attribution;

  /// De teamlink waar iemand vandaan kwam (`join=<token>` van /meedoen).
  final String? joinToken;

  bool get hasSource => attribution.containsKey('utm_source');

  /// De ruwe referrer: een querystring als `utm_source=instagram&utm_campaign=x`
  /// of `join=abc123`. Play zet er zonder campagne `utm_source=google-play&
  /// utm_medium=organic` in; dat is geen herkomst en telt dus niet.
  factory InstallReferrer.parse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return empty;
    Map<String, String> query;
    try {
      query = Uri.splitQueryString(raw.trim());
    } on FormatException {
      return empty;
    }
    final attribution = <String, String>{
      for (final key in keys)
        if ((query[key] ?? '').trim().isNotEmpty)
          key: query[key]!.trim().substring(
            0,
            query[key]!.trim().length.clamp(0, 300),
          ),
    };
    if (attribution['utm_medium'] == 'organic' &&
        attribution['utm_source'] == 'google-play') {
      attribution.clear();
    }
    final join = query['join']?.trim();
    return InstallReferrer(
      attribution: attribution,
      joinToken:
          join != null && RegExp(r'^[A-Za-z0-9_-]{6,128}$').hasMatch(join)
          ? join
          : null,
    );
  }
}

/// Leest de referrer van het platform. Test-naad.
abstract interface class InstallReferrerSource {
  Future<String?> read();
}

class PlatformInstallReferrerSource implements InstallReferrerSource {
  const PlatformInstallReferrerSource();

  static const _channel = MethodChannel('nl.assistje.app/device');

  @override
  Future<String?> read() async {
    if (kIsWeb ||
        !Platform.isAndroid ||
        Platform.environment.containsKey('FLUTTER_TEST')) {
      return null;
    }
    try {
      return await _channel.invokeMethod<String>('installReferrer');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

final installReferrerSourceProvider = Provider<InstallReferrerSource>(
  (ref) => const PlatformInstallReferrerSource(),
);

/// Eén keer per appstart gelezen; nooit een fout.
final installReferrerProvider = FutureProvider<InstallReferrer>((ref) async {
  try {
    final raw = await ref.read(installReferrerSourceProvider).read();
    return InstallReferrer.parse(raw);
  } catch (_) {
    return InstallReferrer.empty;
  }
});

/// De keuzes bij "Hoe ken je Assistje?" en hoe ze als `utm_source` reizen.
/// Bewust een bron die `App\Support\Channel` al kent waar dat kan, zodat de
/// funnel ze bij de juiste kanalen telt.
enum SignupSource {
  instagram('instagram'),
  tiktok('tiktok'),
  daan('daan-boom'),
  otherTeam('mond-tot-mond'),
  other('anders');

  const SignupSource(this.utmSource);

  final String utmSource;

  Map<String, String> get attribution => {
    'utm_source': utmSource,
    'utm_medium': 'zelf-opgegeven',
  };
}

/// Waar een geplakte teamlink (`…/meedoen/<token>`) of uitnodiging
/// (`…/register/invite/<token>`) heen gaat, ook met tekst eromheen; null als
/// er geen van beide in staat. Een afgekapte link telt mee: het scherm erachter
/// zegt wat eraan schort.
String? teamLinkLocation(String text) {
  final match = RegExp(
    r'/(meedoen|register/invite)/([A-Za-z0-9_-]{1,128})',
  ).firstMatch(text);
  if (match == null) return null;
  final token = match.group(2)!;
  return match.group(1) == 'meedoen'
      ? AppRoutes.joinLink(token)
      : AppRoutes.inviteLink(token);
}
