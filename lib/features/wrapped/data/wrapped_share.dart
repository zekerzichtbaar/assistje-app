import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Een plaatje dat de webpagina `/wrapped` wil delen.
///
/// Het contract met vogels3 (`resources/js/lib/shareImage.ts`): de pagina
/// stuurt via het JavaScript-kanaal [channelName] één string met JSON:
///
/// ```json
/// {"name": "jouw-seizoen.png", "mime": "image/png", "data": "(base64)",
///  "title": "Jouw winterstop"}
/// ```
///
/// Verander het aan beide kanten tegelijk.
class WrappedShareRequest {
  const WrappedShareRequest({
    required this.name,
    required this.mime,
    required this.bytes,
    this.title,
  });

  static const String channelName = 'AssistjeShare';

  /// `null` als het bericht geen (bruikbaar) plaatje is.
  static WrappedShareRequest? tryParse(String message) {
    try {
      final json = jsonDecode(message);
      if (json is! Map<String, dynamic>) return null;
      final data = json['data'];
      if (data is! String || data.isEmpty) return null;
      final name = json['name'];
      final mime = json['mime'];
      final title = json['title'];
      return WrappedShareRequest(
        name: name is String && name.isNotEmpty ? name : 'jouw-seizoen.png',
        mime: mime is String && mime.startsWith('image/') ? mime : 'image/png',
        bytes: base64Decode(data),
        title: title is String && title.isNotEmpty ? title : null,
      );
    } on FormatException {
      return null;
    }
  }

  final String name;
  final String mime;
  final Uint8List bytes;
  final String? title;
}

/// Geeft het plaatje aan het systeem-deelmenu (Instagram, WhatsApp,
/// Bewaren, …). Achter een provider zodat tests hem kunnen vervangen.
class WrappedSharer {
  const WrappedSharer();

  /// [origin] is het anker van het deelmenu op iPad.
  Future<void> share(WrappedShareRequest request, {Rect? origin}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            request.bytes,
            mimeType: request.mime,
            name: request.name,
          ),
        ],
        fileNameOverrides: [request.name],
        subject: request.title,
        sharePositionOrigin: origin,
      ),
    );
  }
}

final wrappedSharerProvider = Provider<WrappedSharer>(
  (ref) => const WrappedSharer(),
);
