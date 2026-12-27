import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/session/models/team_membership.dart';
import '../../../../core/session/session_providers.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../application/milestones.dart';
import '../../application/profile_controller.dart';

/// Onzichtbaar in de agenda: kijkt in je carrièrecijfers of je net een
/// mijlpaal haalde (1e goal, 50e wedstrijd) en laat Daan die dan één keer
/// groot vieren. Niet bij toeschouwers en niet in een demoteam.
class MilestoneWatcher extends ConsumerStatefulWidget {
  const MilestoneWatcher({super.key, required this.membership});

  final TeamMembership membership;

  @override
  ConsumerState<MilestoneWatcher> createState() => _MilestoneWatcherState();
}

class _MilestoneWatcherState extends ConsumerState<MilestoneWatcher> {
  /// Eén keer per keer dat de agenda staat; een verversing daarna (na de
  /// uitslag) mag wel weer.
  String? _checkedFor;

  int get _teamId => widget.membership.team.id;

  Future<void> _check(int userId, List<Milestone> reached) async {
    final signature = reached.map(milestoneId).join(',');
    if (_checkedFor == signature) return;
    // The numbers can come in late. Never over a sheet or another screen: you
    // are busy there. Not marked as seen, so it comes the next time.
    if (ModalRoute.isCurrentOf(context) == false ||
        !TickerMode.valuesOf(context).enabled) {
      return;
    }
    _checkedFor = signature;
    final store = ref.read(milestoneStoreProvider);
    final seen = store.seen(userId, _teamId);
    if (seen == null) {
      // Eerste keer: alles wat er al was, stil als gezien.
      await store.markSeen(userId, _teamId, reached);
      return;
    }
    final next = nextMilestone(reached, seen);
    if (next == null) return;
    // Ook wat tegelijk binnenkwam: één feestje, niet drie achter elkaar.
    await store.markSeen(userId, _teamId, reached);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final (title, line) = milestoneCopy(l10n, next);
    unawaited(
      showPresenterMoment(
        context,
        title: title,
        lines: [line],
        buttonLabel: l10n.milestoneButton,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.membership;
    if (m.isSpectator || m.team.isDemo) return const SizedBox.shrink();
    final userId = ref.watch(meProvider).value?.user.id;
    final career = ref
        .watch(profileControllerProvider(_teamId))
        .value
        ?.personalStats
        ?.career;
    if (userId != null && career != null) {
      final reached = reachedMilestones(career);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_check(userId, reached));
      });
    }
    return const SizedBox.shrink();
  }
}

/// Wat Daan zegt bij [m]: de kop en één regel.
(String, String) milestoneCopy(AppLocalizations l10n, Milestone m) {
  final n = m.threshold;
  return switch (m.kind) {
    MilestoneKind.goals when n == 1 => (
      l10n.milestoneFirstGoalTitle,
      l10n.milestoneFirstGoalLine,
    ),
    MilestoneKind.goals => (
      l10n.milestoneGoalsTitle(n),
      l10n.milestoneGoalsLine,
    ),
    MilestoneKind.assists when n == 1 => (
      l10n.milestoneFirstAssistTitle,
      l10n.milestoneFirstAssistLine,
    ),
    MilestoneKind.assists => (
      l10n.milestoneAssistsTitle(n),
      l10n.milestoneAssistsLine,
    ),
    MilestoneKind.motm => (l10n.milestoneMotmTitle(n), l10n.milestoneMotmLine),
    MilestoneKind.matches => (
      l10n.milestoneMatchesTitle(n),
      l10n.milestoneMatchesLine(n),
    ),
  };
}
