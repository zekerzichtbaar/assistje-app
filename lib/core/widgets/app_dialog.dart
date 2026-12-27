import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/assistje_tokens.dart';
import 'app_buttons.dart';
import 'app_sheet.dart';
import 'haptics.dart';

/// Vraagt bevestiging; `true` als bevestigd.
///
/// Op beide platformen een sheet zoals elke andere (`Confirm.tsx`), met de
/// vraag, een stickerknop over de volle breedte (primary, of bij
/// [destructive] danger: wit met rode letters, nooit vol rood) en daaronder
/// Annuleren als witte knop. [cancelKey]/[confirmKey] staan op de knoppen.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  String? title,
  bool destructive = false,
  Key? cancelKey,
  Key? confirmKey,
}) async =>
    await askConfirm(
      context,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      title: title,
      destructive: destructive,
      cancelKey: cancelKey,
      confirmKey: confirmKey,
      confirmed: true,
      cancelled: false,
    ) ==
    true;

/// [showConfirmDialog] with your own answers, for a caller that must tell the
/// two buttons apart from someone else closing the sheet: `null` when swiped
/// away, and any other value when code popped it.
Future<Object?> askConfirm(
  BuildContext context, {
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  required Object confirmed,
  required Object cancelled,
  String? title,
  bool destructive = false,
  Key? cancelKey,
  Key? confirmKey,
}) {
  // "Afsluiten? Daarna …": the question is the title, what follows explains it.
  // All of it bold would be nine lines of heading.
  final end = title == null ? message.indexOf('? ') : -1;
  if (end >= 0) {
    title = message.substring(0, end + 1);
    message = message.substring(end + 2);
  }
  return showAppSheet<Object>(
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
      confirmed: confirmed,
      cancelled: cancelled,
    ),
  );
}

/// De inhoud van de bevestigsheet.
class _ConfirmSheetBody extends StatelessWidget {
  const _ConfirmSheetBody({
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.destructive,
    required this.hasTitle,
    required this.confirmed,
    required this.cancelled,
    this.cancelKey,
    this.confirmKey,
  });

  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final bool destructive;
  final bool hasTitle;
  final Object confirmed;
  final Object cancelled;
  final Key? cancelKey;
  final Key? confirmKey;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    void pop(Object value) => Navigator.of(context).pop(value);
    void confirm() {
      // Weggooien voelt anders dan bevestigen (`haptic('warning')`).
      unawaited(destructive ? Haptics.error() : Haptics.light());
      pop(confirmed);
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
            // Without a title the question is the heading.
            style: hasTitle
                ? TextStyle(fontSize: 15, height: 1.625, color: t.inkSoft)
                : TextStyle(
                    fontSize: 17,
                    height: 1.4,
                    fontWeight: FontWeight.w700,
                    color: t.ink,
                  ),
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
        const SizedBox(height: 8),
        SecondaryButton(
          key: cancelKey,
          label: cancelLabel,
          expand: true,
          onPressed: () => pop(cancelled),
        ),
      ],
    );
  }
}
