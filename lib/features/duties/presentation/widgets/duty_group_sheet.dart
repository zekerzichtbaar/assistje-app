import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/duties_models.dart';
import 'duties_ui.dart';

const _fields = ['name', 'member_keys', 'duty_type_id'];

/// Nieuwe groep, of (met [group]) groep bewerken of verwijderen, zoals
/// `GroupModal` in de PWA: naam plus leden uit [people] (`all_people`).
/// [onSave]/[onDelete] doen het verzoek en geven de fout terug; bij succes
/// sluit de sheet met `true`.
///
/// Labels in smalle hoofdletters, de leden als witte kaart met
/// stippellijnen, een melding en "niemand in de pool" uit Daans mond en
/// Opslaan 52 hoog in de clubkleur.
Future<bool?> showDutyGroupSheet(
  BuildContext context, {
  DutyGroup? group,
  required List<DutyPerson> people,
  required Future<Object?> Function(String name, List<String> memberKeys)
  onSave,
  Future<Object?> Function()? onDelete,
}) {
  final l10n = AppLocalizations.of(context);
  final guard = SheetGuard();
  return showAppSheet<bool>(
    context: context,
    guard: guard,
    title: group == null
        ? l10n.dutiesGroupFormTitleNew
        : l10n.dutiesGroupFormTitleEdit,
    scrollable: true,
    builder: (context) => DutyGroupForm(
      group: group,
      people: people,
      onSave: onSave,
      onDelete: onDelete,
      guard: guard,
    ),
  );
}

class DutyGroupForm extends StatefulWidget {
  const DutyGroupForm({
    super.key,
    this.group,
    required this.people,
    required this.onSave,
    this.onDelete,
    this.guard,
  });

  final SheetGuard? guard;

  final DutyGroup? group;
  final List<DutyPerson> people;
  final Future<Object?> Function(String name, List<String> memberKeys) onSave;
  final Future<Object?> Function()? onDelete;

  @override
  State<DutyGroupForm> createState() => _DutyGroupFormState();
}

class _DutyGroupFormState extends State<DutyGroupForm> {
  late final _name = TextEditingController(text: widget.group?.name ?? '');
  late final List<String> _members = [
    for (final m in widget.group?.members ?? const <DutyMember>[]) m.key,
  ];
  final _nameKey = GlobalKey();
  bool _busy = false;
  bool _tried = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    final name = _name.text;
    final members = {..._members};
    widget.guard?.unsaved = () =>
        _name.text != name || !setEquals(members, {..._members});
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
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
    unawaited(Haptics.error());
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  Future<void> _save() async {
    setState(() => _tried = true);
    if (_name.text.trim().isEmpty) {
      showFirstFormError(_nameKey);
      return;
    }
    // In de volgorde van de lijst, niet van aanvinken.
    final keys = [
      for (final p in widget.people)
        if (_members.contains(p.key)) p.key,
      for (final key in _members)
        if (!widget.people.any((p) => p.key == key)) key,
    ];
    await _run(() => widget.onSave(_name.text, keys));
  }

  Future<void> _delete() async {
    final onDelete = widget.onDelete;
    final group = widget.group;
    if (onDelete == null || group == null) return;
    final l10n = AppLocalizations.of(context);
    final planned = group.plannedCount;
    final question = planned == null
        ? l10n.dutiesGroupDeleteConfirm(group.count, group.name)
        : [
            l10n.dutiesGroupDeletePlanned(planned, group.name),
            if (group.count > planned) l10n.dutiesGroupDeleteKept,
          ].join(' ');
    if (!await confirmDuties(context, question)) {
      return;
    }
    await _run(onDelete);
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
        if (error != null && !isDutiesFieldError(error, _fields))
          DutiesErrorText(
            dutiesErrorText(l10n, error),
            key: const ValueKey('duty-group-form-error'),
          ),
        DutiesFieldLabel(
          l10n.dutiesGroupFormName,
          key: _nameKey,
          field: TextField(
            key: const ValueKey('duty-group-form-name'),
            controller: _name,
            maxLength: 80,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              counterText: '',
              hintText: l10n.dutiesGroupFormNameHint,
              errorText:
                  dutiesFieldError(error, const ['name']) ??
                  (_tried && _name.text.trim().isEmpty
                      ? l10n.dutiesGroupFormNameRequired
                      : null),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 14),
          child: StickerDivider(),
        ),
        DutiesFieldLabel(l10n.dutiesGroupFormMembers),
        if (widget.people.isEmpty)
          // Daan zegt het.
          DutiesDaan(
            l10n.dutiesNoPeople,
            key: const ValueKey('duty-group-form-no-people'),
          )
        else
          DutiesCheckList(
            children: [
              for (final person in widget.people)
                StickerCheckTile(
                  key: ValueKey('duty-group-form-member-${person.key}'),
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                  value: _members.contains(person.key),
                  titleText: dutiesPersonLabel(l10n, person),
                  onChanged: _busy
                      ? null
                      : (checked) {
                          Haptics.selection();
                          setState(() {
                            if (checked) {
                              _members.add(person.key);
                            } else {
                              _members.remove(person.key);
                            }
                          });
                        },
                  title: Text(
                    dutiesPersonLabel(l10n, person),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: t.ink,
                    ),
                  ),
                ),
            ],
          ),
        if (dutiesFieldError(error, const ['member_keys']) case final message?)
          DutiesErrorText(message, bottom: 0),
        const SizedBox(height: 20),
        // 52 hoog, zoals Afmelden en Profiel.
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: PrimaryButton(
            key: const ValueKey('duty-group-form-save'),
            // Nieuw: "Toevoegen"; een bestaande groep: "Opslaan".
            label: widget.group == null
                ? l10n.dutiesGroupFormSubmitNew
                : l10n.dutiesSave,
            expand: true,
            loading: _busy,
            onPressed: _busy ? null : _save,
          ),
        ),
        const SizedBox(height: 8),
        if (widget.onDelete != null)
          DangerButton(
            key: const ValueKey('duty-group-form-delete'),
            label: l10n.dutiesDelete,
            expand: true,
            onPressed: _busy ? null : _delete,
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}
