import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../agenda/data/models/agenda_models.dart';
import '../../../agenda/presentation/widgets/agenda_b4.dart'
    show b4RsvpKindColor;
import 'event_section_card.dart';
import 'event_sticker.dart';

/// De opkomst (`ResponsesCard` in de PWA): een balk per antwoord, de
/// legenda met tellers en hoeveel er gereageerd hebben.
///
/// De breuk ("x/y gereageerd") gaat over iedereen die moet reageren, staf
/// inbegrepen ([counts]). De balk en de legenda tellen alleen spelers
/// ([playerCounts]): staf is geen speler. Gasten hoeven niet te reageren en
/// staan buiten de breuk, maar spelen wél mee: die tellen op in 'Aanwezig',
/// met een chipje erbij. Bij een activiteit telt ook de aanwezige staf mee
/// ([staffPresent]) — bij een teamuitje gaat het om wie er komt, niet om wie
/// er kan spelen.
class EventResponsesCard extends StatelessWidget {
  const EventResponsesCard({
    super.key,
    required this.counts,
    this.playerCounts,
    this.guestsPresent = 0,
    this.staffPresent = 0,
    this.footer,
    this.lifted = true,
    this.kindColors = false,
  });

  /// Schaduw onder de kaart (licht). Het wedstrijddetail zet hem uit: de
  /// opkomst informeert alleen (regel 2 van het stickervel).
  final bool lifted;

  /// Licht: de balk en de stippen in de soortkleuren van de agenda
  /// (aanwezig veldgroen, afwezig roze, kijken ijs; nooit rood), zoals
  /// het reactiebalkje in de agenda. In het donker telt hij niet.
  final bool kindColors;

  final AttendanceCounts counts;

  /// Alleen de spelers; zonder valt de balk terug op [counts].
  final AttendanceCounts? playerCounts;
  final int guestsPresent;

  /// Aanwezige staf die bij 'Aanwezig' opgeteld wordt (alleen bij een
  /// activiteit; de pagina geeft anders 0 mee).
  final int staffPresent;
  final Widget? footer;

  static const List<AttendanceStatus> order = [
    AttendanceStatus.present,
    AttendanceStatus.absent,
    AttendanceStatus.nonplay,
    AttendanceStatus.pending,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final total = counts.total;
    final heads = playerCounts ?? counts;
    final headsTotal = heads.total;
    final extraPresent = guestsPresent + staffPresent;
    // De kleuren van het balkje in de agenda, één balk met een inkrand en
    // stippen met een inkrand in de legenda.
    final kinds = kindColors && !AssistjeDesign.of(context).dark;
    Color barColor(AttendanceStatus s) => kinds && s != AttendanceStatus.pending
        ? b4RsvpKindColor(s)
        : eventStickerBarColor(s);

    final Widget bar = EventStickerBar(
      key: const ValueKey('event-responses-bar'),
      height: 14,
      total: headsTotal,
      parts: [
        for (final s in order)
          if (s != AttendanceStatus.pending) (heads[s], barColor(s)),
      ],
    );

    return EventSectionCard(
      key: const ValueKey('event-responses'),
      title: l10n.eventDetailResponsesTitle,
      lifted: lifted,
      // "12/16 gereageerd" met het aantal vet; voorgelezen als
      // "12 van 16 gereageerd".
      trailing: Semantics(
        key: const ValueKey('event-responded'),
        label: l10n.eventDetailResponded(counts.responded, total),
        excludeSemantics: true,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '${counts.responded}',
                style: TextStyle(fontWeight: FontWeight.w700, color: t.ink),
              ),
              TextSpan(text: l10n.eventDetailRespondedOf(total)),
            ],
          ),
          style: TextStyle(
            fontSize: 13,
            color: t.muted,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            bar,
            const SizedBox(height: 12),
            // Alleen antwoorden die voorkomen staan in de legenda. 'Aanwezig'
            // staat er altijd: daar worden ook gasten en staf geteld.
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                for (final s in order)
                  if (s == AttendanceStatus.present || heads[s] > 0)
                    _Legend(
                      key: ValueKey('event-count-${s.name}'),
                      color: barColor(s),
                      label: eventStatusLabel(l10n, s),
                      count: s == AttendanceStatus.present
                          ? heads[s] + extraPresent
                          : heads[s],
                      chips: [
                        if (s == AttendanceStatus.present && staffPresent > 0)
                          EventStickerTag(
                            key: const ValueKey('event-count-staff-chip'),
                            label: l10n.eventDetailStaffPresent(staffPresent),
                            small: true,
                          ),
                        if (s == AttendanceStatus.present && guestsPresent > 0)
                          EventStickerTag(
                            key: const ValueKey('event-count-guests-chip'),
                            label: l10n.eventDetailGuestsPresent(guestsPresent),
                            small: true,
                          ),
                      ],
                    ),
              ],
            ),
            if (footer != null) ...[const SizedBox(height: 12), footer!],
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({
    super.key,
    required this.color,
    required this.label,
    required this.count,
    this.chips = const [],
  });

  final Color color;
  final String label;
  final int count;
  final List<Widget> chips;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    // Stip met inkrand, getal in de smalle letter.
    final dot = EventStickerDot(color: color);
    final text = Text(label, style: TextStyle(fontSize: 15, color: t.inkSoft));
    final number = Text(
      '$count',
      style: DesignType.cond(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        color: t.ink,
        height: 1.1,
      ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    );
    if (AssistjeDesign.of(context).dark) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          dot,
          const SizedBox(width: 6),
          text,
          const SizedBox(width: 6),
          number,
          for (final c in chips) ...[const SizedBox(width: 6), c],
        ],
      );
    }
    // Licht: bij grote tekst zakken de chipjes onder het label.
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            dot,
            const SizedBox(width: 6),
            Flexible(child: text),
            const SizedBox(width: 6),
            number,
          ],
        ),
        ...chips,
      ],
    );
  }
}
