import 'dart:async';

import 'package:flutter/material.dart';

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
