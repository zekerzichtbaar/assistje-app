import 'dart:math' as math;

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
import '../../../event/presentation/widgets/light_team_mark.dart';
import '../../data/models/live_models.dart';
import 'live_ui.dart';

/// Het scorebord bovenaan (`LiveScoreboard` in `EventDetail.tsx`).
///
/// Licht (bord Wedstrijd, `ontwerp/Wedstrijd.dc.html`): het veld als eigen
/// sticker met het schuine bordje en de zwarte klok, daaronder een witte
/// kaart met meekijkers en volgen en de secties van [footer], gescheiden
/// door stippellijnen.
///
/// Donker: één stickerkaart met bovenin hetzelfde veld als de kaart in de
/// agenda (wie erop tikt, landt op wat hij net zag), daaronder meekijkers en
/// volgen, bij een set-scoremodel de setstanden en de secties van [footer].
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
  final VoidCallback? onToggleFollow;

  /// Extra secties onder de stand (klokbediening, "Gebeurtenis").
  final List<Widget> footer;

  /// Het eigen team op het veld: de naam als de wedstrijd geen ploegnamen
  /// heeft, en het clublogo in de ring.
  final String? teamName;
  final String? logoUrl;
  final bool logoFills;

  @override
  Widget build(BuildContext context) {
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
    final homeTeam = event.homeTeam ?? (weAreHome ? ours : l10n.liveHome);
    final awayTeam = event.awayTeam ?? (weAreHome ? l10n.liveAway : ours);
    final kickoff = startsAt == null
        ? '–'
        : DateFormat('HH:mm').format(startsAt.toLocal());
    final below = !inPlay && hasScore
        ? liveResultSuffixText(l10n, clock.resultSuffix)
        : null;

    if (!AssistjeDesign.of(context).dark) {
      final sections = [
        if (inPlay)
          _LightWatchRow(match: match, onToggleFollow: onToggleFollow),
        ...footer,
      ];
      return Column(
        key: const ValueKey('live-scoreboard'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LiveField(
            homeTeam: homeTeam,
            awayTeam: awayTeam,
            ownSide: weAreHome ? 'home' : 'away',
            ownLogoUrl: logoUrl,
            ownLogoFills: logoFills,
            opponentLogo: event.opponentLogo,
            label: matchFieldLabel(l10n, event.competition),
            score: hasScore
                ? (event.homeScore ?? 0, event.awayScore ?? 0)
                : null,
            kickoff: kickoff,
            // De klok loopt in minuten en seconden (het bord: `67:12`).
            clock: inPlay
                ? clock.mmssAt(now)
                : hasScore
                ? l10n.agendaB4Final
                : l10n.agendaB4Kickoff,
            below: below,
            sets: [
              for (final set in event.sets)
                '${set.homePoints}-${set.awayPoints}',
            ],
          ),
          if (sections.isNotEmpty) ...[
            const SizedBox(height: 14),
            AppCard(
              key: const ValueKey('live-panel'),
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < sections.length; i++) ...[
                    if (i > 0) const StickerDivider(),
                    sections[i],
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    }

    return MatchStickerCard(
      key: const ValueKey('live-scoreboard'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EventMatchField(
            homeTeam: homeTeam,
            awayTeam: awayTeam,
            ownSide: weAreHome ? 'home' : 'away',
            ownLogoUrl: logoUrl,
            ownLogoFills: logoFills,
            opponentLogo: event.opponentLogo,
            label: matchFieldLabel(l10n, event.competition),
            score: hasScore
                ? (event.homeScore ?? 0, event.awayScore ?? 0)
                : null,
            kickoff: kickoff,
            // Boven het bordje alleen de speeltijd: de lopende klok zegt al
            // dat het live is.
            above: inPlay
                ? clock.labelAt(now)
                : hasScore
                ? l10n.agendaB4Final
                : null,
            // Na verlenging zegt de stand alleen niet genoeg: een 3–2 in 120
            // minuten is een andere avond dan in 90.
            below: below,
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
                  if (onToggleFollow case final onTap?)
                    _FollowButton(following: match.followingLive, onTap: onTap),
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
          for (final section in footer) ...[const StickerDivider(), section],
        ],
      ),
    );
  }
}

/// Volgen: een stickerknop met een vinkje als de meldingen aan staan.
/// Licht (bord Wedstrijd): 44 hoog met de getekende bel, zon-geel als hij
/// aan staat ("jij"), anders wit. Donker: de kleine maat, primary als hij
/// aan staat, anders secondary.
class _FollowButton extends StatelessWidget {
  const _FollowButton({required this.following, required this.onTap});

  final bool following;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    if (!dark) {
      return Semantics(
        toggled: following,
        child: AppButtonBase(
          key: const ValueKey('live-follow'),
          label: l10n.liveFollowOff,
          icon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Glyph(GlyphName.bell, size: 20),
              if (following) ...[
                const SizedBox(width: 4),
                const Icon(
                  PhosphorIconsBold.check,
                  size: 13,
                  color: AssistjeDesign.ink,
                ),
              ],
            ],
          ),
          background: following ? AssistjeDesign.sun : t.surface,
          foreground: AssistjeDesign.ink,
          horizontalPadding: 14,
          onPressed: onTap,
        ),
      );
    }
    final fg = following ? t.primaryContrast : t.ink;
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

/// Het veld van het bord Wedstrijd (licht): een eigen sticker in
/// veldgroen met maaibanen, links en rechts de ploegen als rondje van 54,
/// in het midden het bordje (twee tegels van 54×64, die van ons zon-geel)
/// 2° scheef, en daaronder de klok: een zwart blokje met groene cijfers.
///
/// Het bordje is het ene scheve ding van het scherm (regel 5). Dezelfde
/// keys als [EventMatchField], zodat het scherm in beide modi hetzelfde
/// leest.
class LiveField extends StatelessWidget {
  const LiveField({
    super.key,
    required this.homeTeam,
    required this.awayTeam,
    required this.ownSide,
    required this.kickoff,
    required this.clock,
    this.score,
    this.label,
    this.below,
    this.ownLogoUrl,
    this.ownLogoFills = false,
    this.opponentLogo,
    this.sets = const [],
  });

  final String homeTeam;
  final String awayTeam;

  /// `home` of `away`: die kant is van ons (clubkleur, gele tegel).
  final String ownSide;

  /// De aftraptijd in de tegel zolang er geen stand is.
  final String kickoff;

  /// Wat er in het zwarte blokje staat: de speeltijd, "Eindstand" of
  /// "Aftrap".
  final String clock;
  final (int, int)? score;

  /// Alleen als het iets toevoegt (beker, oefen).
  final String? label;

  /// Onder de klok, bijvoorbeeld "na verlenging".
  final String? below;
  final String? ownLogoUrl;
  final bool ownLogoFills;
  final String? opponentLogo;

  /// Setstanden (`25-23`), bij een set-scoremodel.
  final List<String> sets;

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);
    final s = score;

    Widget tile(String text, Key key, {required bool own}) => TiltedTile(
      key: key,
      text: text,
      fill: own ? AssistjeDesign.sun : Colors.white,
      fontSize: 40,
      angle: 0,
      radius: 14,
      minWidth: 54,
      minHeight: 64,
    );

    final board = Transform.rotate(
      key: const ValueKey('match-field-board'),
      angle: -2 * math.pi / 180,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: s != null
            ? [
                tile(
                  '${s.$1}',
                  const ValueKey('match-field-home'),
                  own: ownSide == 'home',
                ),
                const SizedBox(width: 8),
                ExcludeSemantics(
                  child: Text(
                    '–',
                    style: DesignType.wide(
                      fontSize: 22,
                      color: AssistjeDesign.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                tile(
                  '${s.$2}',
                  const ValueKey('match-field-away'),
                  own: ownSide == 'away',
                ),
              ]
            : [
                TiltedTile(
                  key: const ValueKey('match-field-kickoff'),
                  text: kickoff,
                  fontSize: 30,
                  angle: 0,
                  radius: 14,
                  minWidth: 54,
                  minHeight: 64,
                ),
              ],
      ),
    );

    final center = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Container(
            key: const ValueKey('match-field-label'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: AssistjeDesign.ink,
                width: AssistjeDesign.stickerBorder,
              ),
            ),
            child: Text(
              label!.toUpperCase(),
              style: DesignType.cond(
                fontSize: 11,
                color: AssistjeDesign.ink,
                height: 1,
                letterSpacing: 0.66,
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        board,
        const SizedBox(height: 8),
        // De klok: zwart met groene cijfers (`.cond`, 14).
        Container(
          key: const ValueKey('live-clock'),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
          decoration: BoxDecoration(
            color: AssistjeDesign.ink,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            clock.toUpperCase(),
            key: const ValueKey('match-field-above'),
            style: DesignType.cond(
              fontSize: 14,
              color: AssistjeDesign.grass,
              letterSpacing: 0.84,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ),
        if (below != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              below!.toUpperCase(),
              key: const ValueKey('match-field-below'),
              textAlign: TextAlign.center,
              style: DesignType.cond(
                fontSize: 11,
                color: AssistjeDesign.ink,
                letterSpacing: 1.3,
              ),
            ),
          ),
      ],
    );

    Widget mark(String name, bool own) => LightTeamMark(
      name: name,
      own: own,
      logoUrl: own ? ownLogoUrl : opponentLogo,
      logoFills: own && ownLogoFills,
    );

    return Container(
      key: const ValueKey('match-field'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: design.field,
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
        boxShadow: design.shadow(StickerLift.card),
      ),
      // De rand óver het veld: eronder dekken de banen hem in de hoeken af.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: FieldMowPainter(stripe: design.fieldStripe),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(child: mark(homeTeam, ownSide == 'home')),
                    const SizedBox(width: 8),
                    center,
                    const SizedBox(width: 8),
                    Expanded(child: mark(awayTeam, ownSide == 'away')),
                  ],
                ),
                if (sets.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final set in sets)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AssistjeDesign.ink,
                              width: AssistjeDesign.stickerBorder,
                            ),
                          ),
                          child: Text(
                            set,
                            style:
                                DesignType.cond(
                                  fontSize: 12,
                                  color: AssistjeDesign.ink,
                                ).copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// De bovenste regel van de witte kaart onder het veld: "6 kijken mee" met
/// een oog in ijsblauw (kijken), en de meldingenknop.
class _LightWatchRow extends StatelessWidget {
  const _LightWatchRow({required this.match, required this.onToggleFollow});

  final LiveMatch match;
  final VoidCallback? onToggleFollow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
      // Wrap: bij grote tekst zakt de knop onder de meekijkers.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 8,
        children: [
          // Pas vanaf twee: "1 kijkt mee" tegen de enige kijker is geen
          // gezelschap, dat is een spiegel.
          if (match.liveViewers >= 2)
            Row(
              key: const ValueKey('live-viewers'),
              mainAxisSize: MainAxisSize.min,
              children: [
                const PhosphorIcon(
                  PhosphorIconsDuotone.eye,
                  size: 20,
                  color: AssistjeDesign.ink,
                  duotoneSecondaryColor: AssistjeDesign.ice,
                  duotoneSecondaryOpacity: 1,
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.liveViewers(match.liveViewers),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AssistjeDesign.ink,
                  ),
                ),
              ],
            )
          else
            const SizedBox.shrink(),
          if (onToggleFollow case final onTap?)
            _FollowButton(following: match.followingLive, onTap: onTap),
        ],
      ),
    );
  }
}
