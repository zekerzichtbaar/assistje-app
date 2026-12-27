import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/generated/app_localizations.dart';
import '../session/session_providers.dart';
import '../theme/assistje_tokens.dart';
import '../widgets/widgets.dart';
import 'auth_controller.dart';

/// Uitloggen, met eerst een vraag aan wie geen e-mailadres heeft: zonder adres
/// kan er geen inlogcode heen en is het account niet meer te openen.
///
/// Een adres dat nog bevestigd moet worden telt als aanwezig, net als bij de
/// server (`profile_missing.email`): die stuurt daar ook een inlogcode heen.
/// Did `/me` never load, then we do not know, and we ask as well.
///
/// Without [onAddEmail] there is no profile to go to from here; the question
/// then only offers to stay.
Future<void> logoutOrAskEmail(
  BuildContext context,
  WidgetRef ref, {
  VoidCallback? onAddEmail,
}) async {
  if (ref.read(meProvider).value?.user.profileMissing.email ?? true) {
    final l10n = AppLocalizations.of(context);
    // Not the native action menu: on iOS that shows the warning as small grey
    // text, and it is the one line that matters here.
    final logout = await showAppSheet<bool>(
      context: context,
      title: onAddEmail == null
          ? l10n.logoutUnknownEmailTitle
          : l10n.logoutNoEmailTitle,
      scrollable: true,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            onAddEmail == null
                ? l10n.logoutUnknownEmailBody
                : l10n.logoutNoEmailBody,
            style: TextStyle(
              fontSize: 15,
              height: 1.625,
              color: AssistjeTokens.of(sheetContext).inkSoft,
            ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            key: Key(onAddEmail == null ? 'logout-stay' : 'logout-add-email'),
            label: onAddEmail == null ? l10n.logoutStay : l10n.logoutAddEmail,
            expand: true,
            onPressed: () => Navigator.of(sheetContext).pop(false),
          ),
          const SizedBox(height: 12),
          DangerButton(
            key: const Key('logout-anyway'),
            label: l10n.logoutAnyway,
            expand: true,
            onPressed: () => Navigator.of(sheetContext).pop(true),
          ),
        ],
      ),
    );
    if (logout == null || !context.mounted) return;
    if (!logout) return onAddEmail?.call();
  }
  await ref.read(authControllerProvider.notifier).logout();
}
