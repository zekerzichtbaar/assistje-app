import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/large_text.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../agenda/data/models/agenda_models.dart';
import '../../../agenda/presentation/widgets/agenda_b4.dart'
    show B4LineTone, B4StatusLine, b4RsvpKindColor;
import '../../../agenda/presentation/widgets/event_card.dart'
    show fineWarningText, rsvpLabel;
import '../../data/models/event_detail_models.dart';
import 'event_sticker.dart';

/// Je eigen RSVP op de eventpagina: één knop per antwoord dat bij dit event
/// hoort. Vast (grijs, niet tikbaar) als `can_change` uit staat.
class EventRsvpSection extends StatelessWidget {
  const EventRsvpSection({
    super.key,
    required this.event,
    required this.onRsvp,
  });

  final EventDetail event;
  final ValueChanged<AttendanceStatus> onRsvp;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final options = event.rsvpStatuses
        .where((s) => s != AttendanceStatus.pending)
        .toList();
    final locked = !event.canChange;
    final reason = event.myReason;
    final warning = locked
        ? null
        : fineWarningText(
            l10n,
            event.fineWarning,
            event.myStatus,
            DateTime.now(),
          );

    final choices = [
      for (final option in options)
        _RsvpChoice(
          key: ValueKey('event-rsvp-${option.name}'),
          label: rsvpLabel(l10n, option),
          status: option,
          selected: event.myStatus == option,
          onTap: locked ? null : () => onRsvp(option),
        ),
    ];

    return Column(
      key: const ValueKey('event-rsvp'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Large text: below each other, so the words keep their size.
        if (largeText(context))
          for (final (i, choice) in choices.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            choice,
          ]
        else
          Row(
            children: [
              for (final (i, choice) in choices.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: choice),
              ],
            ],
          ),
        if (warning != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: B4StatusLine(
              key: const ValueKey('event-fine-warning'),
              tone: B4LineTone.open,
              text: warning,
              wrap: true,
            ),
          ),
        if (reason != null &&
            reason.isNotEmpty &&
            (event.myStatus?.needsReason ?? false))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              l10n.eventDetailMyReason(reason),
              key: const ValueKey('event-my-reason'),
              style: TextStyle(fontSize: 13, color: t.muted),
            ),
          ),
        if (locked)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              l10n.eventDetailRsvpLocked,
              key: const ValueKey('event-rsvp-locked'),
              style: TextStyle(fontSize: 12, color: t.muted),
            ),
          ),
      ],
    );
  }
}

class _RsvpChoice extends StatelessWidget {
  const _RsvpChoice({
    super.key,
    required this.label,
    required this.status,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final AttendanceStatus status;
  final bool selected;
  final VoidCallback? onTap;

  /// Een pil van 44 pt (`rsvpBtnClass` in `EventDetail.tsx`).
  ///
  /// Elke keuze is een witte sticker met inkrand 1,5 en schaduw 3 (regel 2:
  /// tikbaar); je gekozen antwoord is plat en heeft de soortkleur van de
  /// rondjes in de agenda (aanwezig veldgroen, afwezig roze, kijken ijs). Vast:
  /// geen schaduw. Nooit vol rood voor afwezig — dat botst met rode clubs.
  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      child: Opacity(
        opacity: onTap == null ? 0.6 : 1,
        child: EventChoiceSticker(
          onTap: onTap,
          chosen: selected,
          fill: selected ? b4RsvpKindColor(status) : null,
          radius: AssistjeTokens.radiusFull,
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          // Three buttons on a narrow phone: smaller, never "Aanwez…".
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: selected
                    ? AssistjeDesign.ink
                    : AssistjeTokens.of(context).ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
