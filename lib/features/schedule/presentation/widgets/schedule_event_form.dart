import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/close_keyboard.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../application/schedule_controller.dart';
import '../../application/schedule_form_values.dart';
import '../../data/models/schedule_models.dart';
import 'schedule_fields.dart';

/// Max. lengtes zoals de API (`StoreEventRequest`).
const int scheduleTitleMax = 120;
const int scheduleVenueMax = 160;
const int scheduleNotesMax = 1000;
const int scheduleTeamMax = 120;

/// De tekening bij een soort event (`EventFormSheet.tsx`).
GlyphName scheduleTypeGlyph(ScheduleType type) => switch (type) {
  ScheduleType.training => GlyphName.tactics,
  ScheduleType.match => GlyphName.trophy,
  ScheduleType.activity => GlyphName.party,
};

/// Het event-formulier (`EventFormSheet.tsx`). Eerst wat moet: soort,
/// tegenstander met thuis/uit (wedstrijd), datum en starttijd; bij een nieuwe
/// training daarna wekelijks herhalen. Dan de kaart "Meer (hoeft niet)":
/// eindtijd, verzamelen, locatie, competitiesoort of titel, opmerking. Daarna
/// toeschouwers (activiteit), de boete-schakelaar en "alle volgende"
/// (training bewerken).
///
/// [onSubmit] verstuurt; bij succes roept het formulier [onSaved] aan.
/// Veldfouten (422) komen bij het veld, andere fouten als toast.
///
/// Daan bovenin (uitleg of formulierfout), daaronder platte kaarten met velden,
/// de schakelaars elk in hun eigen kaart, en Opslaan van 52.
class ScheduleEventForm extends StatefulWidget {
  const ScheduleEventForm({
    super.key,
    required this.data,
    required this.onSubmit,
    required this.onSaved,
    this.finesEnabled = false,
    this.type,
  });

  final ScheduleFormData data;

  /// Staat de boetepot aan? Alleen dan is de boete-schakelaar zinvol.
  final bool finesEnabled;

  /// The type a new event starts with; `null` = the team's default.
  final ScheduleType? type;
  final Future<ScheduleOutcome> Function(ScheduleDraft draft) onSubmit;
  final void Function(ScheduleWriteResult result) onSaved;

  @override
  State<ScheduleEventForm> createState() => _ScheduleEventFormState();
}

class _ScheduleEventFormState extends State<ScheduleEventForm> {
  late final ScheduleFormValues _values;
  late final TextEditingController _title;
  late final TextEditingController _venue;
  late final TextEditingController _notes;
  late final TextEditingController _opponent;

  bool _busy = false;
  String? _localError;
  ValidationException? _validation;

  /// What the form held when it opened, to know if there is anything to lose.
  late final Object _original;

  ScheduleEvent? get _event => widget.data.event;
  bool get _isEdit => widget.data.isEdit;
  ScheduleOptions get _options => widget.data.options;

  @override
  void initState() {
    super.initState();
    _values = ScheduleFormValues.initial(
      _options,
      event: _event,
      startType: widget.type,
    );
    _title = TextEditingController(text: _values.title);
    _venue = TextEditingController(text: _values.venue);
    _notes = TextEditingController(text: _values.notes);
    _opponent = TextEditingController(text: _values.opponent);
    _original = _values.snapshot;
    for (final field in [_title, _venue, _notes, _opponent]) {
      field.addListener(_readTexts);
    }
  }

  /// Rebuilds, because "is anything filled in" depends on the texts too.
  void _readTexts() {
    final before = _values.snapshot;
    _values
      ..title = _title.text
      ..venue = _venue.text
      ..notes = _notes.text
      ..opponent = _opponent.text;
    // The cursor moving also ends up here.
    if (_values.snapshot != before) _update(() {});
  }

  /// Something would be lost by leaving. Only switching the type of a new
  /// event is one tap, so that alone does not count.
  bool get _changed =>
      _values.snapshot !=
      (_isEdit
          ? _original
          : ScheduleFormValues.initial(
              _options,
              startType: _values.type,
            ).snapshot);

  late final _guard = SheetGuard()..unsaved = () => _changed;

  @override
  void dispose() {
    _title.dispose();
    _venue.dispose();
    _notes.dispose();
    _opponent.dispose();
    super.dispose();
  }

  String? _fieldError(String field) => _validation?.fieldError(field);

  void _update(VoidCallback change) => setState(() {
    change();
    _localError = null;
    _validation = null;
  });

  // --- Kiezers -------------------------------------------------------------

  Future<DateTime?> _pickDate(DateTime? current, {DateTime? first}) {
    unawaited(Haptics.selection());
    final now = DateTime.now();
    // Back to the start of this season: a match already played can still be
    // added. An existing event may be older.
    final firstDate =
        first ??
        (_isEdit
            ? DateTime(now.year - 2)
            : DateTime(now.month < 7 ? now.year - 1 : now.year, 7));
    var initial = current ?? first ?? now;
    if (initial.isBefore(firstDate)) initial = firstDate;
    return showAppDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: DateTime(now.year + 3, 12, 31),
    );
  }

  Future<ClockTime?> _pickTime(
    ClockTime? current, {
    ClockTime? fallback,
  }) async {
    unawaited(Haptics.selection());
    final base = current ?? fallback ?? (hour: 19, minute: 0);
    final picked = await showAppTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: base.hour, minute: base.minute),
    );
    return picked == null ? null : (hour: picked.hour, minute: picked.minute);
  }

  Future<void> _chooseDate() async {
    final picked = await _pickDate(_values.date);
    if (picked == null || !mounted) return;
    _update(() {
      _values.date = picked;
      final until = _values.recurUntil;
      final earliest = _values.earliestRecurUntil!;
      if (until != null && until.isBefore(earliest)) {
        _values.recurUntil = earliest;
      }
    });
  }

  Future<void> _chooseRecurUntil() async {
    final now = DateTime.now();
    final first =
        _values.earliestRecurUntil ??
        DateTime(now.year, now.month, now.day + 7);
    final picked = await _pickDate(
      // Opens a month on: on the first day "done" would be a series of two.
      _values.recurUntil ?? DateTime(first.year, first.month, first.day + 21),
      first: first,
    );
    if (picked == null || !mounted) return;
    _update(() => _values.recurUntil = picked);
  }

  Future<void> _chooseTime(String which) async {
    final current = switch (which) {
      'start' => _values.start,
      'end' => _values.end,
      _ => _values.meet,
    };
    final picked = await _pickTime(current, fallback: _values.start);
    if (picked == null || !mounted) return;
    _update(() {
      switch (which) {
        case 'start':
          _values.start = picked;
        case 'end':
          _values.end = picked;
        default:
          _values.meet = picked;
      }
    });
  }

  // --- Versturen -----------------------------------------------------------

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    closeKeyboard();

    // Same names as the server's, so both land at the same field.
    final errors = <String, List<String>>{
      if (_values.date == null) 'starts_at': [l10n.scheduleDateRequired],
      if (_values.start == null) 'start_time': [l10n.scheduleTimeRequired],
      if (_values.meetsTooLate) 'meet_at': [l10n.scheduleMeetTooLate],
      if (_values.type == ScheduleType.match && _values.opponent.trim().isEmpty)
        'away_team': [l10n.scheduleOpponentRequired],
      if (!_isEdit &&
          _values.type == ScheduleType.training &&
          _values.recurring &&
          _values.recurUntil == null)
        'recur_until': [l10n.scheduleRecurUntilRequired],
    };
    if (errors.isNotEmpty) {
      _showErrors(
        ValidationException(errors: errors),
        _values.date == null && _values.start == null
            ? [
                l10n.scheduleStartRequired,
                for (final MapEntry(:key, :value) in errors.entries)
                  if (key != 'starts_at' && key != 'start_time') value.first,
              ]
            : [for (final messages in errors.values) messages.first],
      );
      return;
    }

    final draft = _values.toDraft(
      teamName: _options.teamName,
      isEdit: _isEdit,
      originalType: _event?.scheduleType,
    );
    if (draft == null) return;

    setState(() {
      _busy = true;
      _validation = null;
      _localError = null;
    });
    final outcome = await widget.onSubmit(draft);
    if (!mounted) return;
    final result = outcome.result;
    if (result != null) {
      // Stays busy until the next screen is there.
      widget.onSaved(result);
      return;
    }
    final error = outcome.error;
    setState(() => _busy = false);
    if (error is ValidationException) {
      final messages = [
        for (final field in error.errors.keys) ?error.fieldError(field),
      ];
      _showErrors(
        error,
        messages.isEmpty ? [scheduleErrorText(l10n, error)] : messages,
      );
    } else {
      showScheduleError(context, l10n.scheduleSaveFailed, error);
    }
  }

  /// Each error at its field, and all of them said by Daan. Then to the first
  /// wrong field; one that is not in this form is only with Daan.
  void _showErrors(ValidationException error, List<String> messages) {
    setState(() {
      _validation = error;
      _localError = messages.toSet().join(' ');
    });
    for (final MapEntry(key: field, value: anchor) in _anchors.entries) {
      if (error.fieldError(field) == null || anchor.currentContext == null) {
        continue;
      }
      showFirstFormError(anchor);
      return;
    }
    unawaited(Haptics.error());
    _showDaan();
  }

  /// The fields that can be wrong, from top to bottom.
  final _anchors = {
    for (final field in const [
      'type',
      'home_team',
      'away_team',
      'starts_at',
      'start_time',
      'recur_until',
      'ends_at',
      'meet_at',
      'venue',
      'competition',
      'title',
      'notes',
    ])
      field: GlobalKey(),
  };

  Widget _anchor(String field, Widget child) =>
      KeyedSubtree(key: _anchors[field], child: child);

  /// Terug naar boven, waar Daan de formulierfout zegt; Opslaan staat onderaan,
  /// dus anders zie je hem niet.
  void _showDaan() {
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null) return;
    unawaited(
      position.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      ),
    );
  }

  // --- Velden -------------------------------------

  /// De veldfout klein in `dangerText`.
  TextStyle? get _errorStyle => SettingsHint.boardErrorStyle(context);
  int? get _errorMaxLines => 3;

  Widget _venueField(AppLocalizations l10n) => TextField(
    key: const ValueKey('schedule-venue'),
    controller: _venue,
    enabled: !_busy,
    textCapitalization: TextCapitalization.sentences,
    inputFormatters: [LengthLimitingTextInputFormatter(scheduleVenueMax)],
    decoration: InputDecoration(
      hintText: l10n.scheduleVenueHint,
      errorText: _fieldError('venue'),
      errorStyle: _errorStyle,
      errorMaxLines: _errorMaxLines,
    ),
  );

  Widget _opponentField(AppLocalizations l10n) => TextField(
    key: const ValueKey('schedule-opponent'),
    controller: _opponent,
    enabled: !_busy,
    textCapitalization: TextCapitalization.words,
    inputFormatters: [LengthLimitingTextInputFormatter(scheduleTeamMax)],
    decoration: InputDecoration(
      hintText: l10n.scheduleOpponentHint,
      errorText:
          _fieldError(_values.isHome ? 'away_team' : 'home_team') ??
          _fieldError('away_team') ??
          _fieldError('home_team'),
      errorStyle: _errorStyle,
      errorMaxLines: _errorMaxLines,
    ),
  );

  Widget _titleField(AppLocalizations l10n) => TextField(
    key: const ValueKey('schedule-title'),
    controller: _title,
    enabled: !_busy,
    textCapitalization: TextCapitalization.sentences,
    inputFormatters: [LengthLimitingTextInputFormatter(scheduleTitleMax)],
    decoration: InputDecoration(
      hintText: _values.type == ScheduleType.activity
          ? l10n.scheduleActivityHint
          : _options.typeLabel(ScheduleType.training),
      errorText: _fieldError('title'),
      errorStyle: _errorStyle,
      errorMaxLines: _errorMaxLines,
    ),
  );

  Widget _notesField(AppLocalizations l10n) => TextField(
    key: const ValueKey('schedule-notes'),
    controller: _notes,
    enabled: !_busy,
    minLines: 3,
    maxLines: 6,
    textCapitalization: TextCapitalization.sentences,
    inputFormatters: [LengthLimitingTextInputFormatter(scheduleNotesMax)],
    decoration: InputDecoration(
      hintText: l10n.scheduleNotesHint,
      errorText: _fieldError('notes'),
      errorStyle: _errorStyle,
      errorMaxLines: _errorMaxLines,
    ),
  );

  // --- Opbouw --------------------------------------------------------------

  /// Een platte kaart met velden (stickervel, regel 2).
  Widget _card(List<Widget> children) => AppCard(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  /// Eind- en verzameltijd naast elkaar, of onder elkaar als dat te krap is
  /// (grote tekst, smal toestel). Zonder [end] alleen [start].
  Widget _boardTimes(Widget start, Widget? end) => LayoutBuilder(
    builder: (context, constraints) {
      if (end == null) return start;
      final stacked =
          constraints.maxWidth < 280 ||
          MediaQuery.textScalerOf(context).scale(10) > 13;
      if (stacked) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [start, const SizedBox(height: 14), end],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: start),
          const SizedBox(width: 12),
          Expanded(child: end),
        ],
      );
    },
  );

  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = _values.type;
    final match = type == ScheduleType.match;
    final automatic = _options.automaticFines;
    // An activity counts as a training here.
    final rsvpFinesOn = match
        ? automatic.missedRsvpMatch
        : automatic.missedRsvpTraining;
    final enabled = !_busy;
    final event = _event;
    final error = _localError;
    final canFollowing = _values.canApplyToFollowing(
      isEdit: _isEdit,
      originalType: event?.scheduleType,
    );
    String? day(DateTime? date) =>
        date == null ? null : DateFormat('EEEE d MMMM y', 'nl').format(date);
    String? clock(ClockTime? time) =>
        time == null ? null : formatClockTime(time);

    // In een kaart 14 tussen velden, tussen kaarten ook 14.
    const gap = SizedBox(height: 14);
    const divider = Padding(
      padding: EdgeInsets.symmetric(vertical: 14),
      child: StickerDivider(),
    );

    // Kaart 1: wat moet (soort, tegenstander met thuis/uit, datum, starttijd).
    final must = _card([
      _anchor('type', ScheduleFieldLabel(l10n.scheduleTypeLabel)),
      ScheduleSegmented<ScheduleType>(
        keyPrefix: 'schedule-type',
        keyOf: (v) => v.apiValue,
        selected: type,
        onChanged: enabled
            ? (v) => _update(() => _values.chooseType(v, isEdit: _isEdit))
            : null,
        segments: [
          for (final v in _options.knownTypes)
            ScheduleSegment(
              value: v,
              label: _options.typeLabel(v),
              glyph: scheduleTypeGlyph(v),
            ),
        ],
      ),
      ScheduleFieldError(_fieldError('type')),
      divider,
      if (match) ...[
        _anchor(
          'home_team',
          _anchor(
            'away_team',
            ScheduleFieldLabel(
              l10n.scheduleOpponentLabel,
              field: _opponentField(l10n),
            ),
          ),
        ),
        gap,
        ScheduleFieldLabel(l10n.scheduleWePlay),
        ScheduleSegmented<bool>(
          keyPrefix: 'schedule-home',
          selected: _values.isHome,
          onChanged: enabled ? (v) => _update(() => _values.isHome = v) : null,
          segments: [
            ScheduleSegment(value: true, label: l10n.scheduleHome),
            ScheduleSegment(value: false, label: l10n.scheduleAway),
          ],
        ),
        divider,
      ],
      _anchor(
        'starts_at',
        SchedulePickerField(
          key: const ValueKey('schedule-date'),
          label: l10n.scheduleDateLabel,
          icon: PhosphorIconsBold.calendarBlank,
          value: day(_values.date),
          placeholder: l10n.schedulePickDate,
          error: _fieldError('starts_at'),
          onTap: enabled ? _chooseDate : null,
        ),
      ),
      gap,
      _anchor(
        'start_time',
        SchedulePickerField(
          key: const ValueKey('schedule-start'),
          label: l10n.scheduleStartLabel,
          icon: PhosphorIconsBold.clock,
          value: clock(_values.start),
          placeholder: l10n.schedulePickTime,
          error: _fieldError('start_time'),
          onTap: enabled ? () => _chooseTime('start') : null,
        ),
      ),
    ]);

    // Kaart 2: wat mag. Blijft open: "Verzamelen" is voor spelers belangrijk.
    final more = SectionCard(
      key: const ValueKey('schedule-more'),
      title: l10n.scheduleMoreTitle,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _boardTimes(
              _anchor(
                'ends_at',
                SchedulePickerField(
                  key: const ValueKey('schedule-end'),
                  label: l10n.scheduleEndLabel,
                  icon: PhosphorIconsBold.clock,
                  value: clock(_values.end),
                  placeholder: l10n.schedulePickTime,
                  error: _fieldError('ends_at'),
                  clearLabel: l10n.scheduleClearTime,
                  onClear: enabled
                      ? () => _update(() => _values.end = null)
                      : null,
                  onTap: enabled ? () => _chooseTime('end') : null,
                ),
              ),
              _values.hasMeet
                  ? _anchor(
                      'meet_at',
                      SchedulePickerField(
                        key: const ValueKey('schedule-meet'),
                        label: l10n.scheduleMeetLabel,
                        icon: PhosphorIconsBold.usersThree,
                        value: clock(_values.meet),
                        placeholder: l10n.schedulePickTime,
                        error: _fieldError('meet_at'),
                        clearLabel: l10n.scheduleClearTime,
                        onClear: enabled
                            ? () => _update(() => _values.meet = null)
                            : null,
                        onTap: enabled ? () => _chooseTime('meet') : null,
                      ),
                    )
                  : null,
            ),
            divider,
            _anchor(
              'venue',
              ScheduleFieldLabel(
                l10n.scheduleVenueLabel,
                field: _venueField(l10n),
              ),
            ),
            if (match && _options.competitions.isNotEmpty) ...[
              gap,
              _anchor(
                'competition',
                ScheduleFieldLabel(l10n.scheduleCompetitionLabel),
              ),
              ScheduleSegmented<String>(
                keyPrefix: 'schedule-competition',
                selected: _values.competition,
                onChanged: enabled
                    ? (v) => _update(() => _values.competition = v)
                    : null,
                segments: [
                  for (final c in _options.competitions)
                    ScheduleSegment(value: c.value, label: c.label),
                ],
              ),
              ScheduleFieldError(_fieldError('competition')),
            ],
            if (!match) ...[
              gap,
              _anchor(
                'title',
                ScheduleFieldLabel(
                  type == ScheduleType.activity
                      ? l10n.scheduleNameLabel
                      : l10n.scheduleTitleLabel,
                  field: _titleField(l10n),
                ),
              ),
            ],
            divider,
            _anchor(
              'notes',
              ScheduleFieldLabel(
                l10n.scheduleNotesLabel,
                field: _notesField(l10n),
              ),
            ),
          ],
        ),
      ),
    );

    return Column(
      key: const ValueKey('schedule-form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Eén Daan: de formulierfout gaat voor de uitleg.
        SettingsDaan(
          key: ValueKey(
            error == null ? 'schedule-form-daan' : 'schedule-form-error',
          ),
          text:
              error ?? (_isEdit ? l10n.scheduleEditDaan : l10n.scheduleNewDaan),
        ),
        gap,
        must,
        // Herhalen gebruik je vaker dan titel en opmerking.
        if (!_isEdit && type == ScheduleType.training) ...[
          gap,
          ScheduleToggleCard(
            key: const ValueKey('schedule-recur-card'),
            switchKey: const ValueKey('schedule-recurring'),
            icon: PhosphorIconsDuotone.repeat,
            glyph: GlyphName.agenda,
            title: l10n.scheduleRecurTitle,
            body: l10n.scheduleRecurBody,
            value: _values.recurring,
            onChanged: enabled
                ? (v) => _update(() => _values.recurring = v)
                : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _anchor(
                  'recur_until',
                  SchedulePickerField(
                    key: const ValueKey('schedule-recur-until'),
                    label: l10n.scheduleRecurUntil,
                    icon: PhosphorIconsBold.calendarBlank,
                    value: day(_values.recurUntil),
                    placeholder: l10n.schedulePickDate,
                    error: _fieldError('recur_until'),
                    onTap: enabled ? _chooseRecurUntil : null,
                  ),
                ),
                if (_values.recurCount case final count?)
                  SettingsHint(
                    l10n.scheduleRecurCount(
                      count,
                      DateFormat('EEEE', 'nl').format(_values.date!),
                      DateFormat('d MMMM y', 'nl').format(_values.recurUntil!),
                    ),
                    key: const ValueKey('schedule-recur-count'),
                  ),
              ],
            ),
          ),
        ],
        gap,
        more,
        if (type == ScheduleType.activity) ...[
          gap,
          ScheduleToggleCard(
            switchKey: const ValueKey('schedule-spectators'),
            icon: PhosphorIconsDuotone.binoculars,
            glyph: GlyphName.binoculars,
            title: l10n.scheduleSpectatorsTitle,
            body: l10n.scheduleSpectatorsBody,
            value: _values.spectatorsCanRsvp,
            onChanged: enabled
                ? (v) => _update(() => _values.spectatorsCanRsvp = v)
                : null,
          ),
        ],
        if (widget.finesEnabled && !rsvpFinesOn) ...[
          gap,
          SettingsHint(
            l10n.scheduleRsvpFinesOff,
            key: const ValueKey('schedule-rsvp-fines-off'),
          ),
        ],
        if (widget.finesEnabled && rsvpFinesOn) ...[
          gap,
          ScheduleToggleCard(
            switchKey: const ValueKey('schedule-rsvp-fines'),
            icon: PhosphorIconsDuotone.coins,
            glyph: GlyphName.coins,
            title: l10n.scheduleRsvpFinesTitle,
            body: l10n.scheduleRsvpFinesBody,
            value: _values.rsvpFines,
            onChanged: enabled
                ? (v) => _update(() => _values.rsvpFines = v)
                : null,
          ),
        ],
        if (canFollowing) ...[
          gap,
          _card([
            ScheduleFieldLabel(l10n.scheduleAppliesTo),
            ScheduleSegmented<bool>(
              keyPrefix: 'schedule-following',
              selected: _values.applyToFollowing,
              onChanged: enabled
                  ? (v) => _update(() => _values.applyToFollowing = v)
                  : null,
              segments: [
                ScheduleSegment(value: false, label: l10n.scheduleOnlyThis),
                ScheduleSegment(value: true, label: l10n.scheduleAlsoFollowing),
              ],
            ),
            if (_values.applyToFollowing && event != null)
              SettingsHint(
                l10n.scheduleFollowingHint(_seriesSlot(l10n, event)),
                key: const ValueKey('schedule-following-hint'),
              ),
          ]),
        ],
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('schedule-submit'),
          label: _isEdit ? l10n.scheduleSave : l10n.scheduleCreate,
          loading: _busy,
          onPressed: enabled ? _submit : null,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final id = _event?.id;
    return LeaveGuard(
      guard: _guard,
      unsaved: _changed,
      busy: _busy,
      fallback: id == null ? AppRoutes.agenda : AppRoutes.event(id),
      child: _board(context),
    );
  }

  /// `dinsdag om 19:30`: de dag en tijd van de reeks.
  static String _seriesSlot(AppLocalizations l10n, ScheduleEvent event) {
    final starts = event.startsAt.toLocal();
    return l10n.scheduleSlot(
      DateFormat('EEEE', 'nl').format(starts),
      formatClockTime((hour: starts.hour, minute: starts.minute)),
    );
  }
}
