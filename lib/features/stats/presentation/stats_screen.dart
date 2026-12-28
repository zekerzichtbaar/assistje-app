import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../hall_of_fame/data/models/hall_of_fame_models.dart';
import '../../hall_of_fame/presentation/widgets/hof_milestone_sheet.dart';
import '../../team/application/sport_info.dart';
import '../application/sport_stats_profile.dart';
import '../application/stats_controller.dart';
import '../application/stats_csv_sharer.dart';
import '../data/stats_repository.dart';
import 'widgets/stats_player_card.dart';
import 'widgets/stats_ui.dart';

/// De Statistieken-tab (`Trainer/TeamStats` in de PWA): venster (seizoen /
/// laatste 10 / laatste 5), seizoenskiezer, sorteren en één kaart per speler
/// met de kolommen die de sport van het team bijhoudt. Je eigen rij is
/// gemarkeerd; tikken opent de speler. "Exporteer" downloadt dezelfde CSV als
/// de PWA (`/stats/export`, voor elk teamlid) en geeft hem aan het deelmenu.
///
/// Volgens het bord Stats: de titel via [ScreenHeader] met de export als
/// icoonknop, de kiezers als een rij witte filterknoppen en de spelers als
/// stickers, 18 van de kant en 14 ertussen.
class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  StatsSort _sort = StatsSort.overview;
  bool _exporting = false;
  final _exportKey = GlobalKey();

  StatsController _controller(int teamId) =>
      ref.read(statsControllerProvider(teamId).notifier);

  Future<void> _refresh(int teamId) async {
    final error = await _controller(teamId).refresh();
    if (error != null && mounted) {
      showStatsError(
        context,
        AppLocalizations.of(context).statsLoadError,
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

  /// Downloadt de CSV voor het getoonde venster/seizoen en opent het
  /// deelmenu met `stats-JJJJ-MM-DD.csv`.
  Future<void> _export(int teamId, StatsState state) async {
    if (_exporting) return;
    final l10n = AppLocalizations.of(context);
    final sharer = ref.read(statsCsvSharerProvider);
    unawaited(Haptics.light());
    setState(() => _exporting = true);
    try {
      final export = await ref
          .read(statsRepositoryProvider)
          .exportCsv(
            teamId,
            window: state.window,
            seasonId: state.selectedSeasonId,
            periodId: state.periodId,
          );
      if (!mounted) return;
      await sharer.share(
        export.bytes,
        export.filename,
        origin: _exportOrigin(),
      );
    } on Object catch (error) {
      if (mounted) showStatsError(context, l10n.statsExportFailed, error);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  /// Wat de periodekiezer nu toont.
  String _scopeLabel(AppLocalizations l10n, StatsState state) {
    final periodId = state.periodId;
    if (periodId != null) {
      for (final p in state.stats.periods) {
        if (p.id == periodId) {
          return p.isClosed ? l10n.statsPeriodClosed(p.name) : p.name;
        }
      }
    }
    return switch (state.window) {
      StatsWindow.season => l10n.statsScopeWholeSeason,
      StatsWindow.last10 => l10n.statsScopeLast10,
      StatsWindow.last5 => l10n.statsScopeLast5,
      StatsWindow.half1 => l10n.statsScopeHalf1,
      StatsWindow.half2 => l10n.statsScopeHalf2,
    };
  }

  Rect? _exportOrigin() {
    final box = _exportKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);

    final membership = ref.watch(currentMembershipProvider);
    final teamId = membership?.team.id;

    final List<Widget> content;
    Widget? exportButton;
    if (membership == null || teamId == null) {
      content = const [];
    } else {
      final async = ref.watch(statsControllerProvider(teamId));
      final state = async.value;
      if (state != null) {
        final profile = SportStatsProfile.fromSport(membership.sport);
        final sorts = availableSorts(
          profile,
          trainingPoints: membership.hasFeature('training_points'),
        );
        content = [
          SliverReveal(
            sliver: SliverMainAxisGroup(
              slivers: _content(
                teamId,
                state,
                profile,
                sorts,
                SportInfo.of(membership),
              ),
            ),
          ),
        ];
        exportButton = KeyedSubtree(
          key: _exportKey,
          child: StickerIconButton(
            tapKey: const ValueKey('stats-export'),
            label: l10n.statsExport,
            icon: _exporting
                ? AppSpinner(size: 18, color: t.ink)
                : Icon(
                    PhosphorIconsBold.downloadSimple,
                    size: 20,
                    color: t.ink,
                  ),
            onTap: _exporting ? null : () => _export(teamId, state),
          ),
        );
      } else if (async.hasError) {
        content = [
          SliverToBoxAdapter(
            child: StatsErrorState(
              key: const ValueKey('stats-error'),
              retryKey: const ValueKey('stats-retry'),
              title: l10n.statsLoadError,
              error: async.error,
              onRetry: () => _refresh(teamId),
            ),
          ),
        ];
      } else {
        content = const [
          SliverToBoxAdapter(
            child: StatsLoading(key: ValueKey('stats-loading')),
          ),
        ];
      }
    }

    return Scaffold(
      key: const ValueKey('stats-screen'),
      body: AppRefresh(
        onRefresh: teamId == null ? () async {} : () => _refresh(teamId),
        // 18 aan de zijkant, zoals het bord Stats.
        padding: EdgeInsets.fromLTRB(
          18,
          ShellInsets.top(context),
          18,
          ShellInsets.bottom(context),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ScreenHeader(
                title: l10n.navStats,
                titleKey: const Key('placeholder-title'),
                actions: [?exportButton],
              ),
            ),
          ),
          ...content,
        ],
      ),
    );
  }

  List<Widget> _content(
    int teamId,
    StatsState state,
    SportStatsProfile profile,
    List<StatsSort> sorts,
    SportInfo sport,
  ) {
    final l10n = AppLocalizations.of(context);

    final stats = state.stats;
    final sort = sorts.contains(_sort) ? _sort : StatsSort.overview;
    final rows = sortStatsRows(stats.rows, sort);

    final seasonPicker = stats.seasons.length > 1
        ? SeasonPickerButton(
            seasons: stats.seasons,
            selectedId: stats.seasonId,
            compact: true,
            onSelected: (id) =>
                _afterSwitch(_controller(teamId).selectSeason(id)),
          )
        : null;
    final scopeLabel = _scopeLabel(l10n, state);
    // Eén periodekiezer, net als bij Ranking: het seizoen of een
    // badge-periode, en daaronder de vorm (laatste 10/5 wedstrijden).
    final scopePicker = AppOptionPicker<StatsScope>(
      key: const ValueKey('stats-window'),
      icon: PhosphorIconsDuotone.flagCheckered,
      buttonLabel: l10n.statsScopeButton(scopeLabel),
      chipLabel: scopeLabel,
      sheetTitle: l10n.statsScopePickerTitle,
      selected: state.scope,
      onSelected: (scope) =>
          unawaited(_afterSwitch(_controller(teamId).selectScope(scope))),
      options: [
        AppPickerOption(
          value: StatsScope.season,
          label: l10n.statsScopeWholeSeason,
          section: l10n.statsScopeSectionSeason,
          key: const ValueKey('stats-scope-season'),
        ),
        // Vóór en na de winterstop; de tweede pas als die begonnen is.
        for (final half in stats.halves)
          if (half.started && (half.key == 'half1' || half.key == 'half2'))
            AppPickerOption(
              value: StatsScope.window(StatsWindow.parse(half.key)),
              label: half.key == 'half1'
                  ? l10n.statsScopeHalf1
                  : l10n.statsScopeHalf2,
              section: l10n.statsScopeSectionSeason,
              key: ValueKey('stats-scope-${half.key}'),
            ),
        for (final p in stats.periods)
          AppPickerOption(
            value: StatsScope.period(p.id),
            label: p.isClosed ? l10n.statsPeriodClosed(p.name) : p.name,
            section: l10n.statsScopeSectionSeason,
            key: ValueKey('stats-scope-period-${p.id}'),
          ),
        AppPickerOption(
          value: const StatsScope.window(StatsWindow.last10),
          label: l10n.statsScopeLast10,
          section: l10n.statsScopeSectionForm,
          key: const ValueKey('stats-scope-10'),
        ),
        AppPickerOption(
          value: const StatsScope.window(StatsWindow.last5),
          label: l10n.statsScopeLast5,
          section: l10n.statsScopeSectionForm,
          key: const ValueKey('stats-scope-5'),
        ),
      ],
    );
    // "Sorteren: Overzicht" op de knop zelf: alleen "Overzicht" zegt niet
    // dat je hier de volgorde kiest.
    final sortButton = l10n.statsSortButton(_sortLabel(l10n, profile, sort));
    final sortPicker = AppOptionPicker<StatsSort>(
      key: const ValueKey('stats-sort-picker'),
      icon: PhosphorIconsDuotone.sortDescending,
      buttonLabel: sortButton,
      chipLabel: sortButton,
      sheetTitle: l10n.statsSortPickerTitle,
      selected: sort,
      onSelected: (option) {
        unawaited(Haptics.selection());
        setState(() => _sort = option);
      },
      options: [
        for (final option in sorts)
          AppPickerOption(
            value: option,
            label: _sortLabel(l10n, profile, option),
            key: ValueKey('stats-sort-${option.name}'),
          ),
      ],
    );

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12 - LateProgress.height),
          child: Wrap(
            key: const ValueKey('stats-filters'),
            spacing: 8,
            runSpacing: 4,
            children: [?seasonPicker, scopePicker, sortPicker],
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: LateProgress(
          key: const ValueKey('stats-switching'),
          active: state.switching,
        ),
      ),
      if (rows.isEmpty)
        SliverToBoxAdapter(
          child: EmptyState(
            presenter: Presenter.daanPlayer,
            key: const ValueKey('stats-empty'),
            icon: PhosphorIconsDuotone.chartBar,
            title: l10n.statsEmptyTitle,
            description: l10n.statsEmptyDescription,
          ),
        )
      else ...[
        if (sort == StatsSort.overview &&
            rows.any((row) => row.recentForm.isNotEmpty))
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: StatsFormLegend(
                key: const ValueKey('stats-form-legend'),
                rows: rows,
              ),
            ),
          ),
        SliverList.builder(
          itemCount: rows.length,
          itemBuilder: (context, index) {
            final row = rows[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: StatsPlayerCard(
                row: row,
                profile: profile,
                sort: sort,
                rank: index + 1,
                isMe: row.playerId == stats.myPlayerId,
                positionLabel: sport.positionLabel(row.position),
                onTap: () {
                  unawaited(Haptics.light());
                  _openPlayer(row.playerId);
                },
                onOpenTitle: (title) => unawaited(
                  openMilestoneOf(
                    context,
                    ref,
                    teamId: teamId,
                    // The titles on a card always count the whole season.
                    seasonId: stats.seasonId,
                    profile: profile,
                    titleKey: title.key,
                    icon: title.icon,
                    label: title.label,
                    holder: HofPerson(
                      playerId: row.playerId,
                      name: row.name,
                      avatarUrl: row.avatarUrl,
                    ),
                    onOpenPlayer: _openPlayer,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    ];
  }

  void _openPlayer(int playerId) =>
      unawaited(context.push(AppRoutes.player(playerId)));

  static String _sortLabel(
    AppLocalizations l10n,
    SportStatsProfile profile,
    StatsSort sort,
  ) => switch (sort) {
    StatsSort.overview => l10n.statsSortOverview,
    StatsSort.attendanceMatch => l10n.statsSortAttendanceMatch,
    StatsSort.attendanceTraining => l10n.statsSortAttendanceTraining,
    StatsSort.matchesPlayed => l10n.statsSortMatches,
    StatsSort.minutes => l10n.statsSortMinutes,
    StatsSort.minutesPerMatch => l10n.statsSortMinutesPerMatch,
    StatsSort.goals => profile.goalsTerm ?? l10n.statsSortGoals,
    StatsSort.assists => profile.assistsTerm ?? l10n.statsSortAssists,
    StatsSort.flagMinutes => l10n.statsSortFlagMinutes,
    StatsSort.flagShifts => l10n.statsSortFlagShifts,
    StatsSort.trainingPoints => l10n.statsSortTrainingPoints,
    StatsSort.name => l10n.statsSortName,
  };
}
