import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../event/presentation/widgets/event_match_field.dart';
import '../../../event/presentation/widgets/event_match_hero.dart'
    show matchFieldLabel;
import '../../data/models/live_models.dart';
import 'live_ui.dart';

/// Het scorebord bovenaan (`LiveScoreboard` in `EventDetail.tsx`): status,
/// meekijkers en volgen in de kop, daaronder thuis – klok – uit en bij een
/// set-scoremodel de setstanden.
///
/// Nieuwe stijl: één stickerkaart met bovenin hetzelfde veld als de kaart
/// in de agenda (wie erop tikt, landt op wat hij net zag), daaronder
/// meekijkers en volgen, de setstanden en de secties van [footer].
class LiveScoreboard extends StatelessWidget {
  const LiveScoreboard({
    super.key,
    required this.match,
    required this.now,
    required this.onToggleFollow,
    this.footer = const [],
    this.teamName,
    this.logoUrl,
    this.logoFills = false,
  });

  final LiveMatch match;
  final DateTime now;
  final VoidCallback onToggleFollow;

  /// Extra secties onder de stand (klokbediening, "Gebeurtenis").
  final List<Widget> footer;

  /// Het eigen team op het veld (nieuwe stijl): de naam als de wedstrijd
  /// geen ploegnamen heeft, en het clublogo in de ring.
  final String? teamName;
  final String? logoUrl;
  final bool logoFills;

  @override
  Widget build(BuildContext context) {
    if (AssistjeDesign.isNextOf(context)) return _next(context);
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final clock = match.clock;
    final event = match.event;
    final names = LivePeriodNames.of(l10n, match.rules);
    final inPlay = clock.inPlay;

    final String status;
    if (inPlay) {
      status = l10n.liveBadge;
    } else if (clock.isEnded || event.homeScore != null) {
      status = l10n.liveStatusReport;
    } else {
      status = l10n.liveStatusNotStarted;
    }

    // Een deel voorbij de reguliere speeltijd heet naar de verlenging.
    final extra = clock.extraPeriod(names.count);
    String? sub;
    if (clock.isPaused) {
      sub = names.breakLabel;
    } else if (inPlay && extra != null) {
      sub = l10n.liveExtraPeriod(extra);
    } else if (inPlay && names.count > 1 && names.part.isNotEmpty) {
      sub = l10n.livePeriodOrdinal(clock.currentPeriod, names.part);
    } else if (clock.isEnded) {
      sub = clock.shootoutOpen ? l10n.liveShootout : l10n.liveEnded;
    }

    // Na verlenging of strafschoppen zegt de stand alleen niet genoeg: een
    // gewonnen 2-2 hoort niet als gelijkspel te lezen.
    final suffix = inPlay
        ? null
        : liveResultSuffixText(l10n, clock.resultSuffix);

    final scoreStyle = TextStyle(
      fontSize: 34,
      height: 1,
      fontWeight: FontWeight.w700,
      color: t.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final teamStyle = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: t.muted,
    );

    return AppCard(
      key: const ValueKey('live-scoreboard'),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            // Bij grote tekst zakt de meldingenknop onder de status.
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (inPlay)
                      _LiveBadge(label: status)
                    else
                      Text(
                        status.toUpperCase(),
                        key: const ValueKey('live-status'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: t.muted,
                        ),
                      ),
                    const SizedBox(width: 8),
                    // Pas vanaf twee: "1 kijkt mee" tegen de enige kijker is
                    // geen gezelschap.
                    if (inPlay && match.liveViewers >= 2)
                      Flexible(
                        child: Row(
                          key: const ValueKey('live-viewers'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              PhosphorIconsDuotone.eye,
                              size: 14,
                              color: t.muted,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                l10n.liveViewers(match.liveViewers),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: t.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                if (inPlay)
                  _FollowButton(
                    following: match.followingLive,
                    onTap: onToggleFollow,
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: t.lineSoft),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    event.homeTeam ?? l10n.liveHome,
                    key: const ValueKey('live-home-team'),
                    textAlign: TextAlign.right,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: teamStyle,
                  ),
                ),
                const SizedBox(width: 16),
                Text(
                  '${event.homeScore ?? 0}',
                  key: const ValueKey('live-home-score'),
                  style: scoreStyle,
                ),
                SizedBox(
                  width: 84,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (clock.hasStarted)
                        Text(
                          inPlay
                              ? clock.labelAt(now)
                              : "${clock.minuteAt(now)}'",
                          key: const ValueKey('live-clock'),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: inPlay && clock.running
                                ? StatusColors.emerald600
                                : t.inkSoft,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        )
                      else
                        Text(
                          '–',
                          style: TextStyle(fontSize: 20, color: t.muted),
                        ),
                      if (sub != null)
                        Text(
                          sub,
                          key: const ValueKey('live-period'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: t.muted),
                        ),
                    ],
                  ),
                ),
                Text(
                  '${event.awayScore ?? 0}',
                  key: const ValueKey('live-away-score'),
                  style: scoreStyle,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    event.awayTeam ?? l10n.liveAway,
                    key: const ValueKey('live-away-team'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: teamStyle,
                  ),
                ),
              ],
            ),
          ),
          if (suffix != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                suffix,
                key: const ValueKey('live-result-suffix'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: t.muted,
                ),
              ),
            ),
          if (event.sets.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final set in event.sets)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: t.raised,
                        borderRadius: BorderRadius.circular(
                          AssistjeTokens.radiusFull,
                        ),
                      ),
                      child: Text(
                        '${set.homePoints}-${set.awayPoints}',
                        style: TextStyle(
                          fontSize: 12,
                          color: t.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          for (final section in footer) ...[
            Divider(height: 1, color: t.lineSoft),
            section,
          ],
        ],
      ),
    );
  }

  Widget _next(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final clock = match.clock;
    final event = match.event;
    final inPlay = clock.inPlay;
    final weAreHome = event.weAreHome;
    final ours = teamName ?? l10n.liveMomentUs;
    final hasScore =
        inPlay ||
        clock.isEnded ||
        event.homeScore != null ||
        event.awayScore != null;
    final startsAt = event.startsAt;

    return MatchStickerCard(
      key: const ValueKey('live-scoreboard'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EventMatchField(
            homeTeam: event.homeTeam ?? (weAreHome ? ours : l10n.liveHome),
            awayTeam: event.awayTeam ?? (weAreHome ? l10n.liveAway : ours),
            ownSide: weAreHome ? 'home' : 'away',
            ownLogoUrl: logoUrl,
            ownLogoFills: logoFills,
            opponentLogo: event.opponentLogo,
            label: matchFieldLabel(l10n, event.competition),
            score: hasScore
                ? (event.homeScore ?? 0, event.awayScore ?? 0)
                : null,
            kickoff: startsAt == null
                ? '–'
                : DateFormat('HH:mm').format(startsAt.toLocal()),
            // Boven het bordje alleen de speeltijd: de lopende klok zegt al
            // dat het live is.
            above: inPlay
                ? clock.labelAt(now)
                : hasScore
                ? l10n.agendaB4Final
                : null,
            // Na verlenging zegt de stand alleen niet genoeg: een 3–2 in 120
            // minuten is een andere avond dan in 90.
            below: !inPlay && hasScore
                ? liveResultSuffixText(l10n, clock.resultSuffix)
                : null,
          ),
          if (inPlay)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  // Pas vanaf twee: "1 kijkt mee" tegen de enige kijker is
                  // geen gezelschap, dat is een spiegel.
                  if (match.liveViewers >= 2)
                    Row(
                      key: const ValueKey('live-viewers'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          PhosphorIconsDuotone.eye,
                          size: 15,
                          color: t.muted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          l10n.liveViewers(match.liveViewers),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: t.muted,
                          ),
                        ),
                      ],
                    )
                  else
                    const SizedBox.shrink(),
                  _NextFollowButton(
                    following: match.followingLive,
                    onTap: onToggleFollow,
                  ),
                ],
              ),
            ),
          if (event.sets.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final set in event.sets)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: t.raised,
                        borderRadius: BorderRadius.circular(
                          AssistjeTokens.radiusFull,
                        ),
                      ),
                      child: Text(
                        '${set.homePoints}-${set.awayPoints}',
                        style: TextStyle(
                          fontSize: 12,
                          color: t.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          for (final section in footer) ...[
            Divider(height: 1, color: t.lineSoft),
            section,
          ],
        ],
      ),
    );
  }
}

/// Volgen in de nieuwe stijl: een stickerknop in de kleine maat, primary als
/// de meldingen aan staan (met een vinkje), anders secondary.
class _NextFollowButton extends StatelessWidget {
  const _NextFollowButton({required this.following, required this.onTap});

  final bool following;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final fg = following
        ? t.primaryContrast
        : (dark ? t.ink : AssistjeDesign.ink);
    return Semantics(
      toggled: following,
      child: AppButtonBase(
        key: const ValueKey('live-follow'),
        label: l10n.liveFollowOff,
        icon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              following
                  ? PhosphorIconsFill.bellRinging
                  : PhosphorIconsDuotone.bell,
              size: 15,
              color: fg,
            ),
            if (following) ...[
              const SizedBox(width: 4),
              Icon(PhosphorIconsBold.check, size: 13, color: fg),
            ],
          ],
        ),
        background: following ? t.primary : t.surface,
        foreground: fg,
        horizontalPadding: 14,
        height: 36,
        onPressed: onTap,
      ),
    );
  }
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('live-badge'),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
            color: Colors.white,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: Colors.white,
          ),
        ),
      ],
    ),
  );
}

class _FollowButton extends StatelessWidget {
  const _FollowButton({required this.following, required this.onTap});

  final bool following;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final fg = following ? t.primaryContrast : t.inkSoft;
    return Semantics(
      button: true,
      toggled: following,
      child: GestureDetector(
        key: const ValueKey('live-follow'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // Tikvlak 44 pt hoog; de knop zelf blijft compact.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: following ? t.primary : t.surface,
                border: following ? null : Border.all(color: t.line),
                borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    following
                        ? PhosphorIconsFill.bellRinging
                        : PhosphorIconsDuotone.bell,
                    size: 15,
                    color: fg,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    following ? l10n.liveFollowOn : l10n.liveFollowOff,
                    key: const ValueKey('live-follow-label'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                  if (following) ...[
                    const SizedBox(width: 4),
                    Icon(PhosphorIconsBold.check, size: 13, color: fg),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
