import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'app_buttons.dart';
import 'app_sheet.dart';
import 'haptics.dart';
import 'status_colors.dart';

/// Vraagt bevestiging; `true` als bevestigd.
///
/// Native per platform: op iOS een [CupertinoAlertDialog] (Annuleren links,
/// een destructieve knop in systeemrood), op Android een Material
/// [AlertDialog]. Bij [destructive] is Annuleren de standaardknop (vet op
/// iOS), zodat de veilige keuze de nadruk krijgt.
///
/// [cancelKey]/[confirmKey] staan op de knoppen op beide platformen.
///
/// Nieuwe stijl (`Confirm.tsx`): op beide platformen een sheet zoals elke
/// andere, met de vraag, een stickerknop over de volle breedte (primary, of
/// bij [destructive] danger: wit met rode letters, nooit vol rood) en
/// daaronder Annuleren als kale tekstknop.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  String? title,
  bool destructive = false,
  Key? cancelKey,
  Key? confirmKey,
}) async {
  if (AssistjeDesign.isNextOf(context)) {
    final ok = await showAppSheet<bool>(
      context: context,
      title: title,
      builder: (context) => _ConfirmSheetBody(
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        destructive: destructive,
        hasTitle: title != null,
        cancelKey: cancelKey,
        confirmKey: confirmKey,
      ),
    );
    return ok ?? false;
  }
  final cupertino = _isCupertino(context);
  final ok = await showAdaptiveDialog<bool>(
    context: context,
    builder: (context) {
      void pop(bool value) => Navigator.of(context).pop(value);
      final titleWidget = title == null ? null : Text(title);
      if (cupertino) {
        return CupertinoAlertDialog(
          title: titleWidget,
          content: Text(message),
          actions: [
            CupertinoDialogAction(
              key: cancelKey,
              isDefaultAction: destructive,
              onPressed: () => pop(false),
              child: Text(cancelLabel),
            ),
            CupertinoDialogAction(
              key: confirmKey,
              isDestructiveAction: destructive,
              isDefaultAction: !destructive,
              // Donkerder dan systemRed: het half doorzichtige dialoogvlak
              // ligt over de gedimde achtergrond, en systemRed haalt daar
              // geen 4.5:1.
              textStyle: destructive
                  ? const TextStyle(color: StatusColors.red700)
                  : null,
              onPressed: () => pop(true),
              child: Text(confirmLabel),
            ),
          ],
        );
      }
      return AlertDialog(
        title: titleWidget,
        content: Text(message),
        actions: [
          TextButton(
            key: cancelKey,
            onPressed: () => pop(false),
            child: Text(cancelLabel),
          ),
          TextButton(
            key: confirmKey,
            onPressed: () => pop(true),
            style: destructive
                ? TextButton.styleFrom(foregroundColor: StatusColors.red600)
                : null,
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return ok ?? false;
}

bool _isCupertino(BuildContext context) {
  final platform = Theme.of(context).platform;
  return platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
}

/// De inhoud van de bevestigsheet in de nieuwe stijl.
class _ConfirmSheetBody extends StatelessWidget {
  const _ConfirmSheetBody({
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.destructive,
    required this.hasTitle,
    this.cancelKey,
    this.confirmKey,
  });

  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final bool destructive;
  final bool hasTitle;
  final Key? cancelKey;
  final Key? confirmKey;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    void pop(bool value) => Navigator.of(context).pop(value);
    void confirm() {
      // Weggooien voelt anders dan bevestigen (`haptic('warning')`).
      unawaited(destructive ? Haptics.error() : Haptics.light());
      pop(true);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Transform.translate(
          // `-mt-2` onder een titel.
          offset: Offset(0, hasTitle ? -8 : 0),
          child: Text(
            message,
            style: TextStyle(fontSize: 15, height: 1.625, color: t.inkSoft),
          ),
        ),
        const SizedBox(height: 20),
        if (destructive)
          DangerButton(
            key: confirmKey,
            label: confirmLabel,
            expand: true,
            onPressed: confirm,
          )
        else
          PrimaryButton(
            key: confirmKey,
            label: confirmLabel,
            expand: true,
            onPressed: confirm,
          ),
        const SizedBox(height: 4),
        // `rounded-xl py-2.5 text-sm font-medium text-muted`.
        TextButton(
          key: cancelKey,
          onPressed: () => pop(false),
          style: TextButton.styleFrom(
            foregroundColor: t.muted,
            minimumSize: const Size.fromHeight(40),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
            ),
            textStyle: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          child: Text(cancelLabel),
        ),
      ],
    );
  }
}
