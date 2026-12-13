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
    // 14 tussen de blokken in licht, 12 in donker.
    final gap = SizedBox(height: AssistjeDesign.of(context).dark ? 12 : 14);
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
/// Licht: een platte kaart (hij toont alleen) met vier tegels met inkrand:
/// wedstrijden en gelijk wit, gewonnen gras, verloren roze (nooit rood),
/// zoals de uitslagen op het bord Poule. Het cijfer in Archivo Black krimpt
/// als het niet past, het breekt nooit.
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
    return AppCard(
      key: const ValueKey('player-results'),
      lifted: false,
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              tile(
                'stat-matches',
                '${data.matchesPlayed}',
                l10n.playerDetailMatchesPlayed,
                Colors.white,
              ),
              const SizedBox(width: 8),
              tile(
                'stat-wins',
                '${data.wins}',
                l10n.playerDetailWins,
                AssistjeDesign.grass,
              ),
              const SizedBox(width: 8),
              tile(
                'stat-draws',
                '${data.draws}',
                l10n.playerDetailDraws,
                Colors.white,
              ),
              const SizedBox(width: 8),
              tile(
                'stat-losses',
                '${data.losses}',
                l10n.playerDetailLosses,
                AssistjeDesign.chosenAbsent,
              ),
            ],
          ),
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
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AssistjeDesign.of(context).dark) return _board(context);
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);
    Widget cell(String key, String value, String label, Color color) =>
        Expanded(
          child: Column(
            children: [
              Text(
                value,
                key: ValueKey(key),
                // Het cijfer in Archivo Black, het label in de smalle
                // hoofdletter.
                style: DesignType.wide(
                  fontSize: 22,
                  color: color,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
              Text(
                label.toUpperCase(),
                textAlign: TextAlign.center,
                style: DesignType.cond(
                  fontSize: 11,
                  color: t.muted,
                  height: 1.3,
                  letterSpacing: 11 * 0.06,
                ),
              ),
            ],
          ),
        );
    return AppCard(
      key: const ValueKey('player-results'),
      child: Column(
        children: [
          Row(
            children: [
              cell(
                'stat-matches',
                '${data.matchesPlayed}',
                l10n.playerDetailMatchesPlayed,
                t.ink,
              ),
              cell(
                'stat-wins',
                '${data.wins}',
                l10n.playerDetailWins,
                StatusColors.emerald600,
              ),
              cell(
                'stat-draws',
                '${data.draws}',
                l10n.playerDetailDraws,
                t.muted,
              ),
              cell(
                'stat-losses',
                '${data.losses}',
                l10n.playerDetailLosses,
                StatusColors.red600,
              ),
            ],
          ),
          if (data.matchesPlayed > 0) ...[
            const SizedBox(height: 8),
            Text(
              l10n.playerDetailWinPct(_number(data.winPct)),
              key: const ValueKey('stat-win-pct'),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: t.inkSoft,
              ),
            ),
          ],
        ],
      ),
    );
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
    final dark = AssistjeDesign.of(context).dark;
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
      // Licht: de kaartjes in de stickerkleuren (gras, zon, koraal) met
      // inkrand; donker de Tailwind-kleuren van altijd.
      if (hasCard('green', data.green))
        _StatRow(
          statKey: 'green',
          cardColor: dark ? StatusColors.emerald500 : AssistjeDesign.grass,
          label: l10n.playerDetailGreenCards,
          value: data.green,
        ),
      if (hasCard('yellow', data.yellow))
        _StatRow(
          statKey: 'yellow',
          cardColor: dark ? StatusColors.amber500 : AssistjeDesign.sun,
          label: l10n.playerDetailYellowCards,
          value: data.yellow,
        ),
      if (hasCard('red', data.red))
        _StatRow(
          statKey: 'red',
          cardColor: dark ? StatusColors.red500 : AssistjeDesign.badge,
          label: l10n.playerDetailRedCards,
          value: data.red,
        ),
    ];
    return AppCard(
      key: const ValueKey('player-stat-rows'),
      padding: EdgeInsets.zero,
      lifted: false,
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
    final dark = AssistjeDesign.of(context).dark;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: dark ? 16 : 14, vertical: 12),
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
                      : AppIcon(icon!, size: 18, color: t.primary))
                : Center(
                    child: Container(
                      key: ValueKey('stat-card-$statKey'),
                      width: dark ? 11 : 12,
                      height: dark ? 15 : 16,
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(dark ? 2 : 3),
                        border: dark
                            ? null
                            : Border.all(
                                color: AssistjeDesign.ink,
                                width: AssistjeDesign.stickerBorder,
                              ),
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: dark ? null : 15, color: t.ink),
            ),
          ),
          if (!dark) const SizedBox(width: 8),
          Text(
            '$value',
            key: ValueKey('stat-$statKey'),
            style: dark
                ? TextStyle(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: t.ink,
                  )
                : DesignType.wide(fontSize: 16, color: t.ink).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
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
    );
    final training = _Ring(
      statKey: 'attendance-training',
      pct: data.attendanceTrainingRate,
      label: l10n.playerDetailAttendanceTraining,
    );
    // Licht: twee gelijke kolommen, zodat grote tekst krimpt in plaats van
    // de rij te laten overlopen.
    final dark = AssistjeDesign.of(context).dark;
    return RosterSectionCard(
      key: const ValueKey('player-attendance'),
      title: l10n.playerDetailAttendanceTitle,
      children: [
        Padding(
          padding: EdgeInsets.all(dark ? 20 : 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: dark
                ? [match, training]
                : [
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
  const _Ring({required this.statKey, required this.pct, required this.label});

  final String statKey;
  final double pct;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final rounded = pct.clamp(0, 100).round();
    final edge = design.dark ? t.line : AssistjeDesign.ink;
    return Column(
      children: [
        SizedBox(
          width: 76,
          height: 76,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Een stickerring (inkrand binnen en buiten) in gras, geel of
              // perzik, net als de opkomstbalken bij Stats.
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: design.dark ? t.track : Colors.white,
                  border: Border.all(color: edge, width: 1.5),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(1.5),
                child: CircularProgressIndicator(
                  value: rounded / 100,
                  strokeWidth: 9,
                  strokeCap: StrokeCap.butt,
                  color: attendanceStickerColor(rounded),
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
              if (design.dark)
                Center(
                  child: Text(
                    '$rounded%',
                    key: ValueKey('stat-$statKey'),
                    style: DesignType.wide(fontSize: 15, color: t.ink),
                  ),
                )
              else
                // Het cijfer krimpt binnen de ring, het breekt nooit.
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
        if (design.dark)
          Text(
            label.toUpperCase(),
            style: DesignType.cond(
              fontSize: 11,
              color: t.muted,
              letterSpacing: 11 * 0.06,
            ),
          )
        else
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
    );
  }
}
