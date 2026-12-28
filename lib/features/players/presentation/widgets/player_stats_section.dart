import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../stats/presentation/widgets/stats_ui.dart';
import '../../../team/application/sport_info.dart';
import '../../../team/presentation/widgets/roster_ui.dart';
import '../../data/models/player_detail_models.dart';

/// Welke statistieken in beeld zijn.
enum StatsScope { season, career }

/// Persoonlijke statistieken met een wissel seizoen/carrière: wedstrijden
/// en uitslagen, de stat-rijen van de sport en de aanwezigheid.
class PlayerStatsSection extends StatefulWidget {
  const PlayerStatsSection({
    super.key,
    required this.stats,
    required this.sport,
    this.showTrainingPoints = false,
  });

  final PersonalStatsSet stats;
  final SportInfo sport;

  /// Feature `training_points` aan?
  final bool showTrainingPoints;

  @override
  State<PlayerStatsSection> createState() => _PlayerStatsSectionState();
}

class _PlayerStatsSectionState extends State<PlayerStatsSection> {
  StatsScope _scope = StatsScope.season;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final data = _scope == StatsScope.season
        ? widget.stats.season
        : widget.stats.career;
    // 14 tussen de blokken.
    const gap = SizedBox(height: 14);
    return Column(
      key: const ValueKey('player-stats'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTabPills<StatsScope>(
          key: const ValueKey('player-stats-scope'),
          fullWidth: true,
          tabs: [
            AppTabPill(
              value: StatsScope.season,
              label: l10n.playerDetailSeason,
            ),
            AppTabPill(
              value: StatsScope.career,
              label: l10n.playerDetailCareer,
            ),
          ],
          selected: _scope,
          onChanged: (scope) {
            unawaited(Haptics.selection());
            setState(() => _scope = scope);
          },
        ),
        gap,
        _ResultsCard(data: data),
        gap,
        _StatRows(
          data: data,
          sport: widget.sport,
          showTrainingPoints: widget.showTrainingPoints,
        ),
        gap,
        _AttendanceCard(data: data),
      ],
    );
  }
}

/// De bal van de sport (`field_variant`), waar het over scoren gaat.
IconData _scoreIcon(SportInfo sport) => switch (sport.fieldVariant) {
  'hockey' => PhosphorIconsDuotone.hockey,
  'volleyball' => PhosphorIconsDuotone.volleyball,
  'korfball' => PhosphorIconsDuotone.basketball,
  _ => PhosphorIconsDuotone.soccerBall,
};

String _number(num value) => NumberFormat('#,##0.#', 'nl').format(value);

/// Wedstrijden + gewonnen/gelijk/verloren.
///
/// Een platte kaart (hij toont alleen) met vier tegels met inkrand: wedstrijden
/// en gelijk wit, gewonnen gras, verloren roze (nooit rood), zoals de uitslagen
/// op het bord Poule. Het cijfer in Archivo Black krimpt als het niet past, het
/// breekt nooit.
class _ResultsCard extends StatelessWidget {
  const _ResultsCard({required this.data});

  final PersonalStats data;

  Widget _board(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);
    Widget tile(String key, String value, String label, Color fill) => Expanded(
      child: Container(
        key: ValueKey('$key-tile'),
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 7),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                key: ValueKey(key),
                maxLines: 1,
                style: DesignType.wide(
                  fontSize: 22,
                  color: AssistjeDesign.ink,
                  height: 1.1,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label.toUpperCase(),
                maxLines: 1,
                style: DesignType.cond(
                  fontSize: 11,
                  color: AssistjeDesign.ink,
                  height: 1.2,
                  letterSpacing: 11 * 0.06,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final tiles = [
      tile(
        'stat-matches',
        '${data.matchesPlayed}',
        l10n.playerDetailMatchesPlayed,
        Colors.white,
      ),
      tile(
        'stat-wins',
        '${data.wins}',
        l10n.playerDetailWins,
        AssistjeDesign.grass,
      ),
      tile('stat-draws', '${data.draws}', l10n.playerDetailDraws, Colors.white),
      tile(
        'stat-losses',
        '${data.losses}',
        l10n.playerDetailLosses,
        AssistjeDesign.chosenAbsent,
      ),
    ];
    return AppCard(
      key: const ValueKey('player-results'),
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          // Large text: two by two, so the labels keep their size.
          for (final (i, row)
              in (largeText(context) ? [tiles.take(2), tiles.skip(2)] : [tiles])
                  .indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              children: [
                for (final (j, tile) in row.indexed) ...[
                  if (j > 0) const SizedBox(width: 8),
                  tile,
                ],
              ],
            ),
          ],
          if (data.matchesPlayed > 0) ...[
            const SizedBox(height: 10),
            Text(
              l10n.playerDetailWinPct(_number(data.winPct)),
              key: const ValueKey('stat-win-pct'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: t.inkSoft,
              ),
            ),
            // Statistieken counts matches with playing time; this card
            // counts results. Say so, or the two seem to disagree.
            Text(
              l10n.playerDetailResultsHint,
              key: const ValueKey('stat-results-hint'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, height: 1.4, color: t.muted),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _board(context);
  }
}

/// De stat-lijst: scorers (als de sport ze bijhoudt), punten/aces/blocks
/// (sporten die ná afloop registreren), MOTM, trainingspunten en kaarten.
class _StatRows extends StatelessWidget {
  const _StatRows({
    required this.data,
    required this.sport,
    required this.showTrainingPoints,
  });

  final PersonalStats data;
  final SportInfo sport;
  final bool showTrainingPoints;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final cards = sport.cardTypes;
    // Bekende kaartsoorten van de sport bepalen de rijen; weet de app ze
    // niet, dan alleen kaarten die echt gegeven zijn.
    bool hasCard(String value, int count) =>
        cards == null ? count > 0 : cards.contains(value);
    final points = data.points;
    final trainingPoints = data.trainingPoints;
    // De getekende bal van de sport (`SPORT_GLYPH` op het web).
    final scoreGlyph = sportGlyph(sport.fieldVariant) ?? GlyphName.football;

    final rows = <Widget>[
      if (sport.tracksScorers) ...[
        _StatRow(
          statKey: 'goals',
          icon: _scoreIcon(sport),
          glyph: scoreGlyph,
          label: sport.term('goals') ?? l10n.playerDetailGoals,
          value: data.goals,
        ),
        _StatRow(
          statKey: 'assists',
          icon: PhosphorIconsDuotone.target,
          glyph: GlyphName.target,
          label: sport.term('assists') ?? l10n.playerDetailAssists,
          value: data.assists,
        ),
        _StatRow(
          statKey: 'clean-sheets',
          icon: PhosphorIconsDuotone.shieldCheck,
          glyph: GlyphName.shield,
          label: l10n.playerDetailCleanSheets,
          value: data.cleanSheets,
        ),
      ],
      if (points != null) ...[
        _StatRow(
          statKey: 'points',
          icon: _scoreIcon(sport),
          glyph: scoreGlyph,
          label: l10n.playerDetailPoints,
          value: points,
        ),
        _StatRow(
          statKey: 'aces',
          icon: PhosphorIconsDuotone.target,
          glyph: GlyphName.target,
          label: l10n.playerDetailAces,
          value: data.aces ?? 0,
        ),
        _StatRow(
          statKey: 'blocks',
          icon: PhosphorIconsDuotone.shieldCheck,
          glyph: GlyphName.shield,
          label: l10n.playerDetailBlocks,
          value: data.blocks ?? 0,
        ),
      ],
      _StatRow(
        statKey: 'motm',
        icon: PhosphorIconsDuotone.medal,
        glyph: GlyphName.medal,
        label: l10n.playerDetailMotm,
        value: data.motm,
      ),
      if (showTrainingPoints && trainingPoints != null)
        _StatRow(
          statKey: 'training-points',
          icon: PhosphorIconsDuotone.trophy,
          glyph: GlyphName.trophy,
          label: l10n.playerDetailTrainingPoints,
          value: trainingPoints,
        ),
      // De kaartjes in de stickerkleuren (gras, zon, koraal) met inkrand.
      if (hasCard('green', data.green))
        _StatRow(
          statKey: 'green',
          cardColor: AssistjeDesign.grass,
          label: l10n.playerDetailGreenCards,
          value: data.green,
        ),
      if (hasCard('yellow', data.yellow))
        _StatRow(
          statKey: 'yellow',
          cardColor: AssistjeDesign.sun,
          label: l10n.playerDetailYellowCards,
          value: data.yellow,
        ),
      if (hasCard('red', data.red))
        _StatRow(
          statKey: 'red',
          cardColor: AssistjeDesign.badge,
          label: l10n.playerDetailRedCards,
          value: data.red,
        ),
    ];
    return AppCard(
      key: const ValueKey('player-stat-rows'),
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const StickerDivider(),
            rows[i],
          ],
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.statKey,
    required this.label,
    required this.value,
    this.icon,
    this.glyph,
    this.cardColor,
  });

  final String statKey;
  final IconData? icon;

  /// De tekening (`PersonalStats.tsx`), 20 groot; wint van [icon].
  final GlyphName? glyph;
  final String label;
  final int value;

  /// Een kaart-rij: een gekleurd kaartje in plaats van een icoon.
  final Color? cardColor;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            child: cardColor == null
                ? (glyph != null
                      ? Glyph(
                          glyph!,
                          key: ValueKey('stat-glyph-$statKey'),
                          size: 20,
                        )
                      : AppIcon(icon!, size: 18, color: t.primaryText))
                : Center(
                    child: Container(
                      key: ValueKey('stat-card-$statKey'),
                      width: 12,
                      height: 16,
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(
                          color: AssistjeDesign.ink,
                          width: AssistjeDesign.stickerBorder,
                        ),
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: TextStyle(fontSize: 15, color: t.ink)),
          ),
          const SizedBox(width: 8),
          Text(
            '$value',
            key: ValueKey('stat-$statKey'),
            style: DesignType.wide(
              fontSize: 16,
              color: t.ink,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      ),
    );
  }
}

/// Aanwezigheid bij wedstrijden en trainingen, als ring.
class _AttendanceCard extends StatelessWidget {
  const _AttendanceCard({required this.data});

  final PersonalStats data;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final match = _Ring(
      statKey: 'attendance-match',
      pct: data.attendanceMatchRate,
      label: l10n.playerDetailAttendanceMatches,
      training: false,
    );
    final training = _Ring(
      statKey: 'attendance-training',
      pct: data.attendanceTrainingRate,
      label: l10n.playerDetailAttendanceTraining,
      training: true,
    );
    // Twee gelijke kolommen, zodat grote tekst krimpt in plaats van de rij te
    // laten overlopen.

    return RosterSectionCard(
      key: const ValueKey('player-attendance'),
      title: l10n.playerDetailAttendanceTitle,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Expanded(child: match),
              const SizedBox(width: 12),
              Expanded(child: training),
            ],
          ),
        ),
      ],
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({
    required this.statKey,
    required this.pct,
    required this.label,
    required this.training,
  });

  final String statKey;
  final double pct;
  final String label;

  /// Training is altijd lila; een wedstrijd veldgroen, onder de 60% perzik.
  /// Dezelfde kleuren als de opkomstbalken bij Stats (R9).
  final bool training;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);

    final rounded = pct.clamp(0, 100).round();
    const edge = AssistjeDesign.ink;
    return Column(
      children: [
        SizedBox(
          width: 76,
          height: 76,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Een stickerring (inkrand binnen en buiten) in de soortkleur,
              // net als de opkomstbalken bij Stats.
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: t.surface,
                  border: Border.all(color: edge, width: 1.5),
                ),
              ),
              // Ink at the end of the colour too, like on a bar: the same arc
              // underneath, 1.5 longer.
              if (rounded > 0 && rounded < 100)
                Padding(
                  padding: const EdgeInsets.all(1.5),
                  child: ExcludeSemantics(
                    child: CircularProgressIndicator(
                      value: rounded / 100 + 0.0075,
                      strokeWidth: 9,
                      strokeCap: StrokeCap.butt,
                      color: edge,
                      backgroundColor: Colors.transparent,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(1.5),
                child: CircularProgressIndicator(
                  value: rounded / 100,
                  strokeWidth: 9,
                  strokeCap: StrokeCap.butt,
                  color: attendanceKindColor(rounded, training: training),
                  backgroundColor: Colors.transparent,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(10.5),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: edge, width: 1.5),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$rounded%',
                    key: ValueKey('stat-$statKey'),
                    maxLines: 1,
                    style: DesignType.wide(fontSize: 15, color: t.ink),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label.toUpperCase(),
            maxLines: 1,
            style: DesignType.cond(
              fontSize: 11,
              color: t.ink,
              height: 1.2,
              letterSpacing: 11 * 0.06,
            ),
          ),
        ),
      ],
    );
  }
}
