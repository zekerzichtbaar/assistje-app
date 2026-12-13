import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'app_buttons.dart';
import 'app_sheet.dart';
import 'haptics.dart';

/// Vraagt bevestiging; `true` als bevestigd.
///
/// Op beide platformen een sheet zoals elke andere (`Confirm.tsx`), met de
/// vraag, een stickerknop over de volle breedte (primary, of bij
/// [destructive] danger: wit met rode letters, nooit vol rood) en daaronder
/// Annuleren als kale tekstknop. [cancelKey]/[confirmKey] staan op de knoppen.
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
  final ok = await showAppSheet<bool>(
    context: context,
    title: title,
    // Lange uitleg bij de grootste tekstmaat past niet altijd: dan scrolt
    // de inhoud binnen de sheet.
    scrollable: true,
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

/// De inhoud van de bevestigsheet.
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
              borderRadius: BorderRadius.circular(
                AssistjeDesign.of(context).buttonCorner,
              ),
            ),
            textStyle: const TextStyle(
              // Een knopstijl erft het lettertype van het thema niet.
              fontFamily: AppTheme.fontFamily,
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
