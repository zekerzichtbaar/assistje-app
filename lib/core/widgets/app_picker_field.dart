import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'app_icon.dart';
import 'choice_sticker.dart';
import 'large_text.dart';

/// A form field that opens something: a date, a time or a list. A white sticker
/// with a shadow (you tap it, you do not type in it), as high as the text field
/// next to it. One shape for every form.
///
/// The label above it belongs to the form; [label] is what a screen reader says.
class AppPickerField extends StatelessWidget {
  const AppPickerField({
    super.key,
    required this.value,
    required this.placeholder,
    required this.onTap,
    this.label,
    this.icon,
    this.isList = false,
    this.onClear,
    this.clearLabel,
    this.clearKey,
    this.errorText,
    this.errorMaxLines,
  });

  /// `null` = nothing chosen yet, shows [placeholder].
  final String? value;
  final String placeholder;

  /// `null` = disabled.
  final VoidCallback? onTap;
  final String? label;
  final IconData? icon;

  /// Opens a list of choices: one arrow down at the end.
  final bool isList;
  final VoidCallback? onClear;
  final String? clearLabel;
  final Key? clearKey;
  final String? errorText;
  final int? errorMaxLines;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final value = this.value;
    final clear = value == null ? null : onClear;
    final muted = value == null || onTap == null;
    final field = Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      value: label == null ? null : value,
      child: EventChoiceSticker(
        onTap: onTap,
        constraints: const BoxConstraints(minHeight: 50),
        padding: EdgeInsets.fromLTRB(12, 0, clear != null ? 0 : 12, 0),
        child: Row(
          children: [
            if (icon != null) ...[
              // A choice shows its drawing, a date or time the plain icon.
              if (isList)
                AppIcon(icon!, color: t.ink)
              else
                Icon(icon, size: 20, color: t.ink),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: ExcludeSemantics(
                excluding: label != null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    value ?? placeholder,
                    maxLines: isList ? fitLines(context) : null,
                    overflow: isList ? TextOverflow.ellipsis : null,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      color: muted ? t.muted : t.ink,
                    ),
                  ),
                ),
              ),
            ),
            if (clear != null)
              IconButton(
                key: clearKey,
                tooltip: clearLabel,
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: clear,
                constraints: const BoxConstraints.tightFor(
                  width: 44,
                  height: 44,
                ),
                padding: EdgeInsets.zero,
                icon: Icon(PhosphorIconsBold.x, size: 14, color: t.ink),
              ),
            if (isList) ...[
              const SizedBox(width: 8),
              Icon(PhosphorIconsBold.caretDown, size: 14, color: t.ink),
            ],
          ],
        ),
      ),
    );
    final error = errorText;
    if (error == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        field,
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            error,
            maxLines: errorMaxLines,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AssistjeDesign.of(context).danger,
            ),
          ),
        ),
      ],
    );
  }
}
