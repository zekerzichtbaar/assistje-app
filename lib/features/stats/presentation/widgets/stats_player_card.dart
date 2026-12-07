import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../application/sport_stats_profile.dart';
import '../../data/models/stats_models.dart';
import 'stats_ui.dart';

/// Een speler in de statistieken (`PlayerCard` in `TeamStats.tsx`): kop met
/// avatar, rugnummer, positie, titels en kaarten; aanwezigheidsbalken; en
/// alleen de tegels die de sport vult. Bij een gekozen sortering staat de
/// waarde daarvan rechts, met een medaille voor de top 3 (niet bij minuten
/// per wedstrijd).
class StatsPlayerCard extends StatelessWidget {
  const StatsPlayerCard({
    super.key,
    required this.row,
    required this.profile,
    required this.sort,
    required this.rank,
    required this.isMe,
    required this.onTap,
  });

  final StatsRow row;
  final SportStatsProfile profile;
  final StatsSort sort;

  /// Plek in de huidige sortering (1-based).
  final int rank;
  final bool isMe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final ranked = sort != StatsSort.overview && sort != StatsSort.name;
    final medal = statsSortPodium(sort) ? podiumMedal(rank) : null;

    final tiles = <(String, String, String)>[
      if (profile.tracksScorers) ...[
        ('goals', '${row.goals}', profile.goalsTerm ?? l10n.statsSortGoals),
        (
          'assists',
          '${row.assists}',
          profile.assistsTerm ?? l10n.statsSortAssists,
        ),
      ],
      if (profile.tracksPlayingTime)
        ('minutes', '${row.minutes}', l10n.statsTileMinutes(row.matchesPlayed))
      else
        ('matches', '${row.matchesPlayed}', l10n.statsTileMatches),
      if (profile.supportsFlagDuty)
        (
          'flag',
          '${row.flagMinutes}',
          row.flagShifts > 0
              ? l10n.statsTileFlagShifts(row.flagShifts)
              : l10n.statsTileFlag,
        ),
    ];

    return AppCard(
      key: ValueKey('stats-row-${row.playerId}'),
      onTap: onTap,
      color: isMe
          ? Color.alphaBlend(t.primary.withValues(alpha: 0.08), t.surface)
          : null,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppAvatar(
                name: row.name,
                imageUrl: row.avatarUrl,
                ring: isMe ? t.primary : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Header(row: row, isMe: isMe, medal: medal),
              ),
              if (row.recentForm.isNotEmpty && !ranked) ...[
                StatsFormDots(
                  key: ValueKey('stats-form-${row.playerId}'),
                  form: row.recentForm,
                ),
                const SizedBox(width: 8),
              ],
              _Cards(row: row, profile: profile),
              if (ranked) ...[
                const SizedBox(width: 8),
                Text(
                  _metricText(l10n, row, sort),
                  key: ValueKey('stats-metric-${row.playerId}'),
                  style: AssistjeDesign.isNextOf(context)
                      ? DesignType.wide(fontSize: 18, color: t.ink)
                      : TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: t.ink,
                        ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _AttendanceBar(
                  icon: PhosphorIconsDuotone.trophy,
                  glyph: GlyphName.trophy,
                  label: l10n.statsAttendanceMatch,
                  pct: row.attendanceMatchRate,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _AttendanceBar(
                  icon: PhosphorIconsDuotone.strategy,
                  glyph: GlyphName.tactics,
                  label: l10n.statsAttendanceTraining,
                  pct: row.attendanceTrainingRate,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < tiles.length; i++) ...[
                if (i > 0) Container(width: 1, height: 32, color: t.lineSoft),
                Expanded(
                  child: _KpiTile(
                    key: ValueKey('stats-tile-${tiles[i].$1}-${row.playerId}'),
                    value: tiles[i].$2,
                    label: tiles[i].$3,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  static String _metricText(
    AppLocalizations l10n,
    StatsRow row,
    StatsSort sort,
  ) {
    final value = statsMetric(row, sort) ?? 0;
    return switch (sort) {
      StatsSort.attendanceMatch ||
      StatsSort.attendanceTraining ||
      StatsSort.overview => l10n.statsValuePercent(value.round()),
      StatsSort.minutes ||
      StatsSort.flagMinutes => l10n.statsValueMinutes(value.round()),
      StatsSort.minutesPerMatch =>
        row.matchesPresent > 0
            ? l10n.statsValueMinutesPerMatch(
                row.minutesPerMatch,
                row.matchesPresent,
              )
            : l10n.statsValueNone,
      _ => '${value.round()}',
    };
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.row, required this.isMe, this.medal});

  final StatsRow row;
  final bool isMe;
  final String? medal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final next = AssistjeDesign.isNextOf(context);
    final chip = BoxDecoration(
      color: t.raised,
      borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
    );
    final label = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w500,
      color: t.inkSoft,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (medal != null) ...[
              Text(medal!, style: const TextStyle(fontSize: 16)),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                row.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: t.ink,
                ),
              ),
            ),
            if (row.shirtNumber != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: chip,
                child: Text(
                  '${row.shirtNumber}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: t.inkSoft,
                  ),
                ),
              ),
            ],
            if (isMe) ...[
              const SizedBox(width: 6),
              Container(
                key: const ValueKey('stats-me-badge'),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: t.primary,
                  borderRadius: BorderRadius.circular(
                    AssistjeTokens.radiusFull,
                  ),
                ),
                child: Text(
                  l10n.statsMe,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: t.primaryContrast,
                  ),
                ),
              ),
            ],
          ],
        ),
        if ((row.position ?? '').isNotEmpty || row.titles.isNotEmpty) ...[
          const SizedBox(height: 3),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if ((row.position ?? '').isNotEmpty)
                Text(
                  row.position!,
                  style: TextStyle(fontSize: 12, color: t.muted),
                ),
              for (final title in row.titles)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 1,
                  ),
                  decoration: chip,
                  child: next
                      ? Row(
                          key: ValueKey('stats-title-${title.key}'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TitleIcon(
                              titleKey: title.key,
                              emoji: title.icon,
                              size: 15,
                            ),
                            const SizedBox(width: 4),
                            Flexible(child: Text(title.label, style: label)),
                          ],
                        )
                      : Text(
                          '${title.icon} ${title.label}'.trim(),
                          style: label,
                        ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Gele/rode kaarten, alleen als de sport ze kent en er een is.
class _Cards extends StatelessWidget {
  const _Cards({required this.row, required this.profile});

  final StatsRow row;
  final SportStatsProfile profile;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    Widget card(Color color, int count, String label, Key key) => Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(
        key: key,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 14,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 3),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: t.inkSoft,
            ),
          ),
        ],
      ),
    );

    final yellow = profile.showsYellow && row.yellow > 0;
    final red = profile.showsRed && row.red > 0;
    if (!yellow && !red) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (yellow)
            card(
              StatusColors.amber400,
              row.yellow,
              l10n.statsYellowCards(row.yellow),
              ValueKey('stats-yellow-${row.playerId}'),
            ),
          if (yellow && red) const SizedBox(width: 8),
          if (red)
            card(
              StatusColors.red500,
              row.red,
              l10n.statsRedCards(row.red),
              ValueKey('stats-red-${row.playerId}'),
            ),
        ],
      ),
    );
  }
}

/// De recente vorm als stipjes (oud → nieuw): groen aanwezig, rood afwezig,
/// oranje kijken, grijs geen antwoord. Wedstrijden rond, trainingen een
/// afgerond vierkantje.
class StatsFormDots extends StatelessWidget {
  const StatsFormDots({super.key, required this.form});

  final List<StatsFormEntry> form;

  static const double size = 9;

  String _label(AppLocalizations l10n, String status) => switch (status) {
    'present' => l10n.eventDetailStatusPresent,
    'absent' => l10n.eventDetailStatusAbsent,
    'nonplay' => l10n.eventDetailStatusNonplay,
    _ => l10n.eventDetailStatusPending,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final summary = form.map((e) => _label(l10n, e.status)).join(', ');
    return Semantics(
      label: l10n.statsRecentForm(summary),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          for (final entry in form)
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: AttendanceStatusStyle.of(
                  context,
                  AttendanceTone.fromApi(entry.status),
                ).bar,
                borderRadius: BorderRadius.circular(
                  entry.type == 'training' ? 2 : size,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AttendanceBar extends StatelessWidget {
  const _AttendanceBar({
    required this.icon,
    required this.glyph,
    required this.label,
    required this.pct,
  });

  final IconData icon;

  /// De tekening in de nieuwe stijl (`TeamStats.tsx`: trophy en tactics).
  final GlyphName glyph;
  final String label;
  final double pct;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final clamped = pct.clamp(0, 100) / 100;
    if (AssistjeDesign.isNextOf(context)) {
      return _stickerBar(context, l10n, t, clamped.toDouble());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (AssistjeDesign.isNextOf(context))
              Glyph(glyph, size: 16)
            else
              AppIcon(icon, size: 14, color: t.muted),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: t.muted),
              ),
            ),
            Text(
              l10n.statsValuePercent(pct.round()),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: t.inkSoft,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
          child: LinearProgressIndicator(
            value: clamped.toDouble(),
            minHeight: 6,
            backgroundColor: t.track,
            color: attendanceColor(pct),
          ),
        ),
      ],
    );
  }
}

extension on _AttendanceBar {
  /// Nieuwe stijl: tekening, smalle hoofdletter en het percentage in
  /// Archivo, met een stickerbalk (witte baan met inkrand) gevuld in gras,
  /// geel of perzik.
  Widget _stickerBar(
    BuildContext context,
    AppLocalizations l10n,
    AssistjeTokens t,
    double fraction,
  ) {
    final design = AssistjeDesign.of(context);
    final edge = design.dark ? t.line : AssistjeDesign.ink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Glyph(glyph, size: 16),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DesignType.cond(
                  fontSize: 12,
                  color: t.inkSoft,
                  height: 1.2,
                  letterSpacing: 12 * 0.08,
                ),
              ),
            ),
            Text(
              l10n.statsValuePercent(pct.round()),
              style: DesignType.cond(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: t.ink,
                height: 1.2,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Container(
          height: 10,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: design.dark ? t.track : Colors.white,
            borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
            border: Border.all(color: edge, width: 1.5),
          ),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: fraction,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: attendanceStickerColor(pct),
                border: fraction > 0 && fraction < 1
                    ? Border(right: BorderSide(color: edge, width: 1.5))
                    : null,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({super.key, required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    if (AssistjeDesign.isNextOf(context)) {
      // Nieuwe stijl: het cijfer in Archivo Black, het label in de smalle
      // hoofdletter (zoals de dagkop van de agenda).
      return Column(
        children: [
          Text(
            value,
            maxLines: 1,
            style: DesignType.wide(
              fontSize: 20,
              color: t.ink,
              height: 1.15,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          const SizedBox(height: 2),
          Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DesignType.cond(
              fontSize: 11,
              color: t.muted,
              height: 1.2,
              letterSpacing: 11 * 0.06,
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: t.ink,
          ),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: t.muted),
        ),
      ],
    );
  }
}
