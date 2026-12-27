import '../../../core/api/api_exception.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Vertaalt een fout bij het aanvragen van een code naar copy.
String requestErrorText(AppLocalizations l10n, Object error) {
  return switch (error) {
    ThrottledException() => l10n.loginRequestThrottled,
    ValidationException() =>
      error.fieldError('email') ?? l10n.loginEmailInvalid,
    NetworkException() => l10n.errorNetwork,
    _ => l10n.errorGeneric,
  };
}

/// Vertaalt een fout bij het inwisselen van de code naar copy.
///
/// Zit alleen deze code op slot, dan helpt een nieuwe: bewust dezelfde melding
/// als bij een foute code. Bij elke andere 429 helpt alleen wachten.
String exchangeErrorText(AppLocalizations l10n, Object error) {
  return switch (error) {
    // Known limit: the server only tells the two apart in its message. If that
    // text changes we fall back to waiting, which always works.
    ThrottledException()
        when error.fieldError('code')?.contains('nieuwe inlogmail') ?? false =>
      l10n.loginCodeInvalid,
    ThrottledException() => l10n.loginCodeLocked,
    ValidationException() => l10n.loginCodeInvalid,
    NetworkException() => l10n.errorNetwork,
    _ => l10n.errorGeneric,
  };
}
