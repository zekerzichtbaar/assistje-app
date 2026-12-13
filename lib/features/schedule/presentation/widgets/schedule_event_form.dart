import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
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

/// Het event-formulier (`EventFormSheet.tsx`): type, datum en tijden,
/// locatie, wedstrijdgegevens of titel, opmerking, wekelijks herhalen
/// (nieuwe training), toeschouwers (activiteit) en "alle volgende"
/// (training bewerken).
///
/// [onSubmit] verstuurt; bij succes roept het formulier [onSaved] aan.
/// Veldfouten (422) komen bij het veld, andere fouten als toast.
///
/// Licht: Daan bovenin (uitleg of formulierfout), daaronder platte kaarten
/// met velden, de schakelaars elk in hun eigen kaart, en Opslaan van 52.
class ScheduleEventForm extends StatefulWidget {
  const ScheduleEventForm({
    super.key,
    required this.data,
    required this.onSubmit,
    required this.onSaved,
    this.finesEnabled = false,
  });

  final ScheduleFormData data;

  /// Staat de boetepot aan? Alleen dan is de boete-schakelaar zinvol.
  final bool finesEnabled;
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

  ScheduleEvent? get _event => widget.data.event;
  bool get _isEdit => widget.data.isEdit;
  ScheduleOptions get _options => widget.data.options;

  @override
  void initState() {
    super.initState();
    _values = ScheduleFormValues.initial(_options, event: _event);
    _title = TextEditingController(text: _values.title);
    _venue = TextEditingController(text: _values.venue);
    _notes = TextEditingController(text: _values.notes);
    _opponent = TextEditingController(text: _values.opponent);
  }

  @override
  void dispose() {
    _title.dispose();
    _venue.dispose();
    _notes.dispose();
    _opponent.dispose();
    super.dispose();
  }

  String? _fieldError(String field) => _validation?.fieldError(field);

  /// De velden die bij het gekozen soort hun eigen fout tonen.
  Set<String> get _visibleFields {
    final match = _values.type == ScheduleType.match;
    return {
      'type',
      'starts_at',
      'ends_at',
      'venue',
      'notes',
      if (_values.hasMeet) 'meet_at',
      if (match) ...['home_team', 'away_team'] else 'title',
      if (match && _options.competitions.isNotEmpty) 'competition',
      if (!_isEdit &&
          _values.type == ScheduleType.training &&
          _values.recurring)
        'recur_until',
    };
  }

  void _update(VoidCallback change) => setState(() {
    change();
    _localError = null;
  });

  // --- Kiezers -------------------------------------------------------------

  Future<DateTime?> _pickDate(DateTime? current, {DateTime? first}) {
    unawaited(Haptics.selection());
    final now = DateTime.now();
    final firstDate = first ?? DateTime(now.year - 2);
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
      if (until != null && until.isBefore(picked)) _values.recurUntil = picked;
    });
  }

  Future<void> _chooseRecurUntil() async {
    final picked = await _pickDate(
      _values.recurUntil,
      first: _values.date ?? DateTime.now(),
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
    FocusScope.of(context).unfocus();
    _values
      ..title = _title.text
      ..venue = _venue.text
      ..notes = _notes.text
      ..opponent = _opponent.text;

    final String? localError;
    if (!_values.hasStart) {
      localError = l10n.scheduleStartRequired;
    } else if (!_isEdit &&
        _values.type == ScheduleType.training &&
        _values.recurring &&
        _values.recurUntil == null) {
      localError = l10n.scheduleRecurUntilRequired;
    } else {
      localError = null;
    }
    if (localError != null) {
      unawaited(Haptics.error());
      setState(() => _localError = localError);
      _showDaan();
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
      setState(() => _busy = false);
      widget.onSaved(result);
      return;
    }
    final error = outcome.error;
    setState(() {
      _busy = false;
      _validation = error is ValidationException ? error : null;
    });
    if (error is ValidationException) {
      unawaited(Haptics.error());
      // Hoort geen enkele fout bij een veld dat in beeld staat, dan zegt het
      // formulier hem zelf. Anders lijkt Opslaan niets te doen.
      if (!error.errors.keys.any(_visibleFields.contains)) {
        final first = error.errors.keys.firstOrNull;
        setState(
          () => _localError =
              (first == null ? null : error.fieldError(first)) ??
              scheduleErrorText(l10n, error),
        );
        _showDaan();
      }
    } else {
      showScheduleError(context, l10n.scheduleSaveFailed, error);
    }
  }

  /// Licht: terug naar boven, waar Daan de formulierfout zegt; Opslaan staat
  /// onderaan, dus anders zie je hem niet.
  void _showDaan() {
    if (AssistjeDesign.of(context).dark) return;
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

  // --- Velden die licht en donker delen -------------------------------------

  /// Licht: de veldfout klein in `dangerText`; donker de stijl van het thema.
  TextStyle? get _errorStyle =>
      AssistjeDesign.of(context).dark ? null : SettingsHint.boardErrorStyle;
  int? get _errorMaxLines => AssistjeDesign.of(context).dark ? null : 3;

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
    lifted: false,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  /// Start- en eindtijd naast elkaar, of onder elkaar als dat te krap is
  /// (grote tekst, smal toestel).
  Widget _boardTimes(Widget start, Widget end) => LayoutBuilder(
    builder: (context, constraints) {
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
    final t = AssistjeTokens.of(context);
    final type = _values.type;
    final match = type == ScheduleType.match;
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

    final when = _card([
      ScheduleFieldLabel(l10n.scheduleTypeLabel),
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
      SchedulePickerField(
        key: const ValueKey('schedule-date'),
        label: l10n.scheduleDateLabel,
        icon: PhosphorIconsBold.calendarBlank,
        value: day(_values.date),
        placeholder: l10n.schedulePickDate,
        error: _fieldError('starts_at'),
        onTap: enabled ? _chooseDate : null,
      ),
      gap,
      _boardTimes(
        SchedulePickerField(
          key: const ValueKey('schedule-start'),
          label: l10n.scheduleStartLabel,
          icon: PhosphorIconsBold.clock,
          value: clock(_values.start),
          placeholder: l10n.schedulePickTime,
          onTap: enabled ? () => _chooseTime('start') : null,
        ),
        SchedulePickerField(
          key: const ValueKey('schedule-end'),
          label: l10n.scheduleEndLabel,
          icon: PhosphorIconsBold.clock,
          value: clock(_values.end),
          placeholder: l10n.schedulePickTime,
          error: _fieldError('ends_at'),
          clearLabel: l10n.scheduleClearTime,
          onClear: enabled ? () => _update(() => _values.end = null) : null,
          onTap: enabled ? () => _chooseTime('end') : null,
        ),
      ),
      if (_values.hasMeet) ...[
        gap,
        SchedulePickerField(
          key: const ValueKey('schedule-meet'),
          label: l10n.scheduleMeetLabel,
          icon: PhosphorIconsBold.usersThree,
          value: clock(_values.meet),
          placeholder: l10n.schedulePickTime,
          error: _fieldError('meet_at'),
          clearLabel: l10n.scheduleClearTime,
          onClear: enabled ? () => _update(() => _values.meet = null) : null,
          onTap: enabled ? () => _chooseTime('meet') : null,
        ),
      ],
      divider,
      ScheduleFieldLabel(l10n.scheduleVenueLabel),
      _venueField(l10n),
    ]);

    final what = _card([
      if (match) ...[
        ScheduleFieldLabel(l10n.scheduleOurTeam),
        // Alleen informatie: een crème paneel zonder schaduw.
        Container(
          key: const ValueKey('schedule-team-name'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: t.raised,
            borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
            border: Border.all(
              color: AssistjeDesign.ink,
              width: AssistjeDesign.stickerBorder,
            ),
          ),
          child: Text(
            _options.teamName,
            style: const TextStyle(
              fontSize: 15,
              height: 1.25,
              fontWeight: FontWeight.w700,
              color: AssistjeDesign.ink,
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
        if (_options.competitions.isNotEmpty) ...[
          gap,
          ScheduleFieldLabel(l10n.scheduleCompetitionLabel),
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
        gap,
        ScheduleFieldLabel(l10n.scheduleOpponentLabel),
        _opponentField(l10n),
      ] else ...[
        ScheduleFieldLabel(
          type == ScheduleType.activity
              ? l10n.scheduleNameLabel
              : l10n.scheduleTitleLabel,
        ),
        _titleField(l10n),
      ],
      divider,
      ScheduleFieldLabel(l10n.scheduleNotesLabel),
      _notesField(l10n),
    ]);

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
        when,
        gap,
        what,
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
            child: SchedulePickerField(
              key: const ValueKey('schedule-recur-until'),
              label: l10n.scheduleRecurUntil,
              icon: PhosphorIconsBold.calendarBlank,
              value: day(_values.recurUntil),
              placeholder: l10n.schedulePickDate,
              error: _fieldError('recur_until'),
              onTap: enabled ? _chooseRecurUntil : null,
            ),
          ),
        ],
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
        if (widget.finesEnabled) ...[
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
    if (!AssistjeDesign.of(context).dark) return _board(context);
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final type = _values.type;
    final match = type == ScheduleType.match;
    final enabled = !_busy;
    final canFollowing = _values.canApplyToFollowing(
      isEdit: _isEdit,
      originalType: _event?.scheduleType,
    );
    final dateText = _values.date == null
        ? null
        : DateFormat('EEEE d MMMM y', 'nl').format(_values.date!);
    String? clock(ClockTime? time) =>
        time == null ? null : formatClockTime(time);

    const gap = SizedBox(height: 16);

    final children = <Widget>[
      if (_localError != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            _localError!,
            key: const ValueKey('schedule-form-error'),
            style: const TextStyle(fontSize: 14, color: StatusColors.red600),
          ),
        ),
      ScheduleFieldLabel(l10n.scheduleTypeLabel),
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
      gap,
      SchedulePickerField(
        key: const ValueKey('schedule-date'),
        label: l10n.scheduleDateLabel,
        icon: PhosphorIconsRegular.calendarBlank,
        value: dateText,
        placeholder: l10n.schedulePickDate,
        error: _fieldError('starts_at'),
        onTap: enabled ? _chooseDate : null,
      ),
      gap,
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SchedulePickerField(
              key: const ValueKey('schedule-start'),
              label: l10n.scheduleStartLabel,
              icon: PhosphorIconsRegular.clock,
              value: clock(_values.start),
              placeholder: l10n.schedulePickTime,
              onTap: enabled ? () => _chooseTime('start') : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SchedulePickerField(
              key: const ValueKey('schedule-end'),
              label: l10n.scheduleEndLabel,
              icon: PhosphorIconsRegular.clock,
              value: clock(_values.end),
              placeholder: l10n.schedulePickTime,
              error: _fieldError('ends_at'),
              clearLabel: l10n.scheduleClearTime,
              onClear: enabled ? () => _update(() => _values.end = null) : null,
              onTap: enabled ? () => _chooseTime('end') : null,
            ),
          ),
        ],
      ),
      if (_values.hasMeet) ...[
        gap,
        SchedulePickerField(
          key: const ValueKey('schedule-meet'),
          label: l10n.scheduleMeetLabel,
          icon: PhosphorIconsRegular.usersThree,
          value: clock(_values.meet),
          placeholder: l10n.schedulePickTime,
          error: _fieldError('meet_at'),
          clearLabel: l10n.scheduleClearTime,
          onClear: enabled ? () => _update(() => _values.meet = null) : null,
          onTap: enabled ? () => _chooseTime('meet') : null,
        ),
      ],
      gap,
      ScheduleFieldLabel(l10n.scheduleVenueLabel),
      _venueField(l10n),
      if (match) ...[
        gap,
        ScheduleFieldLabel(l10n.scheduleOurTeam),
        Container(
          key: const ValueKey('schedule-team-name'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: t.raised,
            borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
            border: Border.all(color: t.line),
          ),
          child: Text(
            _options.teamName,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: t.inkSoft,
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
        if (_options.competitions.isNotEmpty) ...[
          gap,
          ScheduleFieldLabel(l10n.scheduleCompetitionLabel),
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
        gap,
        ScheduleFieldLabel(l10n.scheduleOpponentLabel),
        _opponentField(l10n),
      ] else ...[
        gap,
        ScheduleFieldLabel(
          type == ScheduleType.activity
              ? l10n.scheduleNameLabel
              : l10n.scheduleTitleLabel,
        ),
        _titleField(l10n),
      ],
      gap,
      ScheduleFieldLabel(l10n.scheduleNotesLabel),
      _notesField(l10n),
      if (!_isEdit && type == ScheduleType.training) ...[
        gap,
        ScheduleToggleCard(
          key: const ValueKey('schedule-recur-card'),
          switchKey: const ValueKey('schedule-recurring'),
          icon: PhosphorIconsDuotone.repeat,
          title: l10n.scheduleRecurTitle,
          body: l10n.scheduleRecurBody,
          value: _values.recurring,
          onChanged: enabled
              ? (v) => _update(() => _values.recurring = v)
              : null,
          child: SchedulePickerField(
            key: const ValueKey('schedule-recur-until'),
            label: l10n.scheduleRecurUntil,
            icon: PhosphorIconsRegular.calendarBlank,
            value: _values.recurUntil == null
                ? null
                : DateFormat('EEEE d MMMM y', 'nl').format(_values.recurUntil!),
            placeholder: l10n.schedulePickDate,
            error: _fieldError('recur_until'),
            onTap: enabled ? _chooseRecurUntil : null,
          ),
        ),
      ],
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
      if (widget.finesEnabled) ...[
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
        if (_values.applyToFollowing && _event != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              l10n.scheduleFollowingHint(_seriesSlot(l10n, _event!)),
              key: const ValueKey('schedule-following-hint'),
              style: TextStyle(fontSize: 12, color: t.muted),
            ),
          ),
      ],
      const SizedBox(height: 24),
      PrimaryButton(
        key: const ValueKey('schedule-submit'),
        label: _isEdit ? l10n.scheduleSave : l10n.scheduleCreate,
        expand: true,
        loading: _busy,
        onPressed: enabled ? _submit : null,
      ),
    ];

    return Column(
      key: const ValueKey('schedule-form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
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
