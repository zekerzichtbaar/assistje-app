import 'package:flutter/material.dart';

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
///
/// In licht volgens het bord Stats: een `.stk`-sticker (jouw kaart zon-geel
/// met een witte, scheve "Jij"), avatar 46 met inkrand op een soortkleur,
/// opkomstbalken in de soortkleur en onder een stippellijn de grote cijfers.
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

    if (!AssistjeDesign.of(context).dark) {
      return _light(context, ranked: ranked, medal: medal, tiles: tiles);
    }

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
                  style: DesignType.wide(fontSize: 18, color: t.ink),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _AttendanceBar(
                  glyph: GlyphName.trophy,
                  label: l10n.statsAttendanceMatch,
                  pct: row.attendanceMatchRate,
                  training: false,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _AttendanceBar(
                  glyph: GlyphName.tactics,
                  label: l10n.statsAttendanceTraining,
                  pct: row.attendanceTrainingRate,
                  training: true,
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

  /// Licht (bord Stats): de `.stk`-sticker. Rechts in de kop blijft wat de
  /// app meer weet dan het bord (vorm, kaarten, de gesorteerde waarde).
  Widget _light(
    BuildContext context, {
    required bool ranked,
    required String? medal,
    required List<(String, String, String)> tiles,
  }) {
    final l10n = AppLocalizations.of(context);
    return AppCard(
      key: ValueKey('stats-row-${row.playerId}'),
      onTap: onTap,
      tint: isMe ? AssistjeDesign.sun : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppAvatar(
                key: ValueKey('stats-avatar-${row.playerId}'),
                name: row.name,
                imageUrl: row.avatarUrl,
                size: 46,
                ring: AssistjeDesign.ink,
                ringWidth: AssistjeDesign.stickerBorder,
                background: statsAvatarFill(rank),
                initialsStyle: DesignType.wide(
                  fontSize: 14,
                  color: AssistjeDesign.ink,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Header(row: row, isMe: isMe, medal: medal),
              ),
              if (row.recentForm.isNotEmpty && !ranked) ...[
                const SizedBox(width: 8),
                StatsFormDots(
                  key: ValueKey('stats-form-${row.playerId}'),
                  form: row.recentForm,
                ),
              ],
              _Cards(row: row, profile: profile),
              if (ranked) ...[
                const SizedBox(width: 8),
                Text(
                  _metricText(l10n, row, sort),
                  key: ValueKey('stats-metric-${row.playerId}'),
                  style: DesignType.wide(
                    fontSize: 18,
                    color: AssistjeDesign.ink,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _AttendanceBar(
                  glyph: GlyphName.trophy,
                  label: l10n.statsAttendanceMatch,
                  pct: row.attendanceMatchRate,
                  training: false,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _AttendanceBar(
                  glyph: GlyphName.tactics,
                  label: l10n.statsAttendanceTraining,
                  pct: row.attendanceTrainingRate,
                  training: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const StickerDivider(),
          const SizedBox(height: 10),
          _Figures(
            playerId: row.playerId,
            tiles: [
              for (final (kind, value, label) in tiles)
                (
                  kind,
                  value,
                  // Alleen: de lange regel van het bord ("minuten · 8
                  // wedstrijden"); naast elkaar de korte.
                  tiles.length == 1 && kind == 'minutes'
                      ? l10n.statsTileMinutesLong(row.matchesPlayed)
                      : label,
                ),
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
    if (!AssistjeDesign.of(context).dark) return _light(context);
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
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
                  child: Row(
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
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  /// Licht (bord Stats): naam Figtree 800 17, het rugnummer als zwart
  /// pilletje, "Jij" wit en −3° scheef (het ene scheve ding van het scherm);
  /// daaronder "positie · titel" in 13.
  Widget _light(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final sub = TextStyle(fontSize: 13, color: t.inkSoft, height: 1.3);
    final position = row.position ?? '';
    final details = <Widget>[
      if (position.isNotEmpty) Text(position, style: sub),
      for (final title in row.titles)
        Row(
          key: ValueKey('stats-title-${title.key}'),
          mainAxisSize: MainAxisSize.min,
          children: [
            TitleIcon(titleKey: title.key, emoji: title.icon, size: 14),
            const SizedBox(width: 3),
            Flexible(child: Text(title.label, style: sub)),
          ],
        ),
    ];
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
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AssistjeDesign.ink,
                  height: 1.2,
                ),
              ),
            ),
            if (row.shirtNumber != null) ...[
              const SizedBox(width: 6),
              Container(
                key: ValueKey('stats-shirt-${row.playerId}'),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AssistjeDesign.ink,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '#${row.shirtNumber}',
                  style: DesignType.cond(
                    fontSize: 11,
                    color: Colors.white,
                    height: 1.2,
                    letterSpacing: 11 * 0.06,
                  ),
                ),
              ),
            ],
            if (isMe) ...[
              const SizedBox(width: 6),
              YouTag(
                key: const ValueKey('stats-me-badge'),
                label: l10n.statsMe,
                fill: Colors.white,
                tilt: -3,
              ),
            ],
          ],
        ),
        if (details.isNotEmpty) ...[
          const SizedBox(height: 2),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (i, detail) in details.indexed) ...[
                if (i > 0) Text(' · ', style: sub),
                detail,
              ],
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
    final dark = AssistjeDesign.of(context).dark;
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
              border: dark
                  ? null
                  : Border.all(color: AssistjeDesign.ink, width: 1.2),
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
/// afgerond vierkantje. In licht stickertjes met inkrand in de soortkleuren
/// (veldgroen aanwezig, roze afwezig, ijs kijken, wit geen antwoord).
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

  /// De soortkleur van een stipje (licht).
  static Color stickerFill(AttendanceTone tone) => switch (tone) {
    AttendanceTone.present => AssistjeDesign.grass,
    AttendanceTone.absent ||
    AttendanceTone.injury ||
    AttendanceTone.vacation => AssistjeDesign.chosenAbsent,
    AttendanceTone.watch => AssistjeDesign.ice,
    AttendanceTone.pending => Colors.white,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final summary = form.map((e) => _label(l10n, e.status)).join(', ');
    final dot = dark ? size : 10.0;
    return Semantics(
      label: l10n.statsRecentForm(summary),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          for (final entry in form)
            Container(
              width: dot,
              height: dot,
              decoration: BoxDecoration(
                color: dark
                    ? AttendanceStatusStyle.of(
                        context,
                        AttendanceTone.fromApi(entry.status),
                      ).bar
                    : stickerFill(AttendanceTone.fromApi(entry.status)),
                borderRadius: BorderRadius.circular(
                  entry.type == 'training' ? 2 : dot,
                ),
                border: dark
                    ? null
                    : Border.all(color: AssistjeDesign.ink, width: 1.2),
              ),
            ),
        ],
      ),
    );
  }
}

class _AttendanceBar extends StatelessWidget {
  const _AttendanceBar({
    required this.glyph,
    required this.label,
    required this.pct,
    required this.training,
  });

  /// De tekening (`TeamStats.tsx`: trophy en tactics); alleen donker.
  final GlyphName glyph;
  final String label;
  final double pct;

  /// Trainingen (lila) of wedstrijden (veldgroen, laag perzik); licht.
  final bool training;

  /// Licht (bord Stats): label en percentage in de smalle hoofdletter van
  /// 12, daaronder een balk van 14 met inkrand in de soortkleur. Donker:
  /// tekening, smalle hoofdletter en het percentage in Archivo, met een
  /// stickerbalk gevuld in gras, geel of perzik.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final fraction = pct.clamp(0, 100) / 100;
    final design = AssistjeDesign.of(context);
    if (!design.dark) {
      final cond = DesignType.cond(
        fontSize: 12,
        color: AssistjeDesign.ink,
        height: 1.2,
        letterSpacing: 12 * 0.06,
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: cond,
                ),
              ),
              Text(
                l10n.statsValuePercent(pct.round()),
                style: cond.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          StickerBar(
            key: ValueKey('stats-bar-${training ? 'training' : 'match'}'),
            height: 14,
            parts: [(fraction, attendanceKindColor(pct, training: training))],
          ),
        ],
      );
    }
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
        StickerBar(
          height: 10,
          parts: [(fraction, attendanceStickerColor(pct))],
          edge: design.dark ? t.line : null,
          track: design.dark ? t.track : null,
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
    // Het cijfer in Archivo Black, het label in de smalle hoofdletter (zoals
    // de dagkop van de agenda).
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
}

/// Licht (bord Stats): de cijfers onder de stippellijn. Eén cijfer staat
/// zoals op het bord: Archivo Black 28 met de smalle regel ernaast ("610
/// MINUTEN · 8 WEDSTRIJDEN"). Meer cijfers (doelpunten, assists, vlag) staan
/// in gelijke kolommen, het label eronder.
class _Figures extends StatelessWidget {
  const _Figures({required this.playerId, required this.tiles});

  final int playerId;

  /// (soort, waarde, label).
  final List<(String, String, String)> tiles;

  static TextStyle get _number => DesignType.wide(
    fontSize: 28,
    color: AssistjeDesign.ink,
    height: 1,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  static TextStyle _label(double size) => DesignType.cond(
    fontSize: size,
    color: AssistjeDesign.ink,
    height: 1.2,
    letterSpacing: size * 0.06,
  );

  Key _key(String kind) => ValueKey('stats-tile-$kind-$playerId');

  @override
  Widget build(BuildContext context) {
    if (tiles.length == 1) {
      final (kind, value, label) = tiles.single;
      return Row(
        key: _key(kind),
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(value, style: _number),
          const SizedBox(width: 8),
          Flexible(child: Text(label.toUpperCase(), style: _label(13))),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, (kind, value, label)) in tiles.indexed) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(
            child: Column(
              key: _key(kind),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value, maxLines: 1, style: _number),
                ),
                const SizedBox(height: 4),
                Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _label(12),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Het vlak achter de initialen op het bord Stats: om en om lila en
/// ijsblauw, te beginnen bij plek [rank] 1 (de kleur zegt niets over de
/// speler).
Color statsAvatarFill(int rank) =>
    rank.isOdd ? AssistjeDesign.lilac : AssistjeDesign.ice;
