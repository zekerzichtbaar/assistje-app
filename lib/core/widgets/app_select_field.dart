import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme/assistje_tokens.dart';
import 'app_pickers.dart';
import 'app_sheet.dart';
import 'haptics.dart';

/// Eén keuze in een [AppSelectField]; [value] mag `null` zijn ("Geen").
class AppSelectOption<T> {
  const AppSelectOption({
    required this.value,
    required this.label,
    this.section,
  });

  final T value;
  final String label;

  /// Kopje boven deze keuze, getoond bij de eerste van een nieuwe groep.
  /// Met kopjes kiest het veld altijd de lijst: een wieltje kan ze niet tonen.
  final String? section;
}

/// Een formulierveld met één keuze, native per platform: op iOS een wieltje
/// onderin met Annuleren/Gereed (zoals de datumkiezer), elders (en bij
/// keuzes met kopjes) een lijst in een sheet met een vinkje bij de huidige. Ziet eruit als de tekstvelden
/// (zelfde [InputDecoration]) met een pijltje rechts. Vervangt het
/// Android-uitklapmenu van `DropdownButtonFormField`.
///
/// [onChanged] `null` = uitgeschakeld.
class AppSelectField<T> extends StatelessWidget {
  const AppSelectField({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hint,
    this.labelText,
    this.errorText,
    this.errorMaxLines,
    this.sheetTitle,
  });

  final T? value;
  final List<AppSelectOption<T>> options;
  final ValueChanged<T>? onChanged;

  /// Tekst zolang er niets gekozen is.
  final String? hint;
  final String? labelText;
  final String? errorText;
  final int? errorMaxLines;

  /// Titel van de sheet (niet-iOS); standaard [labelText] of [hint].
  final String? sheetTitle;

  AppSelectOption<T>? get _current {
    for (final o in options) {
      if (o.value == value) return o;
    }
    return null;
  }

  Future<void> _open(BuildContext context) async {
    final onChanged = this.onChanged;
    if (onChanged == null || options.isEmpty) return;
    unawaited(Haptics.light());
    FocusScope.of(context).unfocus();
    final current = options.indexWhere((o) => o.value == value);
    final platform = Theme.of(context).platform;
    final int? index;
    final grouped = options.any((o) => o.section != null);
    if (!grouped &&
        (platform == TargetPlatform.iOS || platform == TargetPlatform.macOS)) {
      index = await showAppWheelPicker(
        context: context,
        labels: [for (final o in options) o.label],
        initialIndex: current < 0 ? 0 : current,
      );
    } else {
      index = await showAppSheet<int>(
        context: context,
        title: sheetTitle ?? labelText ?? hint,
        scrollable: true,
        builder: (sheetContext) {
          final t = AssistjeTokens.of(sheetContext);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, o) in options.indexed) ...[
                if (o.section != null &&
                    (i == 0 || options[i - 1].section != o.section))
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 12, bottom: 2),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        o.section!.toUpperCase(),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                          color: t.muted,
                        ),
                      ),
                    ),
                  ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    o.label,
                    style: TextStyle(
                      fontWeight: i == current
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: t.ink,
                    ),
                  ),
                  trailing: i == current
                      ? Icon(
                          PhosphorIconsBold.check,
                          color: t.primary,
                          size: 18,
                        )
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(i),
                ),
              ],
              const SizedBox(height: 12),
            ],
          );
        },
      );
    }
    if (index == null || index == current) return;
    onChanged(options[index].value);
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final current = _current;
    final enabled = onChanged != null;
    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => _open(context) : null,
        child: InputDecorator(
          decoration: InputDecoration(
            enabled: enabled,
            labelText: labelText,
            errorText: errorText,
            errorMaxLines: errorMaxLines,
            suffixIcon: Icon(
              PhosphorIconsBold.caretUpDown,
              size: 16,
              color: t.muted,
            ),
          ),
          child: Text(
            current?.label ?? hint ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              color: current == null || !enabled ? t.muted : t.ink,
            ),
          ),
        ),
      ),
    );
  }
}
