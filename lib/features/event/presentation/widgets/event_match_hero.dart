import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/app_card.dart';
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

/// Bovenaan een wedstrijd (`MatchHeroField` in
/// `EventDetail.tsx`): de stickerkaart met het veld, en daaronder de datum en
/// de verzameltijd. Vóór de aftrap staat de aftraptijd in het bordje, daarna
/// de stand; tijdens de wedstrijd loopt de speeltijd erboven mee.
///
/// In de app staat het scorebord met de tijdlijn op het live-scherm; is er
/// iets te volgen of na te lezen, dan opent een tik op de kaart dat scherm
/// ([onOpenLive]).
///
/// Licht: een witte sticker met de kop van het bord Wedstrijd erin
/// ([EventMatchField]); alleen met [onOpenLive] (tikbaar) heeft hij een
/// schaduw en schuift hij bij indrukken in zijn schaduw (regel 2). De
/// datumregel staat in de smalle hoofdletter (regel 4: labels en tijd).
/// Donker: de [MatchStickerCard] van altijd.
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
    final dark = AssistjeDesign.of(context).dark;
    final strong = TextStyle(
      fontWeight: FontWeight.w600,
      color: t.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    // Licht: "ZONDAG 11 OKTOBER 2099 · VERZAMELEN 13:15" in de smalle
    // hoofdletter; voorgelezen zoals het er in gewone letters staat.
    final dateText = eventDetailFullDate(e.startsAt);
    final meetText = meetAt == null ? null : time.format(meetAt.toLocal());
    // Licht: "VERZAMELEN" blijft aan zijn tijd vast.
    final meetLine = meetText == null
        ? null
        : '${l10n.eventDetailMeetAt}\u00A0$meetText';
    final Widget dateLine = dark
        ? Text.rich(
            TextSpan(
              children: [
                TextSpan(text: dateText),
                if (meetText != null) ...[
                  TextSpan(text: ' · ${l10n.eventDetailMeetAt} '),
                  TextSpan(text: meetText, style: strong),
                ],
              ],
            ),
            key: const ValueKey('event-match-hero-date'),
            style: TextStyle(fontSize: 13, color: t.muted),
          )
        : Text(
            [dateText, ?meetLine].join(' · ').toUpperCase(),
            key: const ValueKey('event-match-hero-date'),
            semanticsLabel: [dateText, ?meetLine].join(' · '),
            style: DesignType.cond(
              fontSize: 13,
              color: t.ink,
              height: 1.3,
              letterSpacing: 13 * 0.06,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          );

    final content = Column(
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
            child: dateLine,
          ),
      ],
    );

    final open = widget.onOpenLive;
    if (!dark) {
      final card = AppCard(
        key: const ValueKey('event-match-hero'),
        padding: EdgeInsets.zero,
        lifted: open != null,
        onTap: open,
        child: content,
      );
      return open == null ? card : Semantics(button: true, child: card);
    }

    final card = MatchStickerCard(
      key: const ValueKey('event-match-hero'),
      child: content,
    );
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
