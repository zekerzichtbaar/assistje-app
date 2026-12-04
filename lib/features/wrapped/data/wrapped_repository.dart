import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';

/// Is er een "Jouw seizoen" voor jou? (`GET /teams/{team}/wrapped`)
class WrappedStatus {
  const WrappedStatus({
    required this.edition,
    required this.season,
    required this.openedAt,
  });

  factory WrappedStatus.fromJson(Map<String, dynamic> json) => WrappedStatus(
    edition: json['edition'] as String? ?? 'season',
    season: json['season'] as String?,
    openedAt: DateTime.tryParse(json['opened_at'] as String? ?? ''),
  );

  /// `winter` (Jouw winterstop) of `season` (Jouw seizoen).
  final String edition;
  final String? season;
  final DateTime? openedAt;

  bool get isWinter => edition == 'winter';
}

/// "Jouw seizoen" (vogels3 `docs/api/v1/wrapped.md`). De app bouwt de slides
/// niet na: hij opent de webpagina `/wrapped` in een webview. Wie geen live
/// Wrapped heeft krijgt `404` ([NotFoundException]).
class WrappedRepository {
  const WrappedRepository(this._api);

  final ApiClient _api;

  static String _base(int teamId) => '/teams/$teamId/wrapped';

  /// `GET wrapped`; `null` als er (nog) niets voor jou klaarstaat.
  Future<WrappedStatus?> fetch(int teamId) async {
    try {
      final body = await _api.get(_base(teamId));
      final data = body['data'];
      if (data is! Map<String, dynamic>) {
        throw const UnknownApiException(message: 'Onverwacht antwoord.');
      }
      return WrappedStatus.fromJson(data);
    } on NotFoundException {
      return null;
    }
  }

  /// `POST wrapped/session`: een eenmalige inloglink die in de webview op
  /// `/wrapped` uitkomt. Per opening een nieuwe; hij werkt één keer.
  Future<Uri> session(int teamId) async {
    final body = await _api.post('${_base(teamId)}/session');
    final data = body['data'];
    final url = data is Map<String, dynamic> ? data['url'] : null;
    final uri = url is String ? Uri.tryParse(url) : null;
    if (uri == null || !uri.hasScheme) {
      throw const UnknownApiException(message: 'Onverwacht antwoord.');
    }
    return uri;
  }
}

final wrappedRepositoryProvider = Provider<WrappedRepository>(
  (ref) => WrappedRepository(ref.watch(apiClientProvider)),
);
