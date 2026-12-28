import 'package:flutter/material.dart';

import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import 'fines_ui.dart';

/// Hoogste lengte van een periodenaam (`name` max. 80).
const int maxPeriodNameLength = 80;

/// Eén naamveld voor een periode: "Periode hernoemen" (met [initial]) of
/// "Periode afsluiten" (met een voorgestelde naam, [renaming] uit).
/// [onSubmit] doet het verzoek en geeft de fout terug; bij succes sluit de
/// sheet met `true`. Een 422 blijft in de sheet staan, een 403 sluit hem met
/// een melding.
///
/// [noteTitle]: een korte vette kop boven een lange [note] (Daan is alleen
/// bij een korte zin helemaal vet).
Future<bool?> showPeriodNameSheet(
  BuildContext context, {
  required String title,
  required String label,
  required String note,
  String? noteTitle,
  required String submitLabel,
  String initial = '',
  bool renaming = true,
  required Future<Object?> Function(String name) onSubmit,
}) {
  final guard = SheetGuard();
  return showAppSheet<bool>(
    context: context,
    guard: guard,
    title: title,
    scrollable: true,
    builder: (context) => PeriodNameForm(
      label: label,
      note: note,
      noteTitle: noteTitle,
      submitLabel: submitLabel,
      initial: initial,
      renaming: renaming,
      onSubmit: onSubmit,
      guard: guard,
    ),
  );
}

class PeriodNameForm extends StatefulWidget {
  const PeriodNameForm({
    super.key,
    required this.label,
    required this.note,
    this.noteTitle,
    required this.submitLabel,
    this.initial = '',
    this.renaming = true,
    required this.onSubmit,
    this.guard,
  });

  final SheetGuard? guard;

  final String label;
  final String note;
  final String? noteTitle;
  final String submitLabel;
  final String initial;

  /// Hernoemen: dezelfde naam opslaan heeft geen zin. Bij een nieuwe periode
  /// is [initial] een voorstel dat je ongewijzigd mag bewaren.
  final bool renaming;
  final Future<Object?> Function(String name) onSubmit;

  @override
  State<PeriodNameForm> createState() => _PeriodNameFormState();
}

class _PeriodNameFormState extends State<PeriodNameForm> {
  late final _name = TextEditingController(text: widget.initial);
  bool _busy = false;
  bool _tried = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    widget.guard?.unsaved = () => _value != widget.initial.trim();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _value => _name.text.trim();

  /// Hernoemen naar dezelfde naam heeft geen zin (PWA: knop uit).
  bool get _unchanged =>
      widget.renaming &&
      widget.initial.isNotEmpty &&
      _value == widget.initial.trim();

  Future<void> _submit() async {
    setState(() => _tried = true);
    if (_value.isEmpty || _unchanged) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onSubmit(_value);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    if (finesShowForbidden(context, error)) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final error = _error;
    final fieldError = finesFieldError(error, 'name');

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null && fieldError == null)
          FinesFormError(
            finesErrorText(l10n, error),
            key: const ValueKey('period-form-error'),
          ),
        FinesFieldLabel(
          widget.label,
          field: TextField(
            key: const ValueKey('period-form-name'),
            controller: _name,
            autofocus: true,
            maxLength: maxPeriodNameLength,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _busy ? null : _submit(),
            decoration: InputDecoration(
              counterText: '',
              hintText: l10n.finesPeriodNameHint,
              errorText:
                  fieldError ??
                  (_tried && _value.isEmpty ? l10n.finesNameRequired : null),
            ),
          ),
        ),
        // Daan legt uit wat er met de periode gebeurt.
        ...[
          const SizedBox(height: 14),
          FinesDaan(
            widget.note,
            title: widget.noteTitle,
            key: const ValueKey('period-form-note'),
          ),
        ],
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('period-form-submit'),
          label: widget.submitLabel,
          loading: _busy,
          onPressed: _busy || _unchanged ? null : _submit,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
