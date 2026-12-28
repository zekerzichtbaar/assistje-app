import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/agenda_models.dart';

/// Labels voor de RSVP-knoppen.
String rsvpLabel(AppLocalizations l10n, AttendanceStatus status) =>
    switch (status) {
      AttendanceStatus.present => l10n.rsvpPresent,
      AttendanceStatus.absent => l10n.rsvpAbsent,
      AttendanceStatus.nonplay => l10n.rsvpNonplay,
      AttendanceStatus.pending => '',
    };

/// Tot wanneer je kunt reageren: [text] kort onder de kaart ("Reageer
/// uiterlijk za 14:30"), [spoken] voluit voor VoiceOver ("Reageer uiterlijk
/// zaterdag 14:30").
typedef RsvpDeadlineCopy = ({String text, String spoken});

/// De tekst van de deadline-regel ([RsvpDeadlineNote]), of `null` als je al
/// antwoordde of de deadline voorbij is. Hij staat er alleen als niet
/// reageren een boete kost (`fine_warning`), maar het bedrag staat er niet
/// in: de regel helpt je herinneren, hij dreigt niet.
///
/// "Uiterlijk" en niet "vóór": een deadline om middernacht toont de dag
/// ervoor zonder tijd ("uiterlijk di 19 jan", niet "vóór wo 20 jan 00:00"),
/// en "vóór di" zou maandag betekenen. Een deadline over zes dagen of meer
/// krijgt zijn datum, anders kan "za" elke zaterdag zijn.
RsvpDeadlineCopy? rsvpDeadlineCopy(
  AppLocalizations l10n,
  FineWarning? warning,
  AttendanceStatus? myStatus,
  DateTime now,
) {
  if (warning == null ||
      (myStatus ?? AttendanceStatus.pending) != AttendanceStatus.pending ||
      !warning.deadline.isAfter(now)) {
    return null;
  }
  final at = warning.deadline.toLocal();
  final nearby = warning.deadline.difference(now) < const Duration(days: 6);
  final midnight = at.hour == 0 && at.minute == 0;
  final day = midnight ? DateTime(at.year, at.month, at.day - 1) : at;
  String when(String weekday, String date) => [
    weekday,
    if (!nearby) date,
    if (!midnight) DateTile.timeLabel(at),
  ].join(' ');
  return (
    text: l10n.agendaRsvpDeadline(
      when(
        DateTile.weekdayLabel(day),
        '${day.day} ${DateTile.monthLabel(day)}',
      ),
    ),
    spoken: l10n.agendaRsvpDeadline(
      when(
        DateFormat.EEEE('nl').format(day),
        DateFormat('d MMMM', 'nl').format(day),
      ),
    ),
  );
}

/// Tot wanneer je kunt reageren: een klein wekkertje en gewone tekst in de
/// gedempte kleur, zonder vlak of rand. Rustig met opzet: de gele rondjes
/// zeggen al dat je nog moet kiezen, dit zegt alleen tot wanneer. [small]:
/// rechts naast de opkomst op de agendakaart; anders onder de knoppen van de
/// eventpagina. Met grote tekst loopt hij door op een tweede regel.
class RsvpDeadlineNote extends StatelessWidget {
  const RsvpDeadlineNote({super.key, required this.copy, this.small = false});

  final RsvpDeadlineCopy copy;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final size = small ? 12.0 : 14.0;
    final icon = MediaQuery.textScalerOf(context).scale(size).clamp(size, 24.0);
    return Semantics(
      label: copy.spoken,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(PhosphorIconsBold.alarm, size: icon, color: t.muted),
          SizedBox(width: small ? 4 : 5),
          Flexible(
            child: Text(
              copy.text,
              style: DesignType.cond(
                fontSize: size,
                color: t.muted,
                height: 1.2,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
        ],
      ),
    );
  }
}

/// Het woord op de typebadge (bij een beker-/oefenwedstrijd dát woord).
String eventTypeLabel(AppLocalizations l10n, AgendaEvent event) =>
    eventKindLabel(l10n, event.type, event.competition);

/// Het woord voor een soort event, los van het model (agenda of detail).
String eventKindLabel(
  AppLocalizations l10n,
  EventType type,
  String? competition,
) {
  if (type == EventType.match) {
    return switch (competition) {
      'cup' => l10n.competitionCup,
      'friendly' => l10n.competitionFriendly,
      _ => l10n.eventTypeMatch,
    };
  }
  return switch (type) {
    EventType.training => l10n.eventTypeTraining,
    EventType.activity => l10n.eventTypeActivity,
    _ => l10n.eventTypeMatch,
  };
}

/// Groene live-badge met lopende wedstrijdklok (`Live · 38'`).
class LiveBadge extends StatefulWidget {
  const LiveBadge({super.key, required this.live});

  final LiveState live;

  @override
  State<LiveBadge> createState() => _LiveBadgeState();
}

class _LiveBadgeState extends State<LiveBadge> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(LiveBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.live.running) {
      _ticker ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      key: const ValueKey('live-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        // emerald-700: witte tekst haalt 4.5:1.
        color: StatusColors.emerald700,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: Color(0xFFFFFFFF),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            l10n
                .agendaLive(widget.live.clockLabel(DateTime.now()))
                .toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: Color(0xFFFFFFFF),
            ),
          ),
        ],
      ),
    );
  }
}
