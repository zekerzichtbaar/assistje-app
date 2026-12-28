import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/settings_models.dart';
import '../../data/rsvp_example.dart';
import 'settings_ui.dart';

const List<int> _hourPresets = [12, 24, 48, 72];
const List<int> _dayPresets = [0, 1, 2, 3];

/// Gangbare aanvang waarmee de deadline wordt voorgerekend.
const WeekMoment _matchStart = (weekday: 6, time: '14:30');
const WeekMoment _trainingStart = (weekday: 2, time: '19:00');

/// Naam van weekdag [iso] (1 = maandag … 7 = zondag).
String settingsWeekday(AppLocalizations l10n, int iso) => switch (iso) {
  1 => l10n.settingsDayMonday,
  2 => l10n.settingsDayTuesday,
  3 => l10n.settingsDayWednesday,
  4 => l10n.settingsDayThursday,
  5 => l10n.settingsDayFriday,
  6 => l10n.settingsDaySaturday,
  _ => l10n.settingsDaySunday,
};

/// Rekent [rule] voor met een gangbare aanvang: uren of dagen alleen zeggen
/// weinig. `null` als de regel nog niet compleet is.
String? describeRsvpRule(
  AppLocalizations l10n,
  RsvpRule rule, {
  required bool match,
}) {
  final start = match ? _matchStart : _trainingStart;
  final example = exampleRsvpDeadline(rule, start);
  if (example == null) return null;
  final ago = switch (example.daysBefore) {
    0 => l10n.settingsRsvpSameDay,
    1 => l10n.settingsRsvpDayBefore,
    final days => l10n.settingsRsvpDaysBefore(days),
  };
  final describe = match
      ? l10n.settingsRsvpExampleMatch
      : l10n.settingsRsvpExampleTraining;
  return describe(
    settingsWeekday(l10n, start.weekday),
    start.time,
    settingsWeekday(l10n, example.at.weekday),
    example.at.time,
    ago,
  );
}

/// De beschikbaarheidsdeadlines (`RsvpTab.tsx`): per type uren vooraf, dagen
/// vooraf op een vast tijdstip, of wekelijks.
class SettingsRsvpTab extends StatefulWidget {
  const SettingsRsvpTab({
    super.key,
    required this.rsvp,
    required this.finesEnabled,
    required this.readOnly,
    required this.onSave,
    this.guard,
  });

  /// Asks before unsaved changes get lost.
  final SheetGuard? guard;

  final RsvpSettings rsvp;

  /// Whether not answering for a match gives a fine by itself.
  final bool finesEnabled;
  final bool readOnly;
  final Future<Object?> Function(RsvpUpdate update) onSave;

  @override
  State<SettingsRsvpTab> createState() => _SettingsRsvpTabState();
}

class _SettingsRsvpTabState extends State<SettingsRsvpTab> {
  late RsvpRule _match;
  late RsvpRule _training;
  bool _saving = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load(widget.rsvp);
    _guard.unsaved = () => _changed;
  }

  late final SheetGuard _guard = widget.guard ?? SheetGuard();

  /// What was there when the tab opened, or after the last save.
  late (RsvpRule, RsvpRule) _saved;

  bool get _changed => !widget.readOnly && (_match, _training) != _saved;

  @override
  void didUpdateWidget(SettingsRsvpTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rsvp != widget.rsvp) _load(widget.rsvp);
  }

  /// Elke soort krijgt meteen een bruikbare waarde, ook als die nooit is
  /// ingesteld.
  void _load(RsvpSettings rsvp) {
    _match = rsvp.match.copyWith(
      hours: rsvp.match.hours ?? 24,
      days: rsvp.match.days ?? 2,
      weekday: rsvp.match.weekday ?? DateTime.thursday,
      time: rsvp.match.time ?? '18:00',
    );
    _training = rsvp.training.copyWith(
      hours: rsvp.training.hours ?? 24,
      days: rsvp.training.days ?? 0,
      weekday: rsvp.training.weekday ?? DateTime.monday,
      time: rsvp.training.time ?? '16:00',
    );
    _saved = (_match, _training);
  }

  Future<void> _save({bool confirmed = false}) async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.onSave(
      RsvpUpdate(match: _match, training: _training, confirmed: confirmed),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = error;
    });
    if (error == null) {
      setState(() => _saved = (_match, _training));
      showSettingsSuccess(context, l10n.settingsSaved);
      return;
    }
    // Een vervroegde deadline die voor een komend event al voorbij is.
    final passed = settingsFieldError(error, ['confirmed']);
    if (passed == null) {
      showSettingsError(context, error);
      return;
    }
    final ok = await showConfirmDialog(
      context,
      title: l10n.settingsRsvpPassedTitle,
      message: passed,
      confirmLabel: l10n.settingsRsvpPassedConfirm,
      cancelLabel: l10n.settingsCancel,
      destructive: true,
      confirmKey: const ValueKey('settings-rsvp-confirm'),
    );
    if (ok && mounted) await _save(confirmed: true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final readOnly = widget.readOnly;
    final consequence = widget.finesEnabled
        ? l10n.settingsRsvpConsequenceFines
        : l10n.settingsRsvpConsequenceNoFines;

    final cards = <Widget>[
      _RuleCard(
        key: const ValueKey('settings-rsvp-match'),
        type: 'match',
        title: l10n.settingsRsvpMatches,
        intro: l10n.settingsRsvpMatchesIntro(consequence),
        rule: _match,
        error: _error,
        onChanged: readOnly ? null : (rule) => setState(() => _match = rule),
      ),
      _RuleCard(
        key: const ValueKey('settings-rsvp-training'),
        type: 'training',
        title: l10n.settingsRsvpTrainings,
        intro: l10n.settingsRsvpTrainingsIntro,
        rule: _training,
        error: _error,
        onChanged: readOnly ? null : (rule) => setState(() => _training = rule),
      ),
      // De uitleg van deze tab komt uit Daans mond (stickervel, regel 6); de
      // enige Daan op de tab.
      SettingsDaan(
        key: const ValueKey('settings-rsvp-after'),
        title: l10n.settingsRsvpAfterTitle,
        text: '${l10n.settingsRsvpAfterBody}\n\n${l10n.settingsRsvpAfterHint}',
      ),
      if (!readOnly)
        SettingsSaveButton(
          key: const ValueKey('settings-rsvp-save'),
          label: l10n.settingsRsvpSave,
          loading: _saving,
          onPressed: _save,
        ),
    ];

    final gap = settingsGap(context);
    return LeaveGuard(
      guard: _guard,
      unsaved: _changed,
      fallback: AppRoutes.settings,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) SizedBox(height: gap),
            cards[i],
          ],
        ],
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(fontSize: 14, color: AssistjeTokens.of(context).inkSoft),
  );
}

/// De deadline van één type: eerst de soort, dan de velden die daarbij horen
/// en een voorbeeld met dag en tijd.
class _RuleCard extends StatelessWidget {
  const _RuleCard({
    super.key,
    required this.type,
    required this.title,
    required this.intro,
    required this.rule,
    required this.error,
    required this.onChanged,
  });

  /// `match` of `training`: het voorvoegsel van de velden bij de server.
  final String type;
  final String title;
  final String intro;
  final RsvpRule rule;
  final Object? error;

  /// `null` = alleen-lezen.
  final ValueChanged<RsvpRule>? onChanged;

  Future<void> _pickTime(BuildContext context) async {
    final parts = rule.time!.split(':').map(int.parse).toList();
    final picked = await showAppTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: parts[0], minute: parts[1]),
    );
    if (picked == null) return;
    String two(int n) => n.toString().padLeft(2, '0');
    onChanged?.call(
      rule.copyWith(time: '${two(picked.hour)}:${two(picked.minute)}'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final change = onChanged;
    final prefix = 'settings-rsvp-$type';
    final example = describeRsvpRule(l10n, rule, match: type == 'match');
    final fieldError = settingsFieldError(error, [
      for (final field in ['mode', 'hours', 'days', 'weekday', 'time'])
        '$type.$field',
    ]);

    return SettingsSection(
      title: title,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Intro(intro),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (mode, label) in [
                  (RsvpMode.relative, l10n.settingsRsvpRelative),
                  (RsvpMode.days, l10n.settingsRsvpDays),
                  (RsvpMode.weekly, l10n.settingsRsvpWeekly),
                ])
                  StickerChoicePill(
                    key: ValueKey('$prefix-${mode.apiValue}'),
                    label: label,
                    selected: rule.mode == mode,
                    onTap: change == null
                        ? null
                        : () => change(rule.copyWith(mode: mode)),
                  ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: StickerDivider(),
            ),
            if (rule.mode == RsvpMode.relative)
              NumberPicker(
                key: ValueKey('$prefix-hours'),
                label: l10n.settingsRsvpRelative,
                keyPrefix: '$prefix-hours',
                value: rule.hours!,
                presets: _hourPresets,
                max: 240,
                labelFor: l10n.settingsHours,
                unit: l10n.settingsHourUnit,
                onChanged: change == null
                    ? null
                    : (hours) => change(rule.copyWith(hours: hours)),
              ),
            if (rule.mode == RsvpMode.days)
              NumberPicker(
                key: ValueKey('$prefix-days-picker'),
                label: l10n.settingsRsvpDays,
                keyPrefix: '$prefix-days',
                value: rule.days!,
                presets: _dayPresets,
                min: 0,
                max: 14,
                labelFor: l10n.settingsRsvpDaysOption,
                unit: l10n.settingsRsvpDayUnit,
                onChanged: change == null
                    ? null
                    : (days) => change(rule.copyWith(days: days)),
              ),
            if (rule.mode == RsvpMode.weekly) ...[
              SettingsFieldLabel(l10n.settingsRsvpDay),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var d = 1; d <= 7; d++)
                    StickerChoicePill(
                      key: ValueKey('$prefix-day-$d'),
                      label: settingsWeekday(l10n, d),
                      selected: rule.weekday == d,
                      onTap: change == null
                          ? null
                          : () => change(rule.copyWith(weekday: d)),
                    ),
                ],
              ),
            ],
            if (rule.mode != RsvpMode.relative) ...[
              const SizedBox(height: 12),
              ExcludeSemantics(
                child: SettingsFieldLabel(l10n.settingsRsvpTime),
              ),
              AppPickerField(
                key: ValueKey('$prefix-time'),
                label: l10n.settingsRsvpTime,
                icon: PhosphorIconsBold.clock,
                value: rule.time,
                placeholder: '',
                onTap: change == null ? null : () => _pickTime(context),
              ),
            ],
            const SizedBox(height: 4),
            if (example != null)
              SettingsHint(example, key: ValueKey('$prefix-example')),
            if (fieldError != null) SettingsHint(fieldError, error: true),
          ],
        ),
      ),
    );
  }
}
