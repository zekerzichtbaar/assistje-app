import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/assistje_tokens.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../live/presentation/widgets/live_ui.dart'
    show liveResultSuffixText;
import '../../data/models/event_detail_models.dart';
import 'event_info_card.dart' show eventDetailFullDate;
import 'event_match_field.dart';

/// Het woord op het veld bij een beker- of oefenwedstrijd; een gewone
/// competitiewedstrijd is vanzelf een wedstrijd en krijgt niets.
String? matchFieldLabel(AppLocalizations l10n, String? competition) =>
    switch (competition) {
      'cup' => l10n.competitionCup,
      'friendly' => l10n.competitionFriendly,
      _ => null,
    };

/// De onderregel op het veld na verlenging of strafschoppen: "na verlenging",
/// "4–3 na strafschoppen".
String? matchFieldBelow(AppLocalizations l10n, String? suffix) =>
    liveResultSuffixText(l10n, suffix);

/// Bovenaan een wedstrijd in de nieuwe stijl (`MatchHeroField` in
/// `EventDetail.tsx`): de stickerkaart met het veld, en daaronder de datum en
/// de verzameltijd. Vóór de aftrap staat de aftraptijd in het bordje, daarna
/// de stand; tijdens de wedstrijd loopt de speeltijd erboven mee.
///
/// In de app staat het scorebord met de tijdlijn op het live-scherm; is er
/// iets te volgen of na te lezen, dan opent een tik op de kaart dat scherm
/// ([onOpenLive]).
class EventMatchHero extends StatefulWidget {
  const EventMatchHero({
    super.key,
    required this.event,
    required this.teamName,
    this.logoUrl,
    this.logoFills = false,
    this.onOpenLive,
    this.recap,
  });

  final EventDetail event;

  /// De naam van het eigen team, als de wedstrijd zelf geen ploegnamen heeft.
  final String teamName;
  final String? logoUrl;
  final bool logoFills;
  final VoidCallback? onOpenLive;

  /// Na de wedstrijd: Daans nabeschouwing onder het veld, op de plek van de
  /// datumregel (de stand staat er al, de datum zie je in de agenda).
  final Widget? recap;

  @override
  State<EventMatchHero> createState() => _EventMatchHeroState();
}

class _EventMatchHeroState extends State<EventMatchHero> {
  Timer? _ticker;

  bool get _clockRunning {
    final live = widget.event.live;
    return live != null && live.isLive && live.endedAt == null && live.running;
  }

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(EventMatchHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  /// De speeltijd boven het bordje loopt mee zolang de klok loopt.
  void _syncTicker() {
    if (_clockRunning && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!_clockRunning) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final e = widget.event;
    final live = e.live;
    // `we_are_home ?? is_home !== false`: zonder gegevens zijn wij thuis.
    final weAreHome = e.isHome != false;
    final isLive = live != null && live.isLive && live.endedAt == null;
    final ended = live?.endedAt != null;
    final hasScore =
        isLive || ended || e.homeScore != null || e.awayScore != null;
    final time = DateFormat('HH:mm');

    final String? above;
    if (isLive) {
      above = live.clockLabel(DateTime.now());
    } else if (e.isCancelled) {
      above = l10n.eventDetailCancelled;
    } else if (hasScore) {
      above = l10n.agendaB4Final;
    } else {
      above = null;
    }

    final meetAt = e.meetAt;
    final strong = TextStyle(
      fontWeight: FontWeight.w600,
      color: t.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final card = MatchStickerCard(
      key: const ValueKey('event-match-hero'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EventMatchField(
            homeTeam:
                e.homeTeam ??
                (weAreHome ? widget.teamName : l10n.eventDetailHome),
            awayTeam:
                e.awayTeam ??
                (weAreHome ? l10n.eventDetailAway : widget.teamName),
            ownSide: weAreHome ? 'home' : 'away',
            ownLogoUrl: widget.logoUrl,
            ownLogoFills: widget.logoFills,
            opponentLogo: e.opponentLogo,
            label: matchFieldLabel(l10n, e.competition),
            score: hasScore ? (e.homeScore ?? 0, e.awayScore ?? 0) : null,
            kickoff: time.format(e.startsAt.toLocal()),
            above: above,
            below: !isLive && hasScore
                ? matchFieldBelow(l10n, live?.resultSuffix)
                : null,
          ),
          if (widget.recap case final recap?)
            recap
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: eventDetailFullDate(e.startsAt)),
                    if (meetAt != null) ...[
                      TextSpan(text: ' · ${l10n.eventDetailMeetAt} '),
                      TextSpan(
                        text: time.format(meetAt.toLocal()),
                        style: strong,
                      ),
                    ],
                  ],
                ),
                key: const ValueKey('event-match-hero-date'),
                style: TextStyle(fontSize: 13, color: t.muted),
              ),
            ),
        ],
      ),
    );

    final open = widget.onOpenLive;
    if (open == null) return card;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: open,
        child: card,
      ),
    );
  }
}
