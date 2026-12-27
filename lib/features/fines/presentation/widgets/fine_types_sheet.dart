import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../application/fines_controller.dart';
import '../../application/money.dart';
import '../../data/models/fines_models.dart';
import 'fine_type_sheet.dart';
import 'fines_ui.dart';

/// "Boetes beheren" (`SettingsForm` in de PWA): de soorten van dit team in
/// twee groepen. Bovenaan wat de app zelf uitschrijft — bedrag en aan/uit;
/// daaronder de eigen soorten — bedrag, bewerken en weghalen. Aan/uit,
/// toevoegen, bewerken en weghalen gaan meteen; de bedragen samen met
/// "Opslaan" (`PATCH fine-settings`). Sluit met `true` na opslaan.
Future<bool?> showFineTypesSheet(BuildContext context, {required int teamId}) {
  final l10n = AppLocalizations.of(context);
  final guard = SheetGuard();
  return showAppSheet<bool>(
    context: context,
    guard: guard,
    title: l10n.finesTypesTitle,
    scrollable: true,
    builder: (context) => FineTypesManager(teamId: teamId, guard: guard),
  );
}

class FineTypesManager extends ConsumerStatefulWidget {
  const FineTypesManager({super.key, required this.teamId, this.guard});

  final SheetGuard? guard;

  final int teamId;

  @override
  ConsumerState<FineTypesManager> createState() => _FineTypesManagerState();
}

class _FineTypesManagerState extends ConsumerState<FineTypesManager> {
  /// Invoervelden per soort-id; nieuw aangemaakt als een soort opduikt.
  final Map<int, TextEditingController> _amounts = {};

  /// Soorten waarvoor nu een verzoek loopt (aan/uit, weghalen).
  final Set<int> _pending = {};
  bool _saving = false;
  bool _tried = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    widget.guard?.unsaved = () {
      final types = ref
          .read(finesControllerProvider(widget.teamId))
          .value
          ?.overview
          .fineTypes;
      return (types ?? const []).any((type) {
        final amount = _amounts[type.id]?.text;
        return amount != null && parseEuroToCents(amount) != type.defaultCents;
      });
    };
  }

  FinesController get _controller =>
      ref.read(finesControllerProvider(widget.teamId).notifier);

  @override
  void dispose() {
    for (final controller in _amounts.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _amountFor(FineType type) => _amounts.putIfAbsent(
    type.id,
    () => TextEditingController(text: centsToInput(type.defaultCents)),
  );

  /// Een eerder ingevuld bedrag weer van de server laten komen.
  void _forget(int typeId) => _amounts.remove(typeId)?.dispose();

  Future<void> _save(List<FineType> types) async {
    setState(() => _tried = true);
    final amounts = <int, int>{};
    for (final type in types) {
      final cents = parseFineTypeCents(_amountFor(type).text);
      if (cents == null) return;
      amounts[type.id] = cents;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await _controller.updateFineSettings(amounts);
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
      _saving = false;
      _error = error;
    });
  }

  /// Voert een directe actie op soort [typeId] uit; fouten als toast.
  Future<Object?> _act(int typeId, Future<Object?> Function() request) async {
    setState(() => _pending.add(typeId));
    final error = await request();
    if (!mounted) return error;
    setState(() => _pending.remove(typeId));
    if (error != null && !finesShowForbidden(context, error)) {
      showFinesError(
        context,
        AppLocalizations.of(context).finesSaveFailed,
        error,
      );
    }
    return error;
  }

  Future<void> _toggle(FineType type, bool on) async {
    unawaited(Haptics.selection());
    await _act(type.id, () => _controller.updateFineType(type.id, active: on));
  }

  Future<void> _delete(FineType type) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmFinesAction(
      context,
      message: l10n.finesTypeDeleteConfirm(type.label),
      confirmLabel: l10n.finesDelete,
      destructive: true,
    );
    if (!ok || !mounted) return;
    var archived = false;
    final error = await _act(type.id, () async {
      final result = await _controller.deleteFineType(type.id);
      archived = result.archived;
      return result.error;
    });
    if (error == null && mounted) {
      _forget(type.id);
      showFinesSuccess(
        context,
        archived ? l10n.finesTypeArchived : l10n.finesDeleted,
      );
    }
  }

  Future<void> _edit(FineType type) async {
    unawaited(Haptics.light());
    final l10n = AppLocalizations.of(context);
    final done = await showFineTypeSheet(
      context,
      type: type,
      onSubmit: (label, cents) =>
          _controller.updateFineType(type.id, label: label, amountCents: cents),
    );
    if ((done ?? false) && mounted) {
      setState(() => _forget(type.id));
      showFinesSuccess(context, l10n.finesSaved);
    }
  }

  Future<void> _add() async {
    unawaited(Haptics.light());
    final l10n = AppLocalizations.of(context);
    final done = await showFineTypeSheet(
      context,
      onSubmit: (label, cents) =>
          _controller.createFineType(label: label, amountCents: cents),
    );
    if ((done ?? false) && mounted) {
      showFinesSuccess(context, l10n.finesTypeAdded);
    }
  }

  /// De 422 van `fine-settings` voor soort [typeId] (`amounts.<id>`).
  String? _serverAmountError(int typeId) =>
      finesFieldError(_error, 'amounts.$typeId') ??
      finesFieldError(_error, 'amounts');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final overview = ref
        .watch(finesControllerProvider(widget.teamId))
        .value
        ?.overview;
    if (overview == null) return const SizedBox.shrink();

    final types = overview.fineTypes;
    final automatic = [
      for (final type in types)
        if (type.trigger != null) type,
    ];
    final manual = [
      for (final type in types)
        if (type.trigger == null && !type.archived) type,
    ];
    final invalid =
        _tried &&
        types.any((type) => parseFineTypeCents(_amountFor(type).text) == null);
    final error = _error;
    // Veldfouten staan bij het bedrag; anders de melding bovenaan.
    final generalError =
        types.any((type) => _serverAmountError(type.id) != null) ? null : error;

    // Wie deze boetes (niet) krijgt: geblesseerden nooit, gasten en staf
    // volgens de instellingen.
    final noteRest = [
      if (overview.guestsInFines)
        l10n.finesTypesNoteGuestsOn
      else
        l10n.finesTypesNoteGuestsOff,
      if (overview.staffInFines)
        l10n.finesTypesNoteStaffOn
      else
        l10n.finesTypesNoteStaffOff,
    ].join(' ');

    // Cond 14 in inkt (de sectiekop van het bord Boetepot), 4 van de kant.
    Widget groupTitle(String text, {bool first = false}) => Padding(
      padding: EdgeInsets.fromLTRB(4, first ? 2 : 18, 0, 8),
      child: Semantics(
        container: true,
        header: true,
        child: Text(text.toUpperCase(), style: SectionLabel.style(t.ink)),
      ),
    );

    // De soorten als stickerlijst (witte kaart met inkrand, zonder schaduw: de
    // schakelaars en knoppen erin zijn het tikbare deel).
    List<Widget> list(List<Widget> rows) => [FinesInfoCard(children: rows)];

    final automaticRows = [
      for (final type in automatic)
        _TypeRow(
          key: ValueKey('fine-type-${type.id}'),
          type: type,
          amount: _amountFor(type),
          tried: _tried,
          serverError: _serverAmountError(type.id),
          onAmountChanged: () => setState(() {}),
          trailing: appSwitch(
            context,
            key: ValueKey('fine-type-toggle-${type.id}'),
            value: !type.archived,
            onChanged: _pending.contains(type.id) || _saving
                ? null
                : (on) => _toggle(type, on),
          ),
          trailingLabel: type.archived
              ? l10n.finesTypeToggleOn(type.label)
              : l10n.finesTypeToggleOff(type.label),
        ),
    ];

    final manualEmpty = Text(
      l10n.finesTypesManualEmpty,
      key: const ValueKey('fine-types-manual-empty'),
      style: TextStyle(fontSize: 14, color: t.muted),
    );
    final manualRows = [
      if (manual.isEmpty)
        Padding(padding: _TypeRow.boardPadding, child: manualEmpty),
      for (final type in manual)
        _TypeRow(
          key: ValueKey('fine-type-${type.id}'),
          type: type,
          amount: _amountFor(type),
          tried: _tried,
          serverError: _serverAmountError(type.id),
          onAmountChanged: () => setState(() {}),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: ValueKey('fine-type-edit-${type.id}'),
                tooltip: l10n.finesTypeEditLabel(type.label),
                icon: Icon(
                  PhosphorIconsRegular.pencilSimple,
                  size: 20,
                  color: t.ink,
                ),
                onPressed: _pending.contains(type.id) || _saving
                    ? null
                    : () => _edit(type),
              ),
              IconButton(
                key: ValueKey('fine-type-delete-${type.id}'),
                tooltip: l10n.finesTypeDeleteLabel(type.label),
                icon: Icon(
                  PhosphorIconsRegular.trash,
                  size: 20,
                  color: AssistjeDesign.of(context).owed,
                ),
                onPressed: _pending.contains(type.id) || _saving
                    ? null
                    : () => _delete(type),
              ),
            ],
          ),
        ),
    ];

    return Column(
      key: const ValueKey('fine-types-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (generalError != null)
          FinesFormError(
            finesErrorText(l10n, generalError),
            key: const ValueKey('fine-types-error'),
          ),
        if (invalid)
          FinesFormError(
            l10n.finesTypesAmountsInvalid,
            key: const ValueKey('fine-types-invalid'),
          ),
        if (automatic.isNotEmpty) ...[
          groupTitle(l10n.finesTypesAutomatic, first: true),
          // Daan legt uit wie deze boetes (niet) krijgt.
          ...[
            FinesDaan(
              noteRest,
              title: l10n.finesTypesNoteInjured,
              key: const ValueKey('fine-types-note'),
            ),
            const SizedBox(height: 10),
          ],
          ...list(automaticRows),
        ],
        groupTitle(l10n.finesTypesManual, first: automatic.isEmpty),
        ...list(manualRows),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: SecondaryButton(
            key: const ValueKey('fine-types-add'),
            icon: const Icon(PhosphorIconsBold.plus, size: 16),
            label: l10n.finesTypesAdd,
            onPressed: _saving ? null : _add,
          ),
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          key: const ValueKey('fine-types-save'),
          label: l10n.finesSave,
          expand: true,
          loading: _saving,
          onPressed: _saving || types.isEmpty ? null : () => _save(types),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Eén soort: naam (met wanneer hij automatisch komt), bedrag en acties.
class _TypeRow extends StatelessWidget {
  const _TypeRow({
    super.key,
    required this.type,
    required this.amount,
    required this.tried,
    required this.onAmountChanged,
    required this.trailing,
    this.trailingLabel,
    this.serverError,
  });

  final FineType type;
  final TextEditingController amount;
  final bool tried;
  final VoidCallback onAmountChanged;
  final Widget trailing;
  final String? trailingLabel;
  final String? serverError;

  /// De binnenruimte van een rij in de stickerlijst.
  static const EdgeInsets boardPadding = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 10,
  );

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);

    final invalid = tried && parseFineTypeCents(amount.text) == null;
    final hasError = invalid || serverError != null;
    final triggerLabel = type.triggerLabel;

    return Padding(
      padding: boardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type.label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: type.archived ? t.muted : t.ink,
                      ),
                    ),
                    if (triggerLabel != null)
                      Text(
                        triggerLabel,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.3,
                          color: t.muted,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '€',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: t.ink,
                ),
              ),
              const SizedBox(width: 4),
              SizedBox(
                width: 84,
                child: Semantics(
                  label:
                      '${type.label}, ${AppLocalizations.of(context).finesFormAmount}',
                  child: TextField(
                    key: ValueKey('fine-type-amount-${type.id}'),
                    controller: amount,
                    enabled: !type.archived,
                    textAlign: TextAlign.right,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => onAmountChanged(),
                    decoration: InputDecoration(
                      isDense: true,
                      // Compact veld, maar een tikvlak van 44 pt.
                      constraints: const BoxConstraints(minHeight: 44),
                      errorText: hasError ? '' : null,
                      errorStyle: const TextStyle(height: 0, fontSize: 0),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              if (trailingLabel case final label?)
                Semantics(label: label, child: trailing)
              else
                trailing,
            ],
          ),
          if (serverError case final message?)
            FinesFieldError(
              message,
              fontSize: 12,
              textAlign: TextAlign.right,
              top: 2,
            ),
        ],
      ),
    );
  }
}
