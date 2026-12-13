import '../../../../core/api/api_exception.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Is [error] een ongeldige link (`404` onbekend, `410` verlopen/ingetrokken)?
bool isInvalidLinkError(Object error) =>
    error is NotFoundException ||
    (error is ApiException && error.statusCode == 410);

/// De tekst voor een fout op een publiek scherm. De server levert bij
/// 403/404/410/422 een Nederlandse zin; die gaat voor.
String joinErrorText(AppLocalizations l10n, Object error) {
  return switch (error) {
    NetworkException() => l10n.joinLoadError,
    ThrottledException() => l10n.joinThrottled,
    ServerException() => l10n.joinGenericError,
    ApiException(:final message?) when message.isNotEmpty => message,
    _ => l10n.joinGenericError,
  };
}
