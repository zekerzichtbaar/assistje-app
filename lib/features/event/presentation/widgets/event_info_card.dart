import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../agenda/data/models/agenda_models.dart';
import '../../../agenda/presentation/widgets/agenda_b4.dart' show B4InfoItem;
import '../../../agenda/presentation/widgets/event_card.dart' show LiveBadge;
import '../../data/models/event_detail_models.dart';
import 'event_match_hero.dart' show matchFieldLabel;
import 'event_sticker.dart';

/// Woord op de typebadge (bij een beker-/oefenwedstrijd dát woord).
String eventDetailTypeLabel(AppLocalizations l10n, EventDetail event) {
  if (event.isMatch) {
    return switch (event.competition) {
      'cup' => l10n.competitionCup,
      'friendly' => l10n.competitionFriendly,
      'league' => l10n.eventDetailCompetitionLeague,
      _ => l10n.eventTypeMatch,
    };
  }
  return switch (event.type) {
    EventType.training => l10n.eventTypeTraining,
    EventType.activity => l10n.eventTypeActivity,
    _ => l10n.eventTypeMatch,
  };
}

/// De titel van het scherm: bij een wedstrijd "thuis - uit", anders de titel.
String eventDetailTitle(AppLocalizations l10n, EventDetail event) {
  if (event.isMatch && (event.homeTeam != null || event.awayTeam != null)) {
    return '${event.homeTeam ?? ''} - ${event.awayTeam ?? ''}';
  }
  final title = event.title.trim();
  return title.isEmpty ? eventDetailTypeLabel(l10n, event) : title;
}

/// "zaterdag 11 oktober 2026".
String eventDetailFullDate(DateTime date) =>
    DateFormat('EEEE d MMMM y', 'nl').format(date.toLocal());

/// Langer dan dit en een naam valt op het veld (en in de balk) misschien weg:
/// dan staat de wedstrijd voluit in de kaart. Daaronder is het dubbel.
const int eventFullTitleMinLength = 29;

/// De wedstrijdinfo-kaart (`Wedstrijdinfo` in de PWA): type, datum en tijden,
/// locatie, notities, afgelast en de bond-info. RSVP en knoppen komen eronder
/// als [children].
///
/// Bij een wedstrijd is dit de kaart "praktisch" onder je antwoord
/// ([EventAnswerCard]): geen titel (die staat al in de balk en op het veld,
/// behalve als hij lang is) en geen begintijd (die staat op het bordje), alleen
/// nog het einde.
///
/// Een platte sticker (rand zonder schaduw; de knoppen erin zijn de stickers),
/// datum en tijden in de smalle hoofdletter (stickervel, regel 4: labels en
/// tijd), "Afgelast" als roze label naast het type (nooit rood) en de
/// bond-labels in smalle hoofdletters.
class EventInfoCard extends StatelessWidget {
  const EventInfoCard({
    super.key,
    required this.event,
    this.children = const [],
    this.onRoute,
  });

  /// Opens the route planner to the venue.
  final ValueChanged<String>? onRoute;

  final EventDetail event;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final e = event;

    final soft = DesignType.cond(
      fontSize: 14,
      color: t.ink,
      height: 1.3,
      letterSpacing: 14 * 0.06,
    );

    String time(DateTime d) => DateTile.timeLabel(d.toLocal());
    // Labels in hoofdletters (de tijden blijven cijfers), vast aan hun tijd,
    // zodat bij grote tekst "EIND" niet los van "16:15" staat.
    String label(String text) => text.toUpperCase();
    const gap = '\u00A0';

    // Bij een wedstrijd staat het veld erboven (stand, datum en
    // verzameltijd); hier alleen nog start en eind.
    final heroOnTop = e.isMatch;
    final sportlink = e.sportlink;

    final times = <InlineSpan>[
      if (e.meetAt != null && !heroOnTop) ...[
        TextSpan(text: '${label(l10n.eventDetailMeetAt)}$gap'),
        TextSpan(text: time(e.meetAt!)),
        TextSpan(
          text: '  ·  ',
          style: TextStyle(color: t.muted),
        ),
      ],
      // De aftrap staat al op het bordje van het veld: daar één keer.
      if (!heroOnTop) ...[
        TextSpan(text: '${label(l10n.eventDetailStartsAt)}$gap'),
        TextSpan(text: time(e.startsAt)),
      ],
      if (e.endsAt != null) ...[
        if (!heroOnTop)
          TextSpan(
            text: '  ·  ',
            style: TextStyle(color: t.muted),
          ),
        TextSpan(text: '${label(l10n.eventDetailEndsAt)}$gap'),
        TextSpan(text: time(e.endsAt!)),
      ],
    ];
    final fullTitle = eventDetailTitle(l10n, e);
    // In full: the top bar and the field cut a long name off. Not when it
    // only repeats the badge ("Training"), and at a match only when it is
    // long (the names are on the field right above).
    final showTitle =
        fullTitle != eventDetailTypeLabel(l10n, e) &&
        (!heroOnTop || fullTitle.length >= eventFullTitleMinLength);

    return AppCard(
      key: const ValueKey('event-info'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showTitle) ...[
            Text(
              fullTitle,
              key: const ValueKey('event-full-title'),
              style: DesignType.wide(fontSize: 18, height: 1.2, color: t.ink),
            ),
            const SizedBox(height: 10),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (e.isLive && e.live != null)
                LiveBadge(live: e.live!)
              // A cup match or friendly already says so on the field above.
              else if (matchFieldLabel(l10n, e.competition) == null)
                _TypeBadge(event: e),
              if (e.isMatch && e.isHome != null)
                _Chip(
                  label: e.isHome!
                      ? l10n.eventDetailHome
                      : l10n.eventDetailAway,
                ),
              if (e.isCancelled)
                EventStickerTag(
                  key: const ValueKey('event-cancelled'),
                  label: l10n.eventDetailCancelled,
                  background: AssistjeDesign.chosenAbsent,
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (!heroOnTop) ...[
            Text(
              label(eventDetailFullDate(e.startsAt)),
              key: const ValueKey('event-date'),
              style: soft,
            ),
            const SizedBox(height: 4),
          ],
          if (times.isNotEmpty)
            Text.rich(
              TextSpan(children: times),
              key: const ValueKey('event-times'),
              style: soft,
            ),
          if (e.venue != null && e.venue!.trim().isNotEmpty) ...[
            if (times.isNotEmpty) const SizedBox(height: 6),
            Row(
              children: [
                // Eén speldje per regel: met Route erachter draagt die het
                // speldje, anders staat het voor de plaats.
                if (onRoute == null) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: AppIcon(
                      PhosphorIconsDuotone.mapPin,
                      size: 14,
                      color: t.muted,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    e.venue!,
                    key: const ValueKey('event-venue'),
                    style: TextStyle(fontSize: 14, color: t.ink),
                  ),
                ),
                if (onRoute case final onRoute?) ...[
                  const SizedBox(width: 12),
                  B4InfoItem(
                    key: const ValueKey('event-route'),
                    glyph: GlyphName.pin,
                    text: l10n.agendaB4Route,
                    semanticLabel: l10n.agendaB4RouteTo(e.venue!),
                    onTap: () => onRoute(e.venue!),
                  ),
                ],
              ],
            ),
          ],

          if (e.notes != null && e.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            const StickerDivider(),
            const SizedBox(height: 12),
            Text(
              e.notes!,
              key: const ValueKey('event-notes'),
              style: TextStyle(fontSize: 14, color: t.ink),
            ),
          ],
          if (sportlink != null && !sportlink.isEmpty) ...[
            const SizedBox(height: 12),
            const StickerDivider(),
            const SizedBox(height: 12),
            _SportlinkRows(info: sportlink),
          ],
          for (final child in children) ...[
            const SizedBox(height: 12),
            const StickerDivider(),
            const SizedBox(height: 12),
            child,
          ],
        ],
      ),
    );
  }
}

/// Bij een wedstrijd direct onder het veld: je antwoord (Aanwezig / Afwezig /
/// Kijken, met de reden) en daaronder de knoppen (Opstelling, Aanwezigheid).
/// Daarvoor open je dit scherm meestal; het praktische zakt één kaart.
class EventAnswerCard extends StatelessWidget {
  const EventAnswerCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: const ValueKey('event-answer'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) ...[
              const SizedBox(height: 12),
              const StickerDivider(),
              const SizedBox(height: 12),
            ],
            child,
          ],
        ],
      ),
    );
  }
}

class _SportlinkRows extends StatelessWidget {
  const _SportlinkRows({required this.info});

  final SportlinkInfo info;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    // Het label in de smalle hoofdletter van 12, in inkt.
    final labelStyle = DesignType.cond(
      fontSize: 12,
      color: t.ink,
      letterSpacing: 12 * 0.06,
    );
    final rows = <(String, String?)>[
      (l10n.eventDetailSportlinkField, info.field),
      (l10n.eventDetailSportlinkDressingRoom, info.dressingRoom),
      (l10n.eventDetailSportlinkReferee, info.referee),
    ];
    return Column(
      key: const ValueKey('event-sportlink'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (label, value) in rows)
          if (value != null && value.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                // Het smalle label op de lijn van de waarde.
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  SizedBox(
                    width: 96,
                    child: Text(label.toUpperCase(), style: labelStyle),
                  ),
                  Expanded(
                    child: Text(
                      value,
                      style: TextStyle(fontSize: 14, color: t.ink),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

class _TypeBadge extends StatelessWidget {
  const _TypeBadge({required this.event});

  final EventDetail event;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final glyph = switch (event.type) {
      EventType.training => GlyphName.tactics,
      EventType.activity => GlyphName.party,
      _ => GlyphName.trophy,
    };
    // Een wit stickerlabel met het getekende icoon, zoals het
    // WINTERSTOP-pilletje (geen roze vlak in de clubkleur).
    return EventStickerTag(
      key: const ValueKey('event-type-badge'),
      label: eventDetailTypeLabel(l10n, event),
      leading: Glyph(glyph, size: 16),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return EventStickerTag(label: label);
  }
}
