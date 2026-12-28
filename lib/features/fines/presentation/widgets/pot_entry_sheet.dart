import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../application/money.dart';
import '../../data/fines_repository.dart';
import '../../data/models/fines_models.dart';
import 'fines_ui.dart';

/// Hoogste bedrag van een potboeking (`amount_cents` ±10000000).
const int maxPotCents = 10000000;

/// "Geld erin of eruit": geld erin of eruit, bedrag, omschrijving en datum.
/// Met [entry] is het bewerken (plus verwijderen). [onSave]/[onDelete] doen
/// het verzoek en geven de fout terug; bij succes sluit de sheet met `true`.
Future<bool?> showPotEntrySheet(
  BuildContext context, {
  PotLine? entry,
  required Future<Object?> Function(PotEntryDraft draft) onSave,
  Future<Object?> Function()? onDelete,
  DateTime? today,
}) {
  final l10n = AppLocalizations.of(context);
  final guard = SheetGuard();
  return showAppSheet<bool>(
    context: context,
    guard: guard,
    title: entry == null
        ? l10n.finesPotFormTitleNew
        : l10n.finesPotFormTitleEdit,
    scrollable: true,
    builder: (context) => PotEntryForm(
      entry: entry,
      onSave: onSave,
      onDelete: onDelete,
      today: today,
      guard: guard,
    ),
  );
}

class PotEntryForm extends StatefulWidget {
  const PotEntryForm({
    super.key,
    this.entry,
    required this.onSave,
    this.onDelete,
    this.today,
    this.guard,
  });

  final SheetGuard? guard;
  final PotLine? entry;
  final Future<Object?> Function(PotEntryDraft draft) onSave;
  final Future<Object?> Function()? onDelete;
  final DateTime? today;

  @override
  State<PotEntryForm> createState() => _PotEntryFormState();
}

class _PotEntryFormState extends State<PotEntryForm> {
  late bool _out = (widget.entry?.amountCents ?? 0) < 0;
  late final _amount = TextEditingController(
    text: widget.entry == null
        ? ''
        : centsToInput(widget.entry!.amountCents.abs()),
  );
  late final _description = TextEditingController(
    text: widget.entry?.description ?? '',
  );
  late DateTime _date =
      widget.entry?.occurredOn ?? widget.today ?? DateTime.now();
  bool _busy = false;
  bool _tried = false;
  Object? _error;

  /// One per form, the same for every retry.
  final _onceKey = newOnceKey();

  @override
  void initState() {
    super.initState();
    final start = (_out, _amount.text, _description.text, _date);
    widget.guard?.unsaved = () =>
        (_out, _amount.text, _description.text, _date) != start;
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  /// Altijd positief ingevuld; [_out] bepaalt het teken.
  int? get _cents {
    final cents = parseEuroToCents(_amount.text);
    if (cents == null || cents <= 0 || cents > maxPotCents) return null;
    return _out ? -cents : cents;
  }

  Future<void> _pickDate() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _run(Future<Object?> Function() request) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await request();
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  Future<void> _save() async {
    setState(() => _tried = true);
    final cents = _cents;
    final description = _description.text.trim();
    if (cents == null || description.isEmpty) return;
    await _run(
      () => widget.onSave(
        PotEntryDraft(
          amountCents: cents,
          description: description,
          occurredOn: _date,
          onceKey: _onceKey,
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final onDelete = widget.onDelete;
    if (onDelete == null) return;
    final l10n = AppLocalizations.of(context);
    if (!await confirmFinesDelete(context, l10n.finesDeleteEntryConfirm)) {
      return;
    }
    await _run(onDelete);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final error = _error;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null)
          FinesFormError(
            finesErrorText(l10n, error),
            key: const ValueKey('pot-form-error'),
          ),
        AppTabPills<bool>(
          key: const ValueKey('pot-form-direction'),
          fullWidth: true,
          selected: _out,
          onChanged: (out) {
            Haptics.selection();
            setState(() => _out = out);
          },
          tabs: [
            AppTabPill(value: false, label: l10n.finesPotIn),
            AppTabPill(value: true, label: l10n.finesPotOut),
          ],
        ),
        const FinesSheetDivider(),
        FinesFieldLabel(
          l10n.finesFormAmount,
          field: TextField(
            key: const ValueKey('pot-form-amount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: l10n.finesFormAmountHint,
              errorText:
                  finesFieldError(error, 'amount_cents') ??
                  (_tried && _cents == null
                      ? l10n.finesPotAmountInvalid
                      : null),
            ),
          ),
        ),
        const SizedBox(height: 14),
        FinesFieldLabel(
          l10n.finesPotDescription,
          field: TextField(
            key: const ValueKey('pot-form-description'),
            controller: _description,
            maxLength: 255,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              counterText: '',
              errorText:
                  finesFieldError(error, 'description') ??
                  (_tried && _description.text.trim().isEmpty
                      ? l10n.finesPotDescriptionRequired
                      : null),
            ),
          ),
        ),
        const SizedBox(height: 14),
        FinesFieldLabel(
          l10n.finesPotDate,
          field: AppPickerField(
            key: const ValueKey('pot-form-date'),
            icon: PhosphorIconsBold.calendarBlank,
            value: finesFieldDate(_date),
            placeholder: '',
            onTap: _busy ? null : _pickDate,
          ),
        ),
        if (finesFieldError(error, 'occurred_on') case final dateError?)
          FinesFieldError(dateError),
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('pot-form-save'),
          // Nieuw: "Toevoegen"; een bestaande boeking: "Opslaan".
          label: widget.entry == null
              ? l10n.finesPotFormSubmitNew
              : l10n.finesSave,
          loading: _busy,
          onPressed: _busy ? null : _save,
        ),
        if (widget.onDelete != null) ...[
          const SizedBox(height: 8),
          DangerButton(
            key: const ValueKey('pot-form-delete'),
            label: l10n.finesDelete,
            expand: true,
            onPressed: _busy ? null : _delete,
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }
}
