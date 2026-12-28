import 'package:flutter/material.dart';

import '../../../../core/api/api_client.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../application/money.dart';
import '../../data/fines_repository.dart';
import '../../data/models/fines_models.dart';
import 'fines_ui.dart';

/// Wat het uitdeelformulier instuurt.
class FineDraft {
  const FineDraft({
    required this.targets,
    required this.typeId,
    required this.amountCents,
    this.description,
    this.onceKey,
  });

  final FineTargets targets;
  final int typeId;
  final int amountCents;
  final String? description;

  /// Same for every retry of this form, so nobody gets the fine twice.
  final String? onceKey;
}

/// Hoogste bedrag van één boete (`amount_cents` max. 100000).
const int maxFineCents = 100000;

/// "Boete uitdelen": wie (hele team of een selectie), soort, bedrag en
/// omschrijving. [onSubmit] doet het verzoek en geeft de fout terug (of
/// `null`); bij succes sluit de sheet met `true`.
///
/// Daan staat boven de sheet met de uitleg dat nieuwe boetes in de
/// lopende periode komen; de secties zijn gescheiden door stippellijnen.
Future<bool?> showFineFormSheet(
  BuildContext context, {
  required List<FineRow> people,
  required List<FineType> types,
  required Future<Object?> Function(FineDraft draft) onSubmit,
  String? preselectedKey,
}) {
  final l10n = AppLocalizations.of(context);
  final guard = SheetGuard();
  return showAppSheet<bool>(
    context: context,
    guard: guard,
    title: l10n.finesFormTitle,
    scrollable: true,
    // Zonder soorten zegt Daan in de sheet zelf wat er moet gebeuren.
    above: types.isEmpty
        ? null
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: DaanBubble(
              presenter: Presenter.daanTreasurer,
              key: const ValueKey('fine-form-daan'),
              title: l10n.finesFormCurrentPeriodNote,
              alignment: MainAxisAlignment.end,
            ),
          ),
    builder: (context) => FineForm(
      people: people,
      types: types,
      onSubmit: onSubmit,
      preselectedKey: preselectedKey,
      guard: guard,
    ),
  );
}

class FineForm extends StatefulWidget {
  const FineForm({
    super.key,
    required this.people,
    required this.types,
    required this.onSubmit,
    this.preselectedKey,
    this.guard,
  });

  final List<FineRow> people;
  final List<FineType> types;
  final Future<Object?> Function(FineDraft draft) onSubmit;
  final String? preselectedKey;
  final SheetGuard? guard;

  @override
  State<FineForm> createState() => _FineFormState();
}

class _FineFormState extends State<FineForm> {
  final _amount = TextEditingController();
  final _description = TextEditingController();
  late final Set<String> _selected = {?widget.preselectedKey};
  bool _everyone = false;
  FineType? _type;
  bool _saving = false;
  bool _tried = false;
  Object? _error;

  /// One per form: a new form can give the very same fine on purpose.
  final _onceKey = newOnceKey();

  /// The message about the first thing that still has to be chosen.
  final _missing = GlobalKey();

  @override
  void initState() {
    super.initState();
    widget.guard?.unsaved = () =>
        _everyone ||
        _type != null ||
        _selected.any((key) => key != widget.preselectedKey) ||
        _amount.text.isNotEmpty ||
        _description.text.trim().isNotEmpty;
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  void _pickType(FineType type) {
    Haptics.selection();
    setState(() {
      _type = type;
      _amount.text = centsToInput(type.defaultCents);
    });
  }

  void _togglePerson(String key) {
    Haptics.selection();
    setState(() {
      _everyone = false;
      if (!_selected.remove(key)) _selected.add(key);
    });
  }

  int? get _cents {
    final cents = parseEuroToCents(_amount.text);
    if (cents == null || cents < 0 || cents > maxFineCents) return null;
    return cents;
  }

  bool get _hasPeople => _everyone || _selected.isNotEmpty;

  FineTargets get _targets {
    if (_everyone) return const FineTargets.everyone();
    final players = <int>[];
    final users = <int>[];
    for (final row in widget.people) {
      if (!_selected.contains(row.key)) continue;
      if (row.playerId != null) {
        players.add(row.playerId!);
      } else if (row.userId != null) {
        users.add(row.userId!);
      }
    }
    return FineTargets(playerIds: players, userIds: users);
  }

  Future<void> _submit() async {
    setState(() => _tried = true);
    final type = _type;
    final cents = _cents;
    if (!_hasPeople || type == null || cents == null) {
      showFirstFormError(_missing);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final description = _description.text.trim();
    final error = await widget.onSubmit(
      FineDraft(
        targets: _targets,
        typeId: type.id,
        amountCents: cents,
        description: description.isEmpty ? null : description,
        onceKey: _onceKey,
      ),
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _saving = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final error = _error;
    final amountError =
        finesFieldError(error, 'amount_cents') ??
        (_tried && _cents == null ? l10n.finesFormAmountInvalid : null);

    if (widget.types.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: FinesDaan(
          l10n.finesNoTypes,
          key: const ValueKey('fine-form-no-types'),
        ),
      );
    }

    // 6 tussen label en keuzes (de pillen hebben zelf 4 tikruimte).
    const choiceGap = 6.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null)
          FinesFormError(
            finesErrorText(l10n, error),
            key: const ValueKey('fine-form-error'),
          ),

        // Licht zegt Daan dit boven de sheet.
        FinesFieldLabel(l10n.finesFormWho),
        const SizedBox(height: choiceGap),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            StickerChoicePill(
              key: const ValueKey('fine-form-everyone'),
              label: l10n.finesFormEveryone,
              selected: _everyone,
              onTap: () {
                Haptics.selection();
                setState(() {
                  _everyone = !_everyone;
                  if (_everyone) _selected.clear();
                });
              },
            ),
            for (final row in widget.people)
              StickerChoicePill(
                key: ValueKey('fine-form-person-${row.key}'),
                label: row.name,
                selected: _selected.contains(row.key),
                onTap: () => _togglePerson(row.key),
              ),
          ],
        ),
        if (_tried && !_hasPeople)
          KeyedSubtree(
            key: _missing,
            child: FinesFieldError(
              l10n.finesFormNoPerson,
              key: const ValueKey('fine-form-no-person'),
            ),
          ),
        const FinesSheetDivider(),
        FinesFieldLabel(l10n.finesFormType),
        const SizedBox(height: choiceGap),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final type in widget.types)
              StickerChoicePill(
                key: ValueKey('fine-form-type-${type.id}'),
                label: '${type.label} · ${formatCents(type.defaultCents)}',
                selected: _type?.id == type.id,
                onTap: () => _pickType(type),
              ),
          ],
        ),
        if (_tried && _type == null)
          KeyedSubtree(
            key: _hasPeople ? _missing : null,
            child: FinesFieldError(
              l10n.finesFormNoType,
              key: const ValueKey('fine-form-no-type'),
            ),
          ),
        const FinesSheetDivider(),
        FinesFieldLabel(
          l10n.finesFormAmount,
          field: TextField(
            key: const ValueKey('fine-form-amount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: l10n.finesFormAmountHint,
              errorText: amountError,
            ),
          ),
        ),
        const SizedBox(height: 14),
        FinesFieldLabel(
          l10n.finesFormDescription,
          field: TextField(
            key: const ValueKey('fine-form-description'),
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
          key: const ValueKey('fine-form-submit'),
          label: l10n.finesFormSubmit,
          loading: _saving,
          onPressed: _saving ? null : _submit,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
