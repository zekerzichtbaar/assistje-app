import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/duties_repository.dart';
import '../../data/models/duties_models.dart';
import 'duties_ui.dart';

const _whoFields = ['member_key', 'player_id'];
const _multiFields = ['member_keys', 'member_key'];
const _groupFields = ['duty_group_id'];
const _rowFields = ['event_id', 'scheduled_for', 'starts_at', 'ends_at'];

/// Beurten inplannen, zoals `IndividualAssignmentModal` (één persoon, of bij
/// "Eén of meer personen" een paar aangevinkte namen, één beurt) en
/// `AssignmentModal` (groepen: rotatie of vaste groep, één of
/// meer datums/wedstrijden) in de PWA. [onSave] doet het verzoek en geeft
/// de fout terug; bij succes sluit de sheet met `true`.
///
/// In licht staat Daan boven de sheet met de uitleg (minste beurten
/// bovenaan, of hoe rotatie werkt); de delen zijn gescheiden door
/// stippellijnen.
Future<bool?> showDutyPlanSheet(
  BuildContext context, {
  required DutiesOverview overview,
  required Future<Object?> Function(DutyAssignmentDraft draft) onSave,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppSheet<bool>(
    context: context,
    title: overview.assignsPeople
        ? l10n.dutiesAssignmentFormTitleNew
        : (overview.isMatchBound
              ? l10n.dutiesPlanFormTitleMatches
              : l10n.dutiesPlanFormTitleDates),
    scrollable: true,
    above: _SheetDaan(
      overview.assignsPeople
          ? l10n.dutiesPlanDaanPeople
          : l10n.dutiesPlanDaanGroups,
    ),
    builder: (context) => DutyPlanForm(overview: overview, onSave: onSave),
  );
}

/// Eén beurt wijzigen (`EditAssignmentModal`). [onSave] krijgt de velden
/// voor `PATCH duties/assignments/{id}`. In licht zegt Daan bij een
/// persoonsdienst boven de sheet hoe de namen op volgorde staan.
Future<bool?> showDutyEditSheet(
  BuildContext context, {
  required DutiesOverview overview,
  required DutyAssignment assignment,
  required Future<Object?> Function(Map<String, Object?> changes) onSave,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppSheet<bool>(
    context: context,
    title: l10n.dutiesAssignmentFormTitleEdit,
    scrollable: true,
    above: overview.assignsPeople
        ? _SheetDaan(l10n.dutiesPlanDaanPeople)
        : null,
    builder: (context) => DutyEditForm(
      overview: overview,
      assignment: assignment,
      onSave: onSave,
    ),
  );
}

/// Licht: Daan boven een dienstsheet met de uitleg, rechts, 22 van de kant
/// (zoals bij Afmelden). De sheet laat hem weg in donker en zolang het
/// toetsenbord open is.
class _SheetDaan extends StatelessWidget {
  const _SheetDaan(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 22),
    child: DaanBubble(
      key: const ValueKey('duty-sheet-daan'),
      title: text,
      alignment: MainAxisAlignment.end,
    ),
  );
}

/// Tussen twee delen van een formulier: licht een stippellijn, donker
/// alleen lucht.
Widget _sectionGap(bool dark) => dark
    ? const SizedBox(height: 16)
    : const Padding(
        padding: EdgeInsets.symmetric(vertical: 14),
        child: StickerDivider(),
      );

/// De hoofdactie: in licht 52 hoog (zoals Afmelden en Profiel); de letter
/// blijft die van [PrimaryButton].
Widget _saveButton({
  required Key key,
  required bool dark,
  required String label,
  required bool busy,
  required VoidCallback onPressed,
}) => ConstrainedBox(
  constraints: BoxConstraints(minHeight: dark ? 0 : 52),
  child: PrimaryButton(
    key: key,
    label: label,
    expand: true,
    loading: busy,
    onPressed: busy ? null : onPressed,
  ),
);

/// Licht: een kleine stickerknop met tekst (en een icoon) in een sheet:
/// wit, 40 hoog, ronding 12, schaduw 2, tikvlak 44.
Widget _sheetSticker({
  required Key key,
  required String label,
  required VoidCallback? onTap,
  IconData? icon,
}) => DutiesStickerButton(
  key: key,
  label: label,
  height: 40,
  radius: 12,
  lift: StickerLift.dot,
  padding: const EdgeInsets.symmetric(horizontal: 12),
  tooltip: false,
  onTap: onTap,
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (icon != null) ...[
        Icon(icon, size: 14, color: AssistjeDesign.ink),
        const SizedBox(width: 6),
      ],
      Flexible(
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AssistjeDesign.ink,
          ),
        ),
      ),
    ],
  ),
);

/// De invoer van één datum- of wedstrijdregel.
class _Row {
  _Row({this.date, this.eventId, this.from, this.to, String? notes})
    : notes = TextEditingController(text: notes ?? '');

  String? date;
  int? eventId;
  String? from;
  String? to;
  final TextEditingController notes;

  DutyDateRow toDraft({required bool match}) => DutyDateRow(
    date: match ? null : date,
    eventId: match ? eventId : null,
    startsAt: from,
    endsAt: to,
    notes: notes.text,
  );
}

/// Gemeenschappelijk voor beide formulieren: bezig/fout/sluiten.
mixin _FormRun<T extends StatefulWidget> on State<T> {
  bool busy = false;
  bool tried = false;
  Object? error;

  Future<void> run(Future<Object?> Function() request) async {
    setState(() {
      busy = true;
      error = null;
    });
    final result = await request();
    if (!mounted) return;
    if (result == null) {
      Navigator.of(context).pop(true);
      return;
    }
    unawaited(Haptics.error());
    setState(() {
      busy = false;
      error = result;
    });
  }
}

class DutyPlanForm extends StatefulWidget {
  const DutyPlanForm({super.key, required this.overview, required this.onSave});

  final DutiesOverview overview;
  final Future<Object?> Function(DutyAssignmentDraft draft) onSave;

  @override
  State<DutyPlanForm> createState() => _DutyPlanFormState();
}

class _DutyPlanFormState extends State<DutyPlanForm>
    with _FormRun<DutyPlanForm> {
  DutiesOverview get _o => widget.overview;

  late String? _memberKey = _o.suggestedMemberKey;

  /// Bij "Eén of meer": de aangevinkte namen; niemand vooraf aangevinkt.
  final Set<String> _memberKeys = {};
  String _mode = 'rotate';
  late int? _groupId = _o.groups.isEmpty ? null : _o.groups.first.id;
  final List<_Row> _rows = [_Row()];

  @override
  void dispose() {
    for (final row in _rows) {
      row.notes.dispose();
    }
    super.dispose();
  }

  bool get _rowsComplete =>
      _rows.every((r) => _o.isMatchBound ? r.eventId != null : r.date != null);

  void _addRow() => setState(() => _rows.add(_Row()));

  void _removeRow(int index) {
    final removed = _rows.removeAt(index);
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => removed.notes.dispose(),
    );
  }

  String _addRowLabel(AppLocalizations l10n) =>
      _o.isMatchBound ? l10n.dutiesFormAddMatchRow : l10n.dutiesFormAddDateRow;

  Future<void> _save() async {
    setState(() => tried = true);
    if (_o.isIndividual && _memberKey == null) return;
    if (_o.isMulti && _memberKeys.isEmpty) return;
    if (!_o.assignsPeople && _mode == 'single' && _groupId == null) return;
    if (!_rowsComplete) return;
    final mode = _o.isMulti
        ? 'multi'
        : (_o.isIndividual ? 'individual' : _mode);
    await run(
      () => widget.onSave(
        DutyAssignmentDraft(
          dutyTypeId: _o.dutyTypeId,
          mode: mode,
          memberKey: mode == 'individual' ? _memberKey : null,
          // In de volgorde van de lijst (minste beurten eerst).
          memberKeys: mode == 'multi'
              ? [
                  for (final p in _o.peopleByCount)
                    if (_memberKeys.contains(p.key)) p.key,
                ]
              : const [],
          groupId: mode == 'single' ? _groupId : null,
          dates: [for (final r in _rows) r.toDraft(match: _o.isMatchBound)],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final error = this.error;
    // Licht: de uitleg "minste beurten eerst" zegt Daan boven de sheet.
    final hintStyle = dark
        ? TextStyle(fontSize: 12, color: t.muted)
        : TextStyle(fontSize: 13, color: t.inkSoft);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null &&
            !isDutiesFieldError(
              error,
              [..._whoFields, ..._multiFields, ..._groupFields],
              prefixes: const ['dates'],
            ))
          DutiesErrorText(
            dutiesErrorText(l10n, error),
            key: const ValueKey('duty-plan-form-error'),
          ),
        if (_o.isMulti) ...[
          DutiesFieldLabel(l10n.dutiesFormWho),
          // Lucht tussen label en kader: anders valt de kaderrand binnen het
          // label (en meet de contrastaudit de rand i.p.v. de tekst).
          const SizedBox(height: 4),
          _PersonChecklist(
            key: const ValueKey('duty-plan-form-who-multi'),
            people: _o.peopleByCount,
            selected: _memberKeys,
            enabled: !busy,
            onToggle: (key, checked) => setState(() {
              if (checked) {
                _memberKeys.add(key);
              } else {
                _memberKeys.remove(key);
              }
            }),
          ),
          if (dutiesFieldError(error, _multiFields) ??
                  (tried && _memberKeys.isEmpty
                      ? l10n.dutiesFormWhoRequired
                      : null)
              case final message?)
            DutiesErrorText(
              message,
              key: const ValueKey('duty-plan-form-who-error'),
              bottom: 0,
            ),
          Padding(
            padding: EdgeInsets.only(top: dark ? 4 : 6),
            child: Text(
              dark
                  ? '${l10n.dutiesFormWhoMultiCount(_memberKeys.length)} · '
                        '${l10n.dutiesFormWhoSorted}'
                  : l10n.dutiesFormWhoMultiCount(_memberKeys.length),
              key: const ValueKey('duty-plan-form-who-count'),
              style: hintStyle,
            ),
          ),
        ] else if (_o.isIndividual) ...[
          DutiesFieldLabel(l10n.dutiesFormWho),
          _PersonDropdown(
            key: const ValueKey('duty-plan-form-who'),
            people: _o.peopleByCount,
            value: _memberKey,
            enabled: !busy,
            onChanged: (key) => setState(() => _memberKey = key),
            errorText:
                dutiesFieldError(error, _whoFields) ??
                (tried && _memberKey == null
                    ? l10n.dutiesFormWhoRequired
                    : null),
          ),
          if (dark)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(l10n.dutiesFormWhoSorted, style: hintStyle),
            ),
        ] else ...[
          DutiesFieldLabel(l10n.dutiesFormMode),
          Wrap(
            spacing: 6,
            children: [
              for (final (mode, label) in [
                ('rotate', l10n.dutiesFormModeRotate),
                ('single', l10n.dutiesFormModeSingle),
              ])
                StickerChoicePill(
                  key: ValueKey('duty-plan-form-mode-$mode'),
                  label: label,
                  selected: _mode == mode,
                  onTap: busy
                      ? null
                      : () {
                          Haptics.selection();
                          setState(() => _mode = mode);
                        },
                ),
            ],
          ),
          if (_mode == 'single') ...[
            const SizedBox(height: 12),
            DutiesFieldLabel(l10n.dutiesFormGroup),
            _GroupDropdown(
              key: const ValueKey('duty-plan-form-group'),
              groups: _o.groups,
              value: _groupId,
              enabled: !busy,
              onChanged: (id) => setState(() => _groupId = id),
              errorText:
                  dutiesFieldError(error, _groupFields) ??
                  (tried && _groupId == null
                      ? l10n.dutiesFormGroupRequired
                      : null),
            ),
          ],
        ],
        for (final (index, row) in _rows.indexed) ...[
          _sectionGap(dark),
          if (_rows.length > 1)
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${index + 1}.',
                    style: dark
                        ? TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: t.inkSoft,
                          )
                        : DutiesSectionTitle.style(),
                  ),
                ),
                if (dark)
                  TextButton(
                    key: ValueKey('duty-plan-form-row-$index-remove'),
                    onPressed: busy ? null : () => _removeRow(index),
                    style: TextButton.styleFrom(foregroundColor: t.muted),
                    child: Text(l10n.dutiesFormRemoveRow),
                  )
                else
                  _sheetSticker(
                    key: ValueKey('duty-plan-form-row-$index-remove'),
                    label: l10n.dutiesFormRemoveRow,
                    icon: PhosphorIconsBold.x,
                    onTap: busy ? null : () => _removeRow(index),
                  ),
              ],
            ),
          if (_rows.length > 1 && !dark) const SizedBox(height: 8),
          _RowFields(
            keyPrefix: 'duty-plan-form-row-$index',
            row: row,
            matches: _o.matches,
            match: _o.isMatchBound,
            enabled: !busy,
            onChanged: () => setState(() {}),
            requiredError: tried
                ? (_o.isMatchBound
                      ? (row.eventId == null
                            ? l10n.dutiesFormMatchRequired
                            : null)
                      : (row.date == null ? l10n.dutiesFormDateRequired : null))
                : null,
            fieldError: dutiesFieldError(error, [
              'dates.$index.event_id',
              'dates.$index.date',
              'dates.$index.starts_at',
              'dates.$index.ends_at',
              'dates.$index.notes',
              if (index == 0) 'dates',
            ]),
          ),
        ],
        if (!_o.assignsPeople) ...[
          if (!dark) const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: dark
                ? TextButton.icon(
                    key: const ValueKey('duty-plan-form-add-row'),
                    onPressed: busy ? null : _addRow,
                    icon: const Icon(PhosphorIconsBold.plus, size: 14),
                    label: Text(_addRowLabel(l10n)),
                  )
                : _sheetSticker(
                    key: const ValueKey('duty-plan-form-add-row'),
                    label: _addRowLabel(l10n),
                    icon: PhosphorIconsBold.plus,
                    onTap: busy ? null : _addRow,
                  ),
          ),
        ],
        SizedBox(height: dark ? 16 : 20),
        _saveButton(
          key: const ValueKey('duty-plan-form-save'),
          dark: dark,
          label: l10n.dutiesSave,
          busy: busy,
          onPressed: _save,
        ),
        const SizedBox(height: 8),
        TextButton(
          key: const ValueKey('duty-plan-form-cancel'),
          onPressed: busy ? null : () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(foregroundColor: t.muted),
          child: Text(l10n.dutiesCancel),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class DutyEditForm extends StatefulWidget {
  const DutyEditForm({
    super.key,
    required this.overview,
    required this.assignment,
    required this.onSave,
  });

  final DutiesOverview overview;
  final DutyAssignment assignment;
  final Future<Object?> Function(Map<String, Object?> changes) onSave;

  @override
  State<DutyEditForm> createState() => _DutyEditFormState();
}

class _DutyEditFormState extends State<DutyEditForm>
    with _FormRun<DutyEditForm> {
  DutiesOverview get _o => widget.overview;

  late String? _memberKey = widget.assignment.memberKey;
  late int? _groupId = widget.assignment.groupId;
  late final _Row _row = _Row(
    date: widget.assignment.scheduledFor.isEmpty
        ? null
        : widget.assignment.scheduledFor,
    eventId: widget.assignment.eventId,
    from: widget.assignment.startsAt,
    to: widget.assignment.endsAt,
    notes: widget.assignment.notes,
  );

  @override
  void dispose() {
    _row.notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => tried = true);
    if (_o.assignsPeople && _memberKey == null) return;
    if (!_o.assignsPeople && _groupId == null) return;
    if (_o.isMatchBound ? _row.eventId == null : _row.date == null) return;
    final note = _row.notes.text.trim();
    await run(
      () => widget.onSave({
        // Bij "Eén of meer" is elke naam een eigen beurt: wijzigen gaat per
        // persoon, net als individueel.
        if (_o.assignsPeople)
          'member_key': _memberKey
        else
          'duty_group_id': _groupId,
        if (_o.isMatchBound)
          'event_id': _row.eventId
        else
          'scheduled_for': _row.date,
        'starts_at': _row.from,
        'ends_at': _row.to,
        'notes': note.isEmpty ? null : note,
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final error = this.error;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null &&
            !isDutiesFieldError(error, [
              ..._whoFields,
              ..._groupFields,
              ..._rowFields,
              'notes',
            ]))
          DutiesErrorText(
            dutiesErrorText(l10n, error),
            key: const ValueKey('duty-edit-form-error'),
          ),
        if (_o.assignsPeople) ...[
          DutiesFieldLabel(l10n.dutiesFormWho),
          _PersonDropdown(
            key: const ValueKey('duty-edit-form-who'),
            people: _o.peopleByCount,
            value: _memberKey,
            enabled: !busy,
            onChanged: (key) => setState(() => _memberKey = key),
            errorText:
                dutiesFieldError(error, _whoFields) ??
                (tried && _memberKey == null
                    ? l10n.dutiesFormWhoRequired
                    : null),
          ),
        ] else ...[
          DutiesFieldLabel(l10n.dutiesFormGroup),
          _GroupDropdown(
            key: const ValueKey('duty-edit-form-group'),
            groups: _o.groups,
            value: _groupId,
            enabled: !busy,
            onChanged: (id) => setState(() => _groupId = id),
            errorText:
                dutiesFieldError(error, _groupFields) ??
                (tried && _groupId == null
                    ? l10n.dutiesFormGroupRequired
                    : null),
          ),
        ],
        _sectionGap(dark),
        _RowFields(
          keyPrefix: 'duty-edit-form',
          row: _row,
          matches: _o.matches,
          match: _o.isMatchBound,
          enabled: !busy,
          onChanged: () => setState(() {}),
          requiredError: tried
              ? (_o.isMatchBound
                    ? (_row.eventId == null
                          ? l10n.dutiesFormMatchRequired
                          : null)
                    : (_row.date == null ? l10n.dutiesFormDateRequired : null))
              : null,
          fieldError: dutiesFieldError(error, [..._rowFields, 'notes']),
        ),
        SizedBox(height: dark ? 16 : 20),
        _saveButton(
          key: const ValueKey('duty-edit-form-save'),
          dark: dark,
          label: l10n.dutiesSave,
          busy: busy,
          onPressed: _save,
        ),
        const SizedBox(height: 8),
        TextButton(
          key: const ValueKey('duty-edit-form-cancel'),
          onPressed: busy ? null : () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(foregroundColor: t.muted),
          child: Text(l10n.dutiesCancel),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Wedstrijd of datum, van/tot en notitie van één regel.
class _RowFields extends StatelessWidget {
  const _RowFields({
    required this.keyPrefix,
    required this.row,
    required this.matches,
    required this.match,
    required this.enabled,
    required this.onChanged,
    this.requiredError,
    this.fieldError,
  });

  final String keyPrefix;
  final _Row row;
  final List<DutyMatch> matches;
  final bool match;
  final bool enabled;
  final VoidCallback onChanged;
  final String? requiredError;
  final String? fieldError;

  Future<void> _pickDate(BuildContext context) async {
    unawaited(Haptics.selection());
    final now = DateTime.now();
    final current = row.date == null ? null : DateTime.tryParse(row.date!);
    final picked = await showAppDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3, 12, 31),
    );
    if (picked == null) return;
    row.date =
        '${picked.year.toString().padLeft(4, '0')}-'
        '${picked.month.toString().padLeft(2, '0')}-'
        '${picked.day.toString().padLeft(2, '0')}';
    onChanged();
  }

  Future<void> _pickTime(BuildContext context, {required bool from}) async {
    unawaited(Haptics.selection());
    final current = from ? row.from : row.to;
    final parts = current?.split(':');
    final initial = parts != null && parts.length >= 2
        ? TimeOfDay(
            hour: int.tryParse(parts[0]) ?? 12,
            minute: int.tryParse(parts[1]) ?? 0,
          )
        : const TimeOfDay(hour: 12, minute: 0);
    final picked = await showAppTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked == null) return;
    final value =
        '${picked.hour.toString().padLeft(2, '0')}:'
        '${picked.minute.toString().padLeft(2, '0')}';
    if (from) {
      row.from = value;
    } else {
      row.to = value;
    }
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = fieldError ?? requiredError;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (match) ...[
          DutiesFieldLabel(l10n.dutiesFormMatch),
          AppSelectField<int>(
            key: ValueKey('$keyPrefix-match'),
            value: matches.any((m) => m.id == row.eventId) ? row.eventId : null,
            hint: l10n.dutiesFormMatchHint,
            sheetTitle: l10n.dutiesFormMatch,
            errorText: error,
            options: [
              for (final m in matches)
                AppSelectOption(
                  value: m.id,
                  label: '${dutiesDateLabel(m.date)} · ${m.label}',
                ),
            ],
            onChanged: enabled
                ? (id) {
                    row.eventId = id;
                    onChanged();
                  }
                : null,
          ),
        ] else ...[
          DutiesFieldLabel(l10n.dutiesFormDate),
          _PickerField(
            key: ValueKey('$keyPrefix-date'),
            icon: PhosphorIconsBold.calendarBlank,
            text: row.date == null
                ? l10n.dutiesFormDateHint
                : dutiesDateLabel(row.date!),
            placeholder: row.date == null,
            errorText: error,
            onTap: enabled ? () => _pickDate(context) : null,
          ),
        ],
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final from in [true, false]) ...[
              if (!from) const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DutiesFieldLabel(
                      from ? l10n.dutiesFormFrom : l10n.dutiesFormTo,
                    ),
                    _PickerField(
                      key: ValueKey('$keyPrefix-${from ? 'from' : 'to'}'),
                      icon: PhosphorIconsBold.clock,
                      text: _timeText(from ? row.from : row.to),
                      placeholder: (from ? row.from : row.to) == null,
                      onTap: enabled
                          ? () => _pickTime(context, from: from)
                          : null,
                      onClear: enabled && (from ? row.from : row.to) != null
                          ? () {
                              if (from) {
                                row.from = null;
                              } else {
                                row.to = null;
                              }
                              onChanged();
                            }
                          : null,
                      clearLabel: l10n.dutiesFormClear,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        DutiesFieldLabel(l10n.dutiesFormNotes),
        TextField(
          key: ValueKey('$keyPrefix-notes'),
          controller: row.notes,
          enabled: enabled,
          maxLength: 255,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(counterText: ''),
        ),
      ],
    );
  }
}

String _timeText(String? time) =>
    time == null ? '--:--' : dutiesTimeLabel(time);

/// Een tikveld dat een kiezer opent (datum/tijd).
class _PickerField extends StatelessWidget {
  const _PickerField({
    super.key,
    required this.icon,
    required this.text,
    required this.placeholder,
    this.onTap,
    this.onClear,
    this.clearLabel,
    this.errorText,
  });

  final IconData icon;
  final String text;
  final bool placeholder;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final String? clearLabel;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    // Licht: het invoerveld van het thema (crème, inkrand, ronding 14) met
    // iconen in inkt en een gekozen waarde in 600, zoals de vakantiesheet.
    final iconColor = dark || placeholder ? t.muted : AssistjeDesign.ink;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(
        dark ? AssistjeTokens.radiusXl : AssistjeDesign.buttonRadius,
      ),
      child: InputDecorator(
        decoration: InputDecoration(
          errorText: errorText,
          prefixIcon: Icon(icon, size: 16, color: iconColor),
          suffixIcon: onClear == null
              ? null
              : IconButton(
                  tooltip: clearLabel,
                  icon: Icon(
                    PhosphorIconsBold.x,
                    size: 14,
                    color: dark ? t.muted : AssistjeDesign.ink,
                  ),
                  onPressed: onClear,
                ),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 15,
            fontWeight: dark || placeholder ? null : FontWeight.w600,
            color: placeholder ? t.muted : t.ink,
          ),
        ),
      ),
    );
  }
}

class _PersonDropdown extends StatelessWidget {
  const _PersonDropdown({
    super.key,
    required this.people,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.errorText,
  });

  final List<DutyPerson> people;
  final String? value;
  final bool enabled;
  final ValueChanged<String?> onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppSelectField<String>(
      value: people.any((p) => p.key == value) ? value : null,
      hint: l10n.dutiesFormWhoHint,
      errorText: errorText,
      options: [
        for (final p in people)
          AppSelectOption(
            value: p.key,
            label: '${dutiesPersonLabel(l10n, p)} · ${p.count}×',
          ),
      ],
      onChanged: enabled ? onChanged : null,
    );
  }
}

/// Aanvinken wie er staat ("Eén of meer personen"), op aantal beurten.
class _PersonChecklist extends StatelessWidget {
  const _PersonChecklist({
    super.key,
    required this.people,
    required this.selected,
    required this.enabled,
    required this.onToggle,
  });

  final List<DutyPerson> people;
  final Set<String> selected;
  final bool enabled;
  final void Function(String key, bool checked) onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    if (people.isEmpty) {
      // Licht: Daan zegt het.
      if (!dark) {
        return DutiesDaan(
          l10n.dutiesNoPeople,
          key: const ValueKey('duty-plan-form-no-people'),
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          l10n.dutiesNoPeople,
          style: TextStyle(fontSize: 14, color: t.muted),
        ),
      );
    }
    return DutiesCheckList(
      children: [
        for (final person in people)
          StickerCheckTile(
            key: ValueKey('duty-plan-form-person-${person.key}'),
            dense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: dark ? 8 : 10),
            value: selected.contains(person.key),
            titleText: '${dutiesPersonLabel(l10n, person)} · ${person.count}×',
            onChanged: enabled
                ? (checked) {
                    Haptics.selection();
                    onToggle(person.key, checked);
                  }
                : null,
            title: Text(
              '${dutiesPersonLabel(l10n, person)} · ${person.count}×',
              style: TextStyle(
                fontSize: dark ? 14 : 15,
                fontWeight: dark ? null : FontWeight.w600,
                color: t.ink,
              ),
            ),
          ),
      ],
    );
  }
}

class _GroupDropdown extends StatelessWidget {
  const _GroupDropdown({
    super.key,
    required this.groups,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.errorText,
  });

  final List<DutyGroup> groups;
  final int? value;
  final bool enabled;
  final ValueChanged<int?> onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppSelectField<int>(
      value: groups.any((g) => g.id == value) ? value : null,
      hint: l10n.dutiesFormGroupHint,
      errorText: errorText,
      options: [
        for (final g in groups)
          AppSelectOption(value: g.id, label: '${g.name} (${g.count}×)'),
      ],
      onChanged: enabled ? onChanged : null,
    );
  }
}
