import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../auth/presentation/widgets/door_board.dart';
import '../../data/models/signup_models.dart';
import 'signup_board.dart';
import 'signup_widgets.dart';

/// De trainingsdagen: dagknoppen ma–zo, per dag begin/eind en optioneel
/// het veld. Hieruit komt een seizoen trainingen in de agenda.
class SignupTrainingStep extends StatefulWidget {
  const SignupTrainingStep({
    required this.trainings,
    required this.onChanged,
    required this.maxTrainings,
    required this.buttonLabel,
    required this.onContinue,
    this.busy = false,
    this.error,
    super.key,
  });

  final List<SignupTraining> trainings;
  final ValueChanged<List<SignupTraining>> onChanged;
  final int maxTrainings;

  /// "Verder" (er volgt nog een programmastap) of "Maak mijn omgeving".
  final String buttonLabel;
  final VoidCallback onContinue;
  final bool busy;
  final String? error;

  @override
  State<SignupTrainingStep> createState() => _SignupTrainingStepState();
}

class _SignupTrainingStepState extends State<SignupTrainingStep> {
  final Map<int, TextEditingController> _venues = {};

  @override
  void dispose() {
    for (final controller in _venues.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _venue(SignupTraining slot) => _venues.putIfAbsent(
    slot.weekday,
    () => TextEditingController(text: slot.venue),
  );

  void _toggle(int weekday) {
    final slots = widget.trainings;
    if (slots.any((s) => s.weekday == weekday)) {
      widget.onChanged([
        for (final s in slots)
          if (s.weekday != weekday) s,
      ]);
      _venues.remove(weekday)?.dispose();
      return;
    }
    if (slots.length >= widget.maxTrainings) return;
    widget.onChanged(
      [...slots, SignupTraining(weekday: weekday)]
        ..sort((a, b) => a.weekday.compareTo(b.weekday)),
    );
  }

  void _update(int weekday, SignupTraining Function(SignupTraining) change) {
    widget.onChanged([
      for (final s in widget.trainings) s.weekday == weekday ? change(s) : s,
    ]);
  }

  static TimeOfDay _parse(String value) {
    final parts = value.split(':');
    return TimeOfDay(
      hour: int.tryParse(parts.first) ?? 19,
      minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
    );
  }

  static String _format(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime(SignupTraining slot, {required bool start}) async {
    final picked = await showAppTimePicker(
      context: context,
      initialTime: _parse(start ? slot.startsAt : slot.endsAt),
    );
    if (picked == null) return;
    _update(
      slot.weekday,
      (s) => start
          ? s.copyWith(startsAt: _format(picked))
          : s.copyWith(endsAt: _format(picked)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final days = signupDays(l10n);
    final slots = widget.trainings;
    SignupTraining? backwards;
    for (final s in slots) {
      if (s.isBackwards) {
        backwards = s;
        break;
      }
    }
    final message = backwards != null
        ? l10n.signupTrainingBackwards(days[backwards.weekday - 1].$2)
        : widget.error;

    return SignupCardColumn(
      key: const ValueKey('signup-trainings'),
      children: [
        SignupHeading(
          title: l10n.signupTrainingsTitle,
          text: l10n.signupFootnoteLater,
          daan: l10n.signupDaanTrainings,
        ),
        // Zeven knoppen van samen de volle breedte: elk tikvlak is een
        // zevende, de sticker zelf staat er met 3 lucht aan weerszijden in.
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(child: _dayButton(i + 1, days[i])),
          ],
        ),
        for (final slot in slots) _slot(l10n, days, slot),
        if (message != null) DoorBoardNote(text: message, error: true),
        DoorBoardButton(
          key: const Key('signup-trainings-continue'),
          label: widget.buttonLabel,
          busy: widget.busy,
          onPressed: slots.isEmpty || backwards != null
              ? null
              : widget.onContinue,
        ),
      ],
    );
  }

  /// Een gekozen dag: lila (training, regel 3), alleen informerend dus
  /// zonder schaduw; de tijden erin zijn tikbare stickers.
  Widget _slot(
    AppLocalizations l10n,
    List<(String, String)> days,
    SignupTraining slot,
  ) {
    final day = days[slot.weekday - 1].$2;
    return Container(
      key: ValueKey('signup-slot-${slot.weekday}'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: AssistjeDesign.lilac,
        borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            day.toUpperCase(),
            semanticsLabel: day,
            style: DesignType.cond(
              fontSize: 14,
              color: AssistjeDesign.ink,
              letterSpacing: 14 * 0.06,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _timeButton(
                  key: ValueKey('signup-start-${slot.weekday}'),
                  label: l10n.signupStartLabel(day),
                  value: slot.startsAt,
                  onTap: () => _pickTime(slot, start: true),
                ),
              ),
              const ExcludeSemantics(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '–',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AssistjeDesign.ink,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _timeButton(
                  key: ValueKey('signup-end-${slot.weekday}'),
                  label: l10n.signupEndLabel(day),
                  value: slot.endsAt,
                  onTap: () => _pickTime(slot, start: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DoorBoardField(
            label: l10n.signupVenueLabel,
            field: TextField(
              key: ValueKey('signup-venue-${slot.weekday}'),
              controller: _venue(slot),
              maxLength: 160,
              onChanged: (value) =>
                  _update(slot.weekday, (s) => s.copyWith(venue: value)),
              style: doorBoardInputStyle,
              cursorColor: AssistjeDesign.ink,
              scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
              decoration: doorBoardInputDecoration(),
            ),
          ),
        ],
      ),
    );
  }

  /// Een dag aan of uit: een witte sticker, gekozen zon-geel.
  Widget _dayButton(int weekday, (String, String) day) {
    final on = widget.trainings.any((s) => s.weekday == weekday);
    return SignupSticker(
      key: ValueKey('signup-day-$weekday'),
      label: day.$2,
      selected: on,
      onTap: () => _toggle(weekday),
      color: on ? AssistjeDesign.sun : Colors.white,
      lift: StickerLift.dot,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      hitPadding: const EdgeInsets.symmetric(horizontal: 3),
      // Het label krimpt in zijn knop in plaats van eruit te lopen.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          day.$1.toUpperCase(),
          style: DesignType.cond(fontSize: 14, color: AssistjeDesign.ink),
        ),
      ),
    );
  }

  /// Begin- of eindtijd: een witte sticker die de tijdkiezer opent.
  Widget _timeButton({
    required Key key,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return SignupSticker(
      key: key,
      label: label,
      value: value,
      onTap: onTap,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          value,
          style: DesignType.wide(fontSize: 16, color: AssistjeDesign.ink),
        ),
      ),
    );
  }
}
