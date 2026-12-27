import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/auth/auth_controller.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Is [error] een ongeldige link (`404` onbekend, `410` verlopen/ingetrokken)?
bool isInvalidLinkError(Object error) =>
    error is NotFoundException ||
    (error is ApiException && error.statusCode == 410);

/// De tekst voor een fout op een publiek scherm. De server levert bij
/// 403/409/410/422 een Nederlandse zin; die gaat voor. Niet bij `404`: een
/// afgekapte link haalt de juiste route niet en geeft Engelse tekst.
String joinErrorText(AppLocalizations l10n, Object error) {
  return switch (error) {
    NetworkException() => l10n.joinSubmitOffline,
    ThrottledException() => l10n.joinThrottled,
    NotFoundException() => l10n.joinInvalidIncomplete,
    ApiException(statusCode: 410, :final message) =>
      message ?? l10n.joinInvalidFallback,
    ForbiddenException(:final message?) ||
    ConflictException(:final message?) ||
    ValidationException(:final message?) => message,
    _ => l10n.joinGenericError,
  };
}

/// Idem bij het openen van een link: een `429` komt dan door drukte (een heel
/// team op één wifi), niet door jouw pogingen.
String joinLoadErrorText(AppLocalizations l10n, Object error) =>
    switch (error) {
      ThrottledException() => l10n.joinLoadBusy,
      NetworkException() => l10n.errorNetwork,
      _ => joinErrorText(l10n, error),
    };

/// The way out of a public screen: logged out you end up at the login screen.
String leaveLabel(AppLocalizations l10n, WidgetRef ref) =>
    ref.watch(authControllerProvider) == AuthStatus.signedIn
    ? l10n.joinToApp
    : l10n.joinToLogin;
