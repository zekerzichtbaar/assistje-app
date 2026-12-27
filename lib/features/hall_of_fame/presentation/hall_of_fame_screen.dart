import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../profile/application/profile_controller.dart';
import '../../stats/application/sport_stats_profile.dart';
import '../../stats/presentation/widgets/stats_ui.dart';
import '../application/hall_of_fame_controller.dart';
import '../data/models/hall_of_fame_models.dart';
import 'widgets/hall_of_fame_widgets.dart';
import 'widgets/hof_milestone_sheet.dart';

/// De tabs van de Ranking (`HallOfFame.tsx`).
enum HofTab { ranking, milestones, training }

/// De Ranking-tab (Hall of Fame): seizoenskiezer, en drie tabs —
/// Ranglijst (de ranglijsten die de sport kent), Mijlpalen (periodekiezer,
/// titels, erelijst, badges) en Trainen (trainingspunten, alleen als die aan
/// staan). Tikken op een speler opent de speler.
class HallOfFameScreen extends ConsumerStatefulWidget {
  const HallOfFameScreen({super.key});

  @override
  ConsumerState<HallOfFameScreen> createState() => _HallOfFameScreenState();
}

class _HallOfFameScreenState extends ConsumerState<HallOfFameScreen> {
  HofTab _tab = HofTab.ranking;

  HallOfFameController _controller(int teamId) =>
      ref.read(hallOfFameControllerProvider(teamId).notifier);

  Future<void> _refresh(int teamId) async {
    final error = await _controller(teamId).refresh();
    if (error != null && mounted) {
      showStatsError(
        context,
        AppLocalizations.of(context).hallOfFameLoadError,
        error,
      );
    }
  }

  Future<void> _afterSwitch(Future<Object?> request) async {
    final error = await request;
    if (error != null && mounted) {
      showStatsError(
        context,
        AppLocalizations.of(context).statsSwitchFailed,
        error,
      );
    }
  }

  void _openPlayer(int playerId) {
    unawaited(Haptics.light());
    unawaited(context.push(AppRoutes.player(playerId)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final membership = ref.watch(currentMembershipProvider);
    final teamId = membership?.team.id;
    // Jouw speler (uit je profiel), voor "Jij" op de ranglijsten. Zonder
    // profiel (nog laden, fout, toeschouwer) staat er gewoon niemand geel.
    final meId = teamId == null
        ? null
        : ref.watch(profileControllerProvider(teamId)).value?.player?.id;

    final List<Widget> content;
    if (membership == null || teamId == null) {
      content = const [];
    } else {
      final async = ref.watch(hallOfFameControllerProvider(teamId));
      final state = async.value;
      if (state != null) {
        content = _content(
          teamId,
          state,
          SportStatsProfile.fromSport(membership.sport),
          _scorerGlyph(membership.sport),
          meId,
        );
      } else if (async.hasError) {
        content = [
          SliverToBoxAdapter(
            child: StatsErrorState(
              key: const ValueKey('hof-error'),
              retryKey: const ValueKey('hof-retry'),
              title: l10n.hallOfFameLoadError,
              error: async.error,
              onRetry: () => _refresh(teamId),
            ),
          ),
        ];
      } else {
        content = const [
          SliverToBoxAdapter(child: StatsLoading(key: ValueKey('hof-loading'))),
        ];
      }
    }

    return Scaffold(
      key: const ValueKey('hof-screen'),
      body: AppRefresh(
        onRefresh: teamId == null ? () async {} : () => _refresh(teamId),
        // 18 aan de zijkant, zoals het bord Ranglijst.
        padding: EdgeInsets.fromLTRB(
          18,
          ShellInsets.top(context),
          18,
          ShellInsets.bottom(context),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: ScreenHeader(
                title: l10n.navHallOfFame,
                titleKey: const Key('placeholder-title'),
              ),
            ),
          ),
          ...content,
        ],
      ),
    );
  }

  /// De bal van de sport (`SPORT_GLYPH[field_variant]`), anders voetbal.
  static GlyphName _scorerGlyph(Map<String, dynamic> sport) {
    final variant = sport['field_variant'];
    return sportGlyph(variant is String ? variant : null) ?? GlyphName.football;
  }

  List<Widget> _content(
    int teamId,
    HallOfFameState state,
    SportStatsProfile profile,
    GlyphName scorerGlyph,
    int? meId,
  ) {
    final l10n = AppLocalizations.of(context);

    final hof = state.hallOfFame;
    final tabs = [
      HofTab.ranking,
      HofTab.milestones,
      if (hof.trainingPointsEnabled) HofTab.training,
    ];
    final tab = tabs.contains(_tab) ? _tab : HofTab.ranking;

    final List<Widget> body = switch (tab) {
      HofTab.ranking => _ranking(hof, profile, scorerGlyph, meId),
      HofTab.milestones => _milestones(teamId, state, profile),
      HofTab.training => [
        HofPodium(
          key: const ValueKey('hof-training-points'),
          title: l10n.hallOfFameTrainingPoints,
          icon: PhosphorIconsDuotone.trophy,
          glyph: GlyphName.trophy,
          rows: hof.topTrainingPoints,
          valueOf: (r) => r.points,
          unit: l10n.hallOfFameTrainingPointsUnit,
          emptyHint: l10n.hallOfFameEmptyTraining,
          onOpenPlayer: _openPlayer,
          meId: meId,
        ),
      ],
    };

    return [
      if (hof.seasons.length > 1)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SeasonPickerButton(
              keyPrefix: 'hof',
              seasons: hof.seasons,
              selectedId: hof.seasonId,
              onSelected: (id) =>
                  _afterSwitch(_controller(teamId).selectSeason(id)),
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 20 - LateProgress.height),
          child: AppTabPills<HofTab>(
            key: const ValueKey('hof-tabs'),
            fullWidth: true,
            darkTrack: true,
            selected: tab,
            onChanged: (next) {
              unawaited(Haptics.selection());
              setState(() => _tab = next);
            },
            tabs: [
              for (final option in tabs)
                AppTabPill(
                  value: option,
                  label: switch (option) {
                    HofTab.ranking => l10n.hallOfFameTabRanking,
                    HofTab.milestones => l10n.hallOfFameTabMilestones,
                    HofTab.training => l10n.hallOfFameTabTraining,
                  },
                ),
            ],
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: LateProgress(
          key: const ValueKey('hof-switching'),
          active: state.switching,
        ),
      ),
      SliverList.separated(
        itemCount: body.length,
        itemBuilder: (context, index) => body[index],
        // Elke ranglijst is een eigen kaart, net als de mijlpalen.
        separatorBuilder: (context, index) => hofGap,
      ),
    ];
  }

  /// De ranglijsten die de sport kan vullen; `null` in de API = niet tonen.
  List<Widget> _ranking(
    HallOfFame hof,
    SportStatsProfile profile,
    GlyphName scorerGlyph,
    int? meId,
  ) {
    final l10n = AppLocalizations.of(context);
    final postMatch = hof.postMatchLeaderboards;
    final scorers = hof.topScorers;
    final assisters = hof.topAssisters;
    final flaggers = hof.topFlaggers;
    return [
      if (scorers != null)
        HofPodium(
          key: const ValueKey('hof-top-scorers'),
          title: l10n.hallOfFameTopScorers,
          icon: PhosphorIconsDuotone.soccerBall,
          glyph: scorerGlyph,
          rows: scorers,
          valueOf: (r) => r.goals,
          unit: hofTerm(profile.goalsTerm, l10n.statsSortGoals),
          onOpenPlayer: _openPlayer,
          meId: meId,
        ),
      if (assisters != null)
        HofPodium(
          key: const ValueKey('hof-top-assisters'),
          title: l10n.hallOfFameTopOf(
            hofTerm(profile.assistsTerm, l10n.statsSortAssists),
          ),
          icon: PhosphorIconsDuotone.target,
          glyph: GlyphName.target,
          rows: assisters,
          valueOf: (r) => r.assists,
          unit: hofTerm(profile.assistsTerm, l10n.statsSortAssists),
          onOpenPlayer: _openPlayer,
          meId: meId,
        ),
      if (postMatch != null) ...[
        HofPodium(
          key: const ValueKey('hof-points'),
          title: l10n.hallOfFamePoints,
          icon: PhosphorIconsDuotone.volleyball,
          glyph: GlyphName.volleyball,
          rows: postMatch.points,
          valueOf: (r) => r.points,
          unit: l10n.hallOfFamePointsUnit,
          onOpenPlayer: _openPlayer,
          meId: meId,
        ),
        HofPodium(
          key: const ValueKey('hof-aces'),
          title: l10n.hallOfFameAces,
          icon: PhosphorIconsDuotone.target,
          glyph: GlyphName.target,
          rows: postMatch.aces,
          valueOf: (r) => r.aces,
          unit: l10n.hallOfFameAcesUnit,
          onOpenPlayer: _openPlayer,
          meId: meId,
        ),
        HofPodium(
          key: const ValueKey('hof-blocks'),
          title: l10n.hallOfFameBlocks,
          icon: PhosphorIconsDuotone.wall,
          glyph: GlyphName.shield,
          rows: postMatch.blocks,
          valueOf: (r) => r.blocks,
          unit: l10n.hallOfFameBlocksUnit,
          onOpenPlayer: _openPlayer,
          meId: meId,
        ),
      ],
      if (flaggers != null)
        HofPodium(
          key: const ValueKey('hof-top-flaggers'),
          title: l10n.hallOfFameFlaggers,
          icon: PhosphorIconsDuotone.flag,
          glyph: GlyphName.flag,
          rows: flaggers,
          // Minutes first: the server sorts by them.
          valueOf: (r) => r.minutes,
          subvalueOf: (r) => l10n.hallOfFameFlagShifts(r.shifts),
          unit: l10n.hallOfFameFlagUnit,
          emptyHint: l10n.hallOfFameEmptyFlag,
          onOpenPlayer: _openPlayer,
          meId: meId,
        ),
      HofPodium(
        key: const ValueKey('hof-top-motm'),
        title: l10n.hallOfFameMotm,
        icon: PhosphorIconsDuotone.medal,
        glyph: GlyphName.medal,
        rows: hof.topMotm,
        valueOf: (r) => r.wins,
        unit: l10n.hallOfFameTimesUnit,
        emptyHint: l10n.hallOfFameEmptyMotm,
        onOpenPlayer: _openPlayer,
        meId: meId,
      ),
    ];
  }

  List<Widget> _milestones(
    int teamId,
    HallOfFameState state,
    SportStatsProfile profile,
  ) {
    final l10n = AppLocalizations.of(context);
    final hof = state.hallOfFame;
    final period = hof.period;
    final seasonTitles = [
      for (final title in hof.titles)
        if (title.group != 'now') title,
    ];
    final nowTitles = [
      for (final title in hof.titles)
        if (title.group == 'now') title,
    ];

    return [
      if (hof.periods.isNotEmpty)
        AppOptionPicker<int?>(
          key: const ValueKey('hof-period-picker'),
          icon: PhosphorIconsDuotone.flagCheckered,
          buttonLabel: l10n.hallOfFamePeriodButton(
            period == null
                ? l10n.hallOfFameWholeSeason
                : (period.isClosed
                      ? l10n.hallOfFamePeriodClosed(period.name)
                      : period.name),
          ),
          sheetTitle: l10n.hallOfFamePeriodPickerTitle,
          selected: period?.id,
          onSelected: (id) => _selectPeriod(teamId, id),
          options: [
            AppPickerOption(
              value: null,
              label: l10n.hallOfFameWholeSeason,
              key: const ValueKey('hof-period-all'),
            ),
            for (final p in hof.periods)
              AppPickerOption(
                value: p.id,
                label: p.isClosed
                    ? l10n.hallOfFamePeriodClosed(p.name)
                    : p.name,
                key: ValueKey('hof-period-${p.id}'),
              ),
          ],
        ),
      if (seasonTitles.isNotEmpty)
        HofTitlesCard(
          key: const ValueKey('hof-titles'),
          heading: period == null
              ? l10n.hallOfFameTitles
              : l10n.hallOfFameTitlesPeriod(period.name),
          icon: PhosphorIconsDuotone.trophy,
          glyph: GlyphName.trophy,
          iconColor: StatusColors.amber500,
          titles: seasonTitles,
          onOpenTitle: (title) => _openTitle(title, profile, period != null),
        ),
      // Rollende vensters horen bij geen periode: alleen in de
      // seizoensweergave (zoals de PWA).
      if (period == null && nowTitles.isNotEmpty)
        HofTitlesCard(
          key: const ValueKey('hof-titles-now'),
          heading: l10n.hallOfFameTitlesNow,
          icon: PhosphorIconsDuotone.fire,
          glyph: GlyphName.fire,
          iconColor: StatusColors.orange500,
          titles: nowTitles,
          onOpenTitle: (title) => _openTitle(title, profile, false),
        ),
      if (period == null && hof.periodAwards.isNotEmpty)
        HofAwardsCard(
          groups: hof.periodAwards,
          captions: _awardCaptions(hof),
          onOpenAward: (award) =>
              _openAward(award, profile, _awardCaptions(hof)),
        ),
      HofBadgesCard(
        players: hof.playersWithBadges,
        emptyText: period == null
            ? l10n.hallOfFameBadgesEmptySeason
            : l10n.hallOfFameBadgesEmptyPeriod(period.name),
        onOpenBadge: (badge) => _openMilestone(
          badge.key,
          badge.icon,
          badge.label,
          badge.holders,
          profile,
          inPeriod: period != null,
        ),
      ),
    ];
  }

  void _openMilestone(
    String key,
    String icon,
    String label,
    List<HofSheetHolder>? holders,
    SportStatsProfile profile, {
    required bool inPeriod,
    int minimum = 1,
  }) {
    final l10n = AppLocalizations.of(context);
    final explanation = hofExplanation(
      l10n,
      key,
      profile: profile,
      inPeriod: inPeriod,
    );
    unawaited(
      showHofMilestoneSheet(
        context,
        titleKey: key,
        icon: icon,
        label: label,
        explanation: explanation != null && minimum > 1
            ? '$explanation ${l10n.hofExplainMinimum(minimum)}'
            : explanation,
        holders: holders,
        onOpenPlayer: _openPlayer,
      ),
    );
  }

  void _openTitle(HofTitle title, SportStatsProfile profile, bool inPeriod) {
    _openMilestone(
      title.key,
      title.icon,
      title.label,
      hofTitleHolders(title),
      profile,
      inPeriod: inPeriod,
      minimum: title.minimum,
    );
  }

  /// The API gives a frozen award a bare number; the title with the same key
  /// knows what it counts.
  static Map<String, String> _awardCaptions(HallOfFame hof) => {
    for (final title in hof.titles) title.key: ?title.caption,
  };

  void _openAward(
    PeriodAwardWinner award,
    SportStatsProfile profile,
    Map<String, String> captions,
  ) => _openMilestone(
    award.titleKey,
    award.icon,
    award.label,
    // A winner that no longer exists: only the explanation, not "nobody yet".
    award.name.isEmpty
        ? null
        : [
            (
              person: HofPerson(
                playerId: award.playerId,
                name: award.name,
                avatarUrl: award.avatarUrl,
              ),
              value: hofAwardValue(award, captions),
            ),
          ],
    profile,
    inPeriod: true,
  );

  void _selectPeriod(int teamId, int? periodId) {
    unawaited(Haptics.selection());
    unawaited(_afterSwitch(_controller(teamId).selectPeriod(periodId)));
  }
}
