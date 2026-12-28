import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../fines/application/money.dart';
import '../../data/models/agenda_models.dart';

/// Labels voor de RSVP-knoppen.
String rsvpLabel(AppLocalizations l10n, AttendanceStatus status) =>
    switch (status) {
      AttendanceStatus.present => l10n.rsvpPresent,
      AttendanceStatus.absent => l10n.rsvpAbsent,
      AttendanceStatus.nonplay => l10n.rsvpNonplay,
      AttendanceStatus.pending => '',
    };

/// Wat niet reageren kost: [text] kort voor op het etiket ("Uiterlijk za
/// 14:30 · € 5 boete"), [spoken] voluit voor VoiceOver ("Reageer uiterlijk
/// zaterdag 14:30, anders € 5 boete").
typedef FineWarningCopy = ({String text, String spoken});

/// De tekst van het boete-etiket ([FineWarningSticker]), of `null` when you
/// already answered, the deadline has passed or it costs nothing.
///
/// A deadline a week or more away gets its date, otherwise "za" could be any
/// Saturday. A deadline at midnight (local) shows the day before without a
/// time: "uiterlijk di 19 jan", not "vóór wo 20 jan 00:00".
FineWarningCopy? fineWarningCopy(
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
  // Whole euros without ",00": then it fits on one line on a small phone.
  final amount = formatCents(warning.amountCents).replaceFirst(',00', '');
  return (
    text: l10n.agendaFineWarning(
      when(
        DateTile.weekdayLabel(day),
        '${day.day} ${DateTile.monthLabel(day)}',
      ),
      amount,
    ),
    spoken: l10n.agendaFineWarningSpoken(
      when(
        DateFormat.EEEE('nl').format(day),
        DateFormat('d MMMM', 'nl').format(day),
      ),
      amount,
    ),
  );
}

/// Het boete-etiket bij de antwoordknoppen (agendakaart en eventpagina): een
/// perzik pilletje met inkrand, wekker en de smalle hoofdletter van de
/// opkomststicker (`B4TurnoutBar`): "UITERLIJK DI 19 JAN · € 5 BOETE". Links
/// uitgelijnd; met grote tekst loopt het door op een tweede regel. VoiceOver
/// leest de hele zin.
class FineWarningSticker extends StatelessWidget {
  const FineWarningSticker({super.key, required this.copy});

  final FineWarningCopy copy;

  @override
  Widget build(BuildContext context) {
    const size = 13.0;
    final icon = MediaQuery.textScalerOf(context).scale(14).clamp(14.0, 24.0);
    return Semantics(
      label: copy.spoken,
      excludeSemantics: true,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(7, 3, 9, 3),
          decoration: BoxDecoration(
            color: AssistjeDesign.peach,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: AssistjeDesign.ink,
              width: AssistjeDesign.stickerBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                PhosphorIconsBold.alarm,
                size: icon,
                color: AssistjeDesign.ink,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  copy.text.toUpperCase(),
                  style:
                      DesignType.cond(
                        fontSize: size,
                        color: AssistjeDesign.ink,
                        height: 1.15,
                        letterSpacing: size * 0.04,
                      ).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ),
            ],
          ),
        ),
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
