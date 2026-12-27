import 'dart:async';

import 'package:flutter/material.dart';

import 'app_picker_field.dart';
import 'app_pickers.dart';
import 'app_sheet.dart';
import 'close_keyboard.dart';
import 'haptics.dart';
import 'option_card.dart';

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
/// keuzes met kopjes) een [OptionCard] in een sheet. Ziet eruit als de tekstvelden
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
    this.errorText,
    this.errorMaxLines,
    this.sheetTitle,
  });

  final T? value;
  final List<AppSelectOption<T>> options;
  final ValueChanged<T>? onChanged;

  /// Tekst zolang er niets gekozen is.
  final String? hint;
  final String? errorText;
  final int? errorMaxLines;

  /// Titel van de sheet (niet-iOS); standaard [hint].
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
    closeKeyboard();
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
        title: sheetTitle ?? hint,
        scrollable: true,
        builder: (sheetContext) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...OptionCard.grouped(
                options,
                sectionOf: (o) => o.section,
                row: (i, o) => OptionRow(
                  label: o.label,
                  selected: i == current,
                  onTap: () => Navigator.of(sheetContext).pop(i),
                ),
              ),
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
    return AppPickerField(
      value: _current?.label,
      placeholder: hint ?? '',
      isList: true,
      errorText: errorText,
      errorMaxLines: errorMaxLines,
      onTap: onChanged == null ? null : () => _open(context),
    );
  }
}
