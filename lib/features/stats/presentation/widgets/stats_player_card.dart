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
/// Volgens het bord Stats: een `.stk`-sticker (jouw kaart zon-geel met een
/// witte, scheve "Jij"), avatar 46 met inkrand op een soortkleur, opkomstbalken
/// in de soortkleur en onder een stippellijn de grote cijfers.
class StatsPlayerCard extends StatelessWidget {
  const StatsPlayerCard({
    super.key,
    required this.row,
    required this.profile,
    required this.sort,
    required this.rank,
    required this.isMe,
    required this.onTap,
    this.positionLabel,
    this.onOpenTitle,
  });

  final StatsRow row;
  final SportStatsProfile profile;
  final StatsSort sort;

  /// Plek in de huidige sortering (1-based).
  final int rank;
  final bool isMe;
  final VoidCallback onTap;

  /// The position in words, as on the player page.
  final String? positionLabel;

  /// A tap on a title explains it instead of opening the player.
  final ValueChanged<StatsTitle>? onOpenTitle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final ranked = sort != StatsSort.overview && sort != StatsSort.name;
    // No medal for zero goals.
    final medal = statsSortPodium(sort) && (statsMetric(row, sort) ?? 0) > 0
        ? podiumMedal(rank)
        : null;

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

    return _light(context, ranked: ranked, medal: medal, tiles: tiles);
  }

  /// Bord stats: de `.stk`-sticker. Rechts in de kop blijft wat de app meer
  /// weet dan het bord (vorm, kaarten, de gesorteerde waarde).
  Widget _light(
    BuildContext context, {
    required bool ranked,
    required String? medal,
    required List<(String, String, String)> tiles,
  }) {
    final t = AssistjeTokens.onFill(context, isMe ? AssistjeDesign.sun : null);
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
                shirtNumber: row.shirtNumber,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Header(
                  row: row,
                  isMe: isMe,
                  medal: medal,
                  position: positionLabel ?? row.position ?? '',
                ),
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
                  style: DesignType.wide(fontSize: 18, color: t.ink),
                ),
              ],
            ],
          ),
          // De titels staan op een eigen regel onder de kop: hun tikvlak (44)
          // maakte de kop hoger dan de foto, waardoor naam en titels er
          // boven en onder uitstaken.
          if (row.titles.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: _Titles(titles: row.titles, onOpenTitle: onOpenTitle),
            )
          else
            const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _AttendanceBar(
                  label: l10n.statsAttendanceMatch,
                  pct: row.attendanceMatchRate,
                  training: false,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _AttendanceBar(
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
  const _Header({
    required this.row,
    required this.isMe,
    required this.position,
    this.medal,
  });

  final StatsRow row;
  final bool isMe;
  final String position;
  final String? medal;

  @override
  Widget build(BuildContext context) {
    return _light(context);
  }

  /// Bord stats: naam Figtree 800 17, het rugnummer als zwart pilletje, "Jij"
  /// wit en −3° scheef (het ene scheve ding van het scherm); daaronder "positie
  /// · titel" in 13.
  Widget _light(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final sub = TextStyle(fontSize: 13, color: t.inkSoft, height: 1.3);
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
                maxLines: fitLines(context),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: t.ink,
                  height: 1.2,
                ),
              ),
            ),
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
        if (position.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            position,
            maxLines: fitLines(context),
            overflow: TextOverflow.ellipsis,
            style: sub,
          ),
        ],
      ],
    );
  }
}

/// De titels van een speler ("On fire · IJzersterk"), elk met een tikvlak van
/// 44 dat de uitleg opent.
class _Titles extends StatelessWidget {
  const _Titles({required this.titles, this.onOpenTitle});

  final List<StatsTitle> titles;
  final ValueChanged<StatsTitle>? onOpenTitle;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final sub = TextStyle(fontSize: 13, color: t.inkSoft, height: 1.3);
    final last = titles.length - 1;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final (i, title) in titles.indexed)
          Semantics(
            button: onOpenTitle != null,
            child: TapArea(
              key: ValueKey('stats-title-${title.key}'),
              behavior: HitTestBehavior.opaque,
              onTap: onOpenTitle == null ? null : () => onOpenTitle!(title),
              // A full tap target: the row is 25 high by itself.
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TitleIcon(titleKey: title.key, emoji: title.icon, size: 14),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        i < last ? '${title.label} · ' : title.label,
                        style: sub,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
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
              border: Border.all(color: AssistjeDesign.ink, width: 1.2),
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
/// afgerond vierkantje. Stickertjes met inkrand in de soortkleuren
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

  /// De soortkleur van een stipje.
  static Color stickerFill(AttendanceTone tone) => switch (tone) {
    AttendanceTone.present => AssistjeDesign.grass,
    AttendanceTone.absent ||
    AttendanceTone.injury ||
    AttendanceTone.vacation => AssistjeDesign.chosenAbsent,
    AttendanceTone.watch => AssistjeDesign.ice,
    AttendanceTone.pending => Colors.white,
  };

  static Widget _dot(StatsFormEntry entry) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(
      color: stickerFill(AttendanceTone.fromApi(entry.status)),
      borderRadius: BorderRadius.circular(entry.type == 'training' ? 2 : 10),
      border: Border.all(color: AssistjeDesign.ink, width: 1.2),
    ),
  );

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
        children: [for (final entry in form) _dot(entry)],
      ),
    );
  }
}

/// What the dots at the top right of each card mean. Not for VoiceOver: there
/// the dots already read as words.
class StatsFormLegend extends StatelessWidget {
  const StatsFormLegend({super.key, required this.rows});

  final List<StatsRow> rows;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = TextStyle(
      fontSize: 12,
      height: 1.4,
      color: AssistjeTokens.of(context).muted,
    );
    final watching = rows.any(
      (row) => row.recentForm.any((entry) => entry.status == 'nonplay'),
    );
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            children: [
              for (final (status, label) in [
                ('present', l10n.statsFormPresent),
                ('absent', l10n.statsFormAbsent),
                if (watching) ('nonplay', l10n.statsFormNonplay),
                ('pending', l10n.statsFormPending),
              ])
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 5,
                  children: [
                    StatsFormDots._dot(StatsFormEntry(status: status)),
                    Text(label, style: style),
                  ],
                ),
            ],
          ),
          Text(l10n.statsFormShapes, style: style),
        ],
      ),
    );
  }
}

class _AttendanceBar extends StatelessWidget {
  const _AttendanceBar({
    required this.label,
    required this.pct,
    required this.training,
  });

  final String label;
  final double pct;

  /// Trainingen (lila) of wedstrijden (veldgroen, laag perzik).
  final bool training;

  /// Bord stats: label en percentage in de smalle hoofdletter van 12, daaronder
  /// een balk van 14 met inkrand in de soortkleur.
  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);

    final fraction = pct.clamp(0, 100) / 100;

    final cond = DesignType.cond(
      fontSize: 12,
      color: t.ink,
      height: 1.2,
      letterSpacing: 12 * 0.06,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Under each other when they don't fit: "TRAINING" broke before its
        // last letter with large text.
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                label.toUpperCase(),
                maxLines: fitLines(context),
                overflow: TextOverflow.ellipsis,
                style: cond,
              ),
              Text(
                l10n.statsValuePercent(pct.round()),
                style: cond.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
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
}

/// Bord stats: de cijfers onder de stippellijn. Eén cijfer staat zoals op het
/// bord: Archivo Black 28 met de smalle regel ernaast ("610 MINUTEN · 8
/// WEDSTRIJDEN"). Meer cijfers (doelpunten, assists, vlag) staan in gelijke
/// kolommen, het label eronder.
class _Figures extends StatelessWidget {
  const _Figures({required this.playerId, required this.tiles});

  final int playerId;

  /// (soort, waarde, label).
  final List<(String, String, String)> tiles;

  static TextStyle _number(AssistjeTokens t) => DesignType.wide(
    fontSize: 28,
    color: t.ink,
    height: 1,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  static TextStyle _label(AssistjeTokens t, double size) => DesignType.cond(
    fontSize: size,
    color: t.ink,
    height: 1.2,
    letterSpacing: size * 0.06,
  );

  Key _key(String kind) => ValueKey('stats-tile-$kind-$playerId');

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    if (tiles.length == 1) {
      final (kind, value, label) = tiles.single;
      return Row(
        key: _key(kind),
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(value, style: _number(t)),
          const SizedBox(width: 8),
          Flexible(child: Text(label.toUpperCase(), style: _label(t, 13))),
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
                  child: Text(value, maxLines: 1, style: _number(t)),
                ),
                const SizedBox(height: 4),
                // Shrinks rather than losing the unit.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label.toUpperCase(),
                    maxLines: 1,
                    style: _label(t, 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
