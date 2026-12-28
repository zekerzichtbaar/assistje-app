import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../application/money.dart';
import '../../data/models/fines_models.dart';
import 'fine_form_sheet.dart' show maxFineCents;
import 'fines_ui.dart';

/// Wijzigingen aan een boete.
class FineEdit {
  const FineEdit({
    required this.amountCents,
    required this.description,
    required this.status,
  });

  final int amountCents;

  /// `null` = omschrijving wissen.
  final String? description;
  final FineStatus status;
}

/// "Boete bewerken": bedrag, omschrijving, status en verwijderen (met
/// bevestiging). [onSave]/[onDelete] doen het verzoek en geven de fout
/// terug; bij succes sluit de sheet met `true`.
Future<bool?> showFineEditSheet(
  BuildContext context, {
  required Fine fine,
  required String personName,
  required Future<Object?> Function(FineEdit edit) onSave,
  required Future<Object?> Function() onDelete,
}) {
  final l10n = AppLocalizations.of(context);
  final guard = SheetGuard();
  return showAppSheet<bool>(
    context: context,
    guard: guard,
    title: l10n.finesEditTitle,
    scrollable: true,
    builder: (context) => FineEditForm(
      fine: fine,
      personName: personName,
      onSave: onSave,
      onDelete: onDelete,
      guard: guard,
    ),
  );
}

class FineEditForm extends StatefulWidget {
  const FineEditForm({
    super.key,
    required this.fine,
    required this.personName,
    required this.onSave,
    required this.onDelete,
    this.guard,
  });

  final Fine fine;

  /// Whose fine this is: the person sheet is covered by this one.
  final String personName;
  final SheetGuard? guard;
  final Future<Object?> Function(FineEdit edit) onSave;
  final Future<Object?> Function() onDelete;

  @override
  State<FineEditForm> createState() => _FineEditFormState();
}

class _FineEditFormState extends State<FineEditForm> {
  late final _amount = TextEditingController(
    text: centsToInput(widget.fine.amountCents),
  );
  late final _description = TextEditingController(
    text: widget.fine.description ?? '',
  );
  late FineStatus _status = widget.fine.status == FineStatus.unknown
      ? FineStatus.open
      : widget.fine.status;
  bool _busy = false;
  bool _tried = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    final status = _status;
    final amount = _amount.text;
    final description = _description.text;
    widget.guard?.unsaved = () =>
        _status != status ||
        _amount.text != amount ||
        _description.text != description;
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  int? get _cents {
    final cents = parseEuroToCents(_amount.text);
    if (cents == null || cents < 0 || cents > maxFineCents) return null;
    return cents;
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
    if (cents == null) return;
    final description = _description.text.trim();
    await _run(
      () => widget.onSave(
        FineEdit(
          amountCents: cents,
          description: description.isEmpty ? null : description,
          status: _status,
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    if (!await confirmFinesDelete(context, l10n.finesDeleteFineConfirm)) {
      return;
    }
    await _run(widget.onDelete);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    final error = _error;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null)
          FinesFormError(
            finesErrorText(l10n, error),
            key: const ValueKey('fine-edit-error'),
          ),
        Text(
          l10n.finesEditFor(widget.fine.typeLabel, widget.personName),
          key: const ValueKey('fine-edit-type'),
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: t.ink,
          ),
        ),
        const FinesSheetDivider(lightGap: 14),
        FinesFieldLabel(l10n.finesEditStatus),
        const SizedBox(height: 6),
        // Pills die meeschalen (lange labels, grote tekst) in plaats van een
        // vaste segmentbaan. Gekozen in de tint van de status (open roze,
        // betaald groen, kwijtgescholden geel: wit zou op niet gekozen
        // lijken), nooit vol rood.
        Wrap(
          key: const ValueKey('fine-edit-status'),
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final status in const [
              FineStatus.open,
              FineStatus.paid,
              FineStatus.waived,
            ])
              StickerChoicePill(
                key: ValueKey('fine-status-${status.name}'),
                label: fineStatusLabel(l10n, status),
                selected: _status == status,
                selectedColor: status == FineStatus.waived
                    ? AssistjeDesign.sun
                    : fineStatusColors(status).$1,
                selectedForeground: fineStatusColors(status).$2,
                onTap: () {
                  Haptics.selection();
                  setState(() => _status = status);
                },
              ),
          ],
        ),
        const FinesSheetDivider(),
        FinesFieldLabel(
          l10n.finesFormAmount,
          field: TextField(
            key: const ValueKey('fine-edit-amount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: l10n.finesFormAmountHint,
              errorText:
                  finesFieldError(error, 'amount_cents') ??
                  (_tried && _cents == null
                      ? l10n.finesFormAmountInvalid
                      : null),
            ),
          ),
        ),
        const SizedBox(height: 14),
        FinesFieldLabel(
          l10n.finesFormDescription,
          field: TextField(
            key: const ValueKey('fine-edit-description'),
            controller: _description,
            maxLength: 255,
            decoration: InputDecoration(
              counterText: '',
              errorText: finesFieldError(error, 'description'),
            ),
          ),
        ),
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('fine-edit-save'),
          label: l10n.finesSave,
          loading: _busy,
          onPressed: _busy ? null : _save,
        ),
        const SizedBox(height: 8),
        // `btn('danger')`: wit met rode letters.
        AppButtonBase(
          key: const ValueKey('fine-edit-delete'),
          label: l10n.finesDelete,
          expand: true,
          background: AssistjeDesign.of(context).chip,
          foreground: AssistjeDesign.of(context).danger,
          onPressed: _busy ? null : _delete,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
