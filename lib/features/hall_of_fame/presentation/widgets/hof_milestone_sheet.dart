import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../stats/application/sport_stats_profile.dart';
import '../../data/hall_of_fame_repository.dart';
import '../../data/models/hall_of_fame_models.dart';
import 'hall_of_fame_widgets.dart';

/// How to earn the title or achievement [key], or `null` for a key this app
/// version does not know. [inPeriod]: one block instead of the whole season.
///
/// The rules and the thresholds of the achievements follow `TitlesService`
/// and `AchievementsService::THRESHOLDS` in vogels3. Change them together.
/// The threshold of a title comes from the API (`minimum`).
String? hofExplanation(
  AppLocalizations l10n,
  String key, {
  required SportStatsProfile profile,
  required bool inPeriod,
}) {
  final scope = inPeriod ? l10n.hofScopePeriod : l10n.hofScopeSeason;
  final goals = hofTerm(profile.goalsTerm, l10n.statsSortGoals);
  final assists = hofTerm(profile.assistsTerm, l10n.statsSortAssists);
  int from(int season, int period) => inPeriod ? period : season;
  return switch (key) {
    // Titles.
    'topscorer' => l10n.hofExplainTopscorer(scope, goals),
    'mvp' => l10n.hofExplainMvp(scope, goals, assists),
    'streak' =>
      inPeriod ? l10n.hofExplainStreakPeriod : l10n.hofExplainStreak(scope),
    'trainingsbeest' => l10n.hofExplainTrainings(scope),
    'ijzeren_man' => l10n.hofExplainMatches(scope),
    'vuurwerk' => l10n.hofExplainFireworks(scope, goals),
    'bankzitter' => l10n.hofExplainBench(scope),
    'sven_van_beek' => l10n.hofExplainOwnGoals(scope),
    'puntenmachine' => l10n.hofExplainPoints(scope),
    'ace_koning' => l10n.hofExplainAces(scope),
    'muurtje' => l10n.hofExplainBlocks(scope),
    'boetekoning' =>
      inPeriod ? l10n.hofExplainFinesPeriod : l10n.hofExplainFinesOpen,
    'stamgast' => l10n.hofExplainRegular,
    'op_dreef' => l10n.hofExplainOnARoll(goals),
    // Achievements.
    'hattrick_hero' => l10n.hofExplainHattrick(goals),
    'geitje' => l10n.hofExplainGoat(scope, from(15, 5), goals),
    'motm' => l10n.hofExplainMotm,
    'flag_and_pennant' => l10n.hofExplainFlag(scope, from(5, 2)),
    'eager_beast' => l10n.hofExplainEager(from(5, 4)),
    'ghost' => l10n.hofExplainGhost(from(5, 4)),
    'big_stack_bully' => l10n.hofExplainBully,
    'the_wall' => l10n.hofExplainWall(scope, from(5, 2)),
    'slager' =>
      profile.cardTypes.contains('green')
          ? l10n.hofExplainButcherGreen(scope, from(3, 2))
          : l10n.hofExplainButcher(scope, from(3, 2)),
    'training_tiger' => l10n.hofExplainTiger,
    _ => null,
  };
}

/// One person in the sheet, with an optional score on the right.
typedef HofSheetHolder = ({HofPerson person, String? value});

/// Who has [title] now, with the score where it is right for everyone.
List<HofSheetHolder> hofTitleHolders(HofTitle title) {
  final amount = [
    ?title.value,
    ?title.caption,
  ].where((part) => part.isNotEmpty).join(' ');
  // A shared "Geitje" is a mix of goals and assists that differs per player;
  // the text of the first holder is wrong for the others.
  final value = amount.isEmpty || (title.isShared && title.key == 'mvp')
      ? null
      : amount;
  final people = title.isShared ? title.holders : [?title.holder];
  return [for (final person in people) (person: person, value: value)];
}

/// The sheet for a title or achievement seen at one player ([holder]), outside
/// the ranking. That player is there at once; the others follow when they are
/// loaded, and stay away when that fails.
Future<void> openMilestoneOf(
  BuildContext context,
  WidgetRef ref, {
  required int teamId,
  required SportStatsProfile profile,
  required String titleKey,
  required String icon,
  required String label,
  required HofPerson holder,
  required OpenPlayer onOpenPlayer,
  int? seasonId,
  String? detail,
}) {
  final repository = ref.read(hallOfFameRepositoryProvider);
  Future<List<HofSheetHolder>> load() async {
    try {
      final hof = await repository.fetch(teamId, seasonId: seasonId);
      for (final title in hof.titles) {
        if (title.key == titleKey) return hofTitleHolders(title);
      }
      for (final badge in HofBadgeGroup.fromPlayers(hof.playersWithBadges)) {
        if (badge.key == titleKey) return badge.holders;
      }
    } on Object {
      // The player we already know stays on screen.
    }
    return const [];
  }

  return showHofMilestoneSheet(
    context,
    titleKey: titleKey,
    icon: icon,
    label: HofBadgeGroup.nameOf(label),
    explanation:
        hofExplanation(
          AppLocalizations.of(context),
          titleKey,
          profile: profile,
          inPeriod: false,
        ) ??
        detail,
    holders: [(person: holder, value: null)],
    allHolders: load(),
    onOpenPlayer: onOpenPlayer,
  );
}

/// The sheet behind every title and achievement: how to earn it, and who has
/// it. A tap on a name opens the player. Without [holders] (`null`) only the
/// explanation shows. [allHolders] replaces them once it brings any.
Future<void> showHofMilestoneSheet(
  BuildContext context, {
  required String titleKey,
  required String icon,
  required String label,
  required String? explanation,
  List<HofSheetHolder>? holders,
  Future<List<HofSheetHolder>>? allHolders,
  OpenPlayer? onOpenPlayer,
}) {
  final l10n = AppLocalizations.of(context);
  final t = AssistjeTokens.of(context);
  unawaited(Haptics.light());
  return showAppSheet<void>(
    context: context,
    title: label,
    scrollable: true,
    builder: (sheetContext) => Column(
      key: const ValueKey('hof-milestone-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (explanation != null)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TitleIcon(titleKey: titleKey, emoji: icon, size: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  explanation,
                  key: const ValueKey('hof-explanation'),
                  style: TextStyle(fontSize: 15, height: 1.4, color: t.ink),
                ),
              ),
            ],
          ),
        if (holders != null) ...[
          const SizedBox(height: 16),
          Semantics(
            container: true,
            header: true,
            child: Text(
              l10n.hofHoldersNow,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: t.muted,
              ),
            ),
          ),
          FutureBuilder(
            future: allHolders,
            builder: (context, all) {
              final shown = all.data?.isNotEmpty ?? false ? all.data! : holders;
              return AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (shown.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          l10n.hallOfFameNoHolder,
                          style: TextStyle(fontSize: 15, color: t.ink),
                        ),
                      ),
                    for (final (:person, :value) in shown)
                      ListTile(
                        key: ValueKey('hof-holder-${person.playerId}'),
                        contentPadding: EdgeInsets.zero,
                        leading: AppAvatar(
                          name: person.name,
                          imageUrl: person.avatarUrl,
                          size: 32,
                        ),
                        title: Text(person.name),
                        trailing: value == null
                            ? null
                            : ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 140,
                                ),
                                child: Text(
                                  value,
                                  textAlign: TextAlign.end,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: t.muted,
                                  ),
                                ),
                              ),
                        onTap: person.playerId == null || onOpenPlayer == null
                            ? null
                            : () {
                                Navigator.of(sheetContext).pop();
                                onOpenPlayer(person.playerId!);
                              },
                      ),
                  ],
                ),
              );
            },
          ),
        ],
        const SizedBox(height: 12),
      ],
    ),
  );
}
