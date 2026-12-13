import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Tailwind amber-600 (wachtend e-mailadres).
const Color profileAmber600 = StatusColors.amber600;

/// De tekst bij een mislukte aanroep: Laravels `message` als die er is
/// (ook de demo-403), anders een algemene melding. Bij een avatar-422 wint de
/// veldfout (`Ongeldig formaat.`), net als in de PWA.
String profileErrorText(AppLocalizations l10n, Object? error) =>
    switch (error) {
      NetworkException() => l10n.errorNetwork,
      final ApiException e when e.fieldError('avatar') != null => e.fieldError(
        'avatar',
      )!,
      final ApiException e when e.message != null => e.message!,
      _ => l10n.errorGeneric,
    };

/// De veldfout voor [field] uit een 422, of `null`.
String? profileFieldError(Object? error, String field) =>
    error is ValidationException ? error.fieldError(field) : null;

/// `YYYY-MM-DD` → [DateTime] (lokaal, middernacht), of `null`.
DateTime? parseProfileDate(String? value) {
  if (value == null || value.isEmpty) return null;
  return DateTime.tryParse(value);
}

/// [DateTime] → `YYYY-MM-DD`.
String formatProfileIsoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// `05 apr 2001`.
String formatProfileDate(String? value) {
  final date = parseProfileDate(value);
  if (date == null) return value ?? '';
  return DateFormat('dd MMM y', 'nl').format(date);
}

/// Toont een fouttoast (met trilling).
void showProfileError(BuildContext context, String title, Object? error) {
  final l10n = AppLocalizations.of(context);
  Haptics.error();
  showAppToast(
    context,
    title: title,
    message: profileErrorText(l10n, error),
    variant: AppToastVariant.error,
    closeLabel: l10n.close,
  );
}

/// Toont een succestoast (met trilling).
void showProfileSuccess(BuildContext context, String title, {String? body}) {
  Haptics.success();
  showAppToast(
    context,
    title: title,
    message: body,
    closeLabel: AppLocalizations.of(context).close,
  );
}

/// Vraagt een destructieve bevestiging — `true` als bevestigd.
Future<bool> confirmProfileAction(
  BuildContext context, {
  required String question,
  required String confirmLabel,
  String? title,
}) async {
  final l10n = AppLocalizations.of(context);
  return showConfirmDialog(
    context,
    title: title,
    message: question,
    confirmLabel: confirmLabel,
    cancelLabel: l10n.profileCancel,
    destructive: true,
    cancelKey: const ValueKey('profile-confirm-cancel'),
    confirmKey: const ValueKey('profile-confirm-ok'),
  );
}
