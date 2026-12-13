import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../agenda/data/models/agenda_models.dart';
import '../../../agenda/presentation/widgets/agenda_b4.dart'
    show b4RsvpKindColor;
import '../../../agenda/presentation/widgets/event_card.dart' show rsvpLabel;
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

    return Column(
      key: const ValueKey('event-rsvp'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (var i = 0; i < options.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _RsvpChoice(
                  key: ValueKey('event-rsvp-${options[i].name}'),
                  label: rsvpLabel(l10n, options[i]),
                  status: options[i],
                  selected: event.myStatus == options[i],
                  onTap: locked ? null : () => onRsvp(options[i]),
                ),
              ),
            ],
          ],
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
  /// Licht: elke keuze is een witte sticker met inkrand 1,5 en schaduw 3
  /// (regel 2: tikbaar); je gekozen antwoord is plat en heeft de soortkleur
  /// van de rondjes in de agenda (aanwezig veldgroen, afwezig roze, kijken ijs).
  /// Vast: geen schaduw. Donker: je gekozen antwoord is een lichte tint met
  /// een inkrand, de rest blijft stil. Nooit vol rood voor afwezig — dat
  /// botst met rode clubs.
  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    if (!dark) {
      return Semantics(
        button: true,
        selected: selected,
        enabled: onTap != null,
        child: Opacity(
          opacity: onTap == null ? 0.6 : 1,
          child: EventChoiceSticker(
            onTap: onTap,
            chosen: selected,
            fill: selected ? b4RsvpKindColor(status) : Colors.white,
            radius: AssistjeTokens.radiusFull,
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AssistjeDesign.ink,
              ),
            ),
          ),
        ),
      );
    }
    final (Color tint, Color text) = switch (status) {
      AttendanceStatus.present =>
        dark
            ? (const Color(0x4010B981), const Color(0xFFA7F3D0))
            : (AssistjeDesign.chosenPresent, AssistjeDesign.gainInk),
      AttendanceStatus.absent =>
        dark
            ? (const Color(0x40EF4444), const Color(0xFFFECACA))
            : (AssistjeDesign.chosenAbsent, AssistjeDesign.owedInk),
      _ =>
        dark
            ? (const Color(0x4006B6D4), const Color(0xFFA5F3FC))
            : (AssistjeDesign.chosenWatching, const Color(0xFF0A4F57)),
    };
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.6 : 1,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: selected ? tint : t.surface,
              borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
              border: selected
                  ? Border.all(color: t.ink, width: 2)
                  : Border.all(color: t.line, width: 1.5),
              // Gekozen: de harde inkschaduw van de actieve pil.
              boxShadow: selected
                  ? AssistjeDesign.of(context).shadow(StickerLift.button)
                  : const [],
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: selected ? text : t.inkSoft,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
