import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../agenda/data/models/agenda_models.dart';
import '../../data/models/event_detail_models.dart';
import 'event_responses_card.dart';
import 'event_section_card.dart';
import 'event_sticker.dart';

/// De lijst per groep, zoals op de eventpagina: spelers per antwoord, dan
/// staf, gasten en toeschouwers (elk in een eigen kaart). Lege groepen
/// vallen weg.
///
/// Een gast die meedoet staat onder 'Aanwezig', met het label gast erachter —
/// anders stond er 14 in de lijst en 15 in de reacties erboven. Het blok
/// Gasten houdt alleen de gasten die de trainer nog moet aanvinken, en dat is
/// alleen zijn zaak.
List<Widget> buildEventPlayerGroups(
  BuildContext context,
  List<EventPlayer> players, {
  required bool isTrainer,
}) {
  final l10n = AppLocalizations.of(context);
  final groups = <Widget>[];

  // De telling staat gedempt achter het label (zoals "DIENSTEN  4"), geen
  // gekleurd pilletje.
  for (final status in EventResponsesCard.order) {
    final group = [
      for (final p in players)
        if (p.status == status &&
            (p.kind == EventPlayerKind.player ||
                (p.kind == EventPlayerKind.guest &&
                    status == AttendanceStatus.present)))
          p,
    ];
    if (group.isEmpty) continue;
    groups.add(
      EventSectionCard(
        key: ValueKey('event-group-${status.name}'),
        title: eventStatusLabel(l10n, status),
        count: group.length,
        child: _Rows(players: group),
      ),
    );
  }

  final staff = [
    for (final p in players)
      if (p.kind == EventPlayerKind.staff) p,
  ];
  if (staff.isNotEmpty) {
    final present = staff
        .where((p) => p.status == AttendanceStatus.present)
        .length;
    groups.add(
      EventSectionCard(
        key: const ValueKey('event-group-staff'),
        title: l10n.eventDetailStaff,
        trailing: MutedCount('$present/${staff.length}'),
        child: _Rows(players: staff, showStatus: true),
      ),
    );
  }

  // Wie meedoet staat al onder Aanwezig; hier de rest, alleen voor de
  // trainer. Het getal is dus gewoon hoeveel er nog openstaan.
  final guests = [
    for (final p in players)
      if (p.kind == EventPlayerKind.guest &&
          p.status != AttendanceStatus.present)
        p,
  ];
  if (isTrainer && guests.isNotEmpty) {
    groups.add(
      EventSectionCard(
        key: const ValueKey('event-group-guests'),
        title: l10n.eventDetailGuests,
        count: guests.length,
        child: _Rows(players: guests, showStatus: true),
      ),
    );
  }

  final spectators = [
    for (final p in players)
      if (p.kind == EventPlayerKind.spectator) p,
  ];
  if (spectators.isNotEmpty) {
    groups.add(
      EventSectionCard(
        key: const ValueKey('event-group-spectators'),
        title: l10n.eventDetailSpectators,
        count: spectators.length,
        child: _Rows(players: spectators),
      ),
    );
  }
  return groups;
}

class _Rows extends StatelessWidget {
  const _Rows({required this.players, this.showStatus = false});

  final List<EventPlayer> players;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    // Licht: jouw rij is een eigen sticker, dus geen stippellijn ernaast.
    final dark = AssistjeDesign.of(context).dark;
    bool own(int i) => !dark && players[i].isMe;
    return Column(
      children: [
        for (var i = 0; i < players.length; i++) ...[
          if (i > 0 && !own(i) && !own(i - 1)) const StickerDivider(),
          EventPlayerRow(player: players[i], showStatus: showStatus),
        ],
      ],
    );
  }
}

/// "08 okt 2026, 19:02" (als `toLocaleString('nl-NL', …)` in de PWA).
String eventChangedAt(DateTime at) {
  final local = at.toLocal();
  final month = DateFormat.MMM('nl').format(local).replaceAll('.', '');
  final day = local.day.toString().padLeft(2, '0');
  return '$day $month ${local.year}, ${DateFormat.Hm('nl').format(local)}';
}

/// Eén persoon in de lijst: rugnummer, avatar, naam met badges, reden. Een
/// tik klapt uit wanneer en door wie het antwoord het laatst wijzigde.
///
/// Licht: jouw rij ("Jij") is een zon-gele sticker in de kaart (ronding 12,
/// inkrand, schaduw 2, marge 6/2), zoals jouw rij in Poule en Diensten; de
/// namen blijven recht onder die van de andere rijen staan.
class EventPlayerRow extends StatefulWidget {
  const EventPlayerRow({
    super.key,
    required this.player,
    this.showStatus = false,
  });

  final EventPlayer player;
  final bool showStatus;

  @override
  State<EventPlayerRow> createState() => _EventPlayerRowState();
}

class _EventPlayerRowState extends State<EventPlayerRow> {
  bool _open = false;

  String _changedText(AppLocalizations l10n) {
    final p = widget.player;
    final at = p.respondedAt;
    if (at == null) return l10n.eventDetailLastChanged('—');
    final by = p.changedBy;
    if (by == null) return l10n.eventDetailLastChanged(eventChangedAt(at));
    final who = by.self
        ? l10n.eventDetailChangedBySelf(by.name.split(' ').first)
        : by.name;
    return l10n.eventDetailLastChangedBy(eventChangedAt(at), who);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final p = widget.player;
    final showStatus = widget.showStatus;
    final personal = p.kind == EventPlayerKind.player;
    final injured = personal && p.isInjured;

    final badges = <Widget>[
      if (p.isCaptain)
        Semantics(
          label: l10n.eventDetailCaptain,
          excludeSemantics: true,
          child: Container(
            width: 16,
            height: 16,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AssistjeDesign.sun,
              shape: BoxShape.circle,
              border: Border.all(color: eventStickerInk(context), width: 1.2),
            ),
            child: Text(
              'C',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AssistjeDesign.of(context).dark
                    ? const Color(0xFF111827)
                    : AssistjeDesign.ink,
              ),
            ),
          ),
        ),
      if (p.isKeeper)
        StatusSticker.keeper(
          key: ValueKey('event-player-keeper-${p.rowKey ?? p.id}'),
          label: l10n.eventDetailKeeperBadge,
        ),
      if (injured)
        StatusSticker.injured(label: l10n.eventDetailInjuredBadge)
      else if (p.isOnVacation && personal)
        StatusSticker.vacation(label: l10n.eventDetailVacationBadge),
      // Een klein wit stickerlabel.
      if (p.isGuest || p.kind == EventPlayerKind.guest)
        EventStickerTag(
          key: ValueKey('event-player-guest-badge-${p.rowKey ?? p.id}'),
          label: l10n.eventDetailGuestBadge,
          small: true,
        ),
      if (p.kind == EventPlayerKind.spectator)
        EventStickerTag(label: l10n.eventDetailSpectatorBadge, small: true),
    ];

    final dark = AssistjeDesign.of(context).dark;
    final own = !dark && p.isMe;
    // De sticker van jouw rij: de marge gaat van de binnenruimte af (de
    // rand van een [Material] ligt óver de inhoud en kost geen ruimte).
    const marginH = 6.0;
    const marginV = 2.0;
    const border = AssistjeDesign.stickerBorder;
    final rowKey = p.rowKey ?? '${p.kind.name}-${p.id}';
    final row = Padding(
      padding: own
          ? const EdgeInsets.symmetric(
              horizontal: 16 - marginH,
              vertical: 10 - marginV,
            )
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Text(
              p.shirtNumber?.toString() ?? '',
              textAlign: TextAlign.center,
              style: DesignType.cond(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: t.ink,
                height: 1.1,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
          const SizedBox(width: 10),
          AppAvatar(name: p.name, imageUrl: p.avatarUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        p.isMe ? l10n.eventDetailYou : p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                    ),
                    for (final b in badges) ...[const SizedBox(width: 6), b],
                  ],
                ),
                if (p.reason != null && p.reason!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      p.reason!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: t.muted),
                    ),
                  ),
              ],
            ),
          ),
          if (showStatus) ...[
            const SizedBox(width: 8),
            EventStickerTag(
              label: eventStatusLabel(l10n, p.status),
              small: true,
              background: eventStickerTint(context, p.status),
              foreground: eventStickerTintInk(context, p.status),
            ),
          ],
          const SizedBox(width: 8),
          AnimatedRotation(
            turns: _open ? 0.5 : 0,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200),
            child: Icon(PhosphorIconsBold.caretDown, size: 14, color: t.muted),
          ),
        ],
      ),
    );

    final detailText = Text(
      _changedText(l10n),
      style: TextStyle(fontSize: 14, color: t.inkSoft),
    );
    // Uitgeklapt: in donker een haarlijn erboven, in licht een stippellijn.
    final Widget detail = dark
        ? Container(
            key: ValueKey('event-player-detail-$rowKey'),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: t.lineSoft)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: detailText,
          )
        : Column(
            key: ValueKey('event-player-detail-$rowKey'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const StickerDivider(),
              Padding(
                padding: own
                    ? const EdgeInsets.fromLTRB(
                        16 - marginH,
                        12,
                        16 - marginH,
                        12 - marginV,
                      )
                    : const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: detailText,
              ),
            ],
          );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          expanded: _open,
          child: InkWell(
            key: ValueKey('event-player-toggle-$rowKey'),
            onTap: () => setState(() => _open = !_open),
            child: row,
          ),
        ),
        AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: _open ? detail : const SizedBox(width: double.infinity),
        ),
      ],
    );

    final key = ValueKey('event-player-$rowKey');
    if (!own) return KeyedSubtree(key: key, child: content);
    final radius = BorderRadius.circular(12);
    return Container(
      key: key,
      margin: const EdgeInsets.symmetric(
        horizontal: marginH,
        vertical: marginV,
      ),
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: AssistjeDesign.of(context).shadow(StickerLift.dot),
      ),
      // Een eigen Material, zodat de tik zichtbaar is op het geel.
      child: Material(
        key: const ValueKey('event-player-own'),
        color: AssistjeDesign.sun,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: AssistjeDesign.ink, width: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );
  }
}
