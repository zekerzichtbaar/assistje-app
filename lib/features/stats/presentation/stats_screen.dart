import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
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
/// In licht volgens het bord Stats: de titel via [ScreenHeader] met de
/// export als icoonknop, de kiezers als een rij witte filterknoppen en de
/// spelers als stickers, 18 van de kant en 14 ertussen.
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
    };
  }

  Rect? _exportOrigin() {
    final box = _exportKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dark = AssistjeDesign.of(context).dark;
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
              slivers: _content(teamId, state, profile, sorts),
            ),
          ),
        ];
        exportButton = dark
            ? Padding(
                key: const ValueKey('stats-export'),
                padding: const EdgeInsets.only(bottom: 12),
                child: SecondaryButton(
                  key: _exportKey,
                  label: l10n.statsExport,
                  loading: _exporting,
                  icon: const Icon(PhosphorIconsBold.downloadSimple, size: 16),
                  onPressed: _exporting ? null : () => _export(teamId, state),
                ),
              )
            // Licht: de `.ib`-knop van het bord (de topbar zelf blijft).
            : KeyedSubtree(
                key: _exportKey,
                child: StickerIconButton(
                  tapKey: const ValueKey('stats-export'),
                  label: l10n.statsExport,
                  icon: _exporting
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: AssistjeDesign.ink,
                          ),
                        )
                      : const Icon(
                          PhosphorIconsBold.downloadSimple,
                          size: 20,
                          color: AssistjeDesign.ink,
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
        // Licht: 18 aan de zijkant, zoals het bord Stats.
        padding: EdgeInsets.fromLTRB(
          dark ? 12 : 18,
          ShellInsets.top(context),
          dark ? 12 : 18,
          ShellInsets.bottom(context),
        ),
        slivers: [
          SliverToBoxAdapter(
            child: dark
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: StatsScreenTitle(l10n.navStats)),
                      ?exportButton,
                    ],
                  )
                // 12 + de 2 tikruimte boven de filterknoppen = 14.
                : Padding(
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
  ) {
    final l10n = AppLocalizations.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final stats = state.stats;
    final sort = sorts.contains(_sort) ? _sort : StatsSort.overview;
    final rows = sortStatsRows(stats.rows, sort);

    final seasonPicker = stats.seasons.length > 1
        ? SeasonPickerButton(
            seasons: stats.seasons,
            selectedId: stats.seasonId,
            enabled: !state.switching,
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
      enabled: !state.switching,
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
    final sortLabel = _sortLabel(l10n, profile, sort);
    final sortPicker = AppOptionPicker<StatsSort>(
      key: const ValueKey('stats-sort-picker'),
      icon: PhosphorIconsDuotone.sortDescending,
      buttonLabel: l10n.statsSortButton(sortLabel),
      chipLabel: sortLabel,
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
      if (dark) ...[
        if (seasonPicker != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: seasonPicker,
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: scopePicker,
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: sortPicker,
          ),
        ),
      ] else
        // Licht: de filterknoppen van het bord naast elkaar, 8 ertussen. Hun
        // tikvlak is 44, het vlak 40: 2 ervan valt in de ruimte erboven en
        // eronder.
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              key: const ValueKey('stats-filters'),
              spacing: 8,
              runSpacing: 4,
              children: [?seasonPicker, scopePicker, sortPicker],
            ),
          ),
        ),
      if (state.switching)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: LinearProgressIndicator(
              key: ValueKey('stats-switching'),
              minHeight: 2,
            ),
          ),
        ),
      if (rows.isEmpty)
        SliverToBoxAdapter(
          child: EmptyState(
            key: const ValueKey('stats-empty'),
            icon: PhosphorIconsDuotone.chartBar,
            title: l10n.statsEmptyTitle,
            description: l10n.statsEmptyDescription,
          ),
        )
      else
        SliverList.builder(
          itemCount: rows.length,
          itemBuilder: (context, index) {
            final row = rows[index];
            return Padding(
              padding: EdgeInsets.only(bottom: dark ? 8 : 14),
              child: StatsPlayerCard(
                row: row,
                profile: profile,
                sort: sort,
                rank: index + 1,
                isMe: row.playerId == stats.myPlayerId,
                onTap: () {
                  unawaited(Haptics.light());
                  unawaited(context.push(AppRoutes.player(row.playerId)));
                },
              ),
            );
          },
        ),
    ];
  }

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
