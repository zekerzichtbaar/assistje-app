import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'app_sheet.dart';

/// Eén actie in [showAppActionSheet].
class AppAction<T> {
  const AppAction({
    required this.value,
    required this.label,
    this.key,
    this.destructive = false,
  });

  final T value;
  final String label;
  final Key? key;

  /// Rood, zoals "Verwijderen".
  final bool destructive;
}

/// Een actiemenu ("…"), native per platform: op iOS een actiesheet onderin
/// met Annuleren eronder, elders een lijst in een sheet. Geeft de gekozen
/// actie terug, of `null` bij annuleren. Vervangt het Android-popupmenu.
Future<T?> showAppActionSheet<T>({
  required BuildContext context,
  required List<AppAction<T>> actions,
  String? title,
}) {
  final platform = Theme.of(context).platform;
  if (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS) {
    return showCupertinoModalPopup<T>(
      context: context,
      builder: (sheetContext) => CupertinoActionSheet(
        title: title == null ? null : Text(title),
        actions: [
          for (final a in actions)
            CupertinoActionSheetAction(
              key: a.key,
              isDestructiveAction: a.destructive,
              onPressed: () => Navigator.of(sheetContext).pop(a.value),
              child: Text(a.label),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(sheetContext).pop(),
          child: Text(AppLocalizations.of(sheetContext).cancel),
        ),
      ),
    );
  }
  return showAppSheet<T>(
    context: context,
    title: title,
    builder: (sheetContext) {
      final t = AssistjeTokens.of(sheetContext);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final a in actions)
            ListTile(
              key: a.key,
              contentPadding: EdgeInsets.zero,
              title: Text(
                a.label,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: a.destructive
                      ? AssistjeDesign.of(context).dangerRed
                      : t.ink,
                ),
              ),
              onTap: () => Navigator.of(sheetContext).pop(a.value),
            ),
          const SizedBox(height: 12),
        ],
      );
    },
  );
}
