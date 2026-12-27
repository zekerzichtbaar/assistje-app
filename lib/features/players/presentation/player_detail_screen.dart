import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/models/team_membership.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../hall_of_fame/data/models/hall_of_fame_models.dart';
import '../../hall_of_fame/presentation/widgets/hof_milestone_sheet.dart';
import '../../player_management/application/player_management_controller.dart';
import '../../player_management/presentation/manage_player_flow.dart';
import '../../player_management/presentation/widgets/player_manage_sheet.dart';
import '../../stats/application/sport_stats_profile.dart';
import '../../team/application/sport_info.dart';
import '../../team/presentation/widgets/roster_ui.dart';
import '../application/player_detail_controller.dart';
import '../data/models/player_detail_models.dart';
import 'widgets/player_header_card.dart';
import 'widgets/player_sections.dart';
import 'widgets/player_stats_section.dart';

/// Het spelerdetail (`/players/{player}` in de PWA): kop met avatar,
/// rugnummer en markers, (voor trainers) e-mail/account, vakanties en vaste
/// afwezige dagen, badges, persoonlijke statistieken (seizoen/carrière) en
/// diensten. De trainer opent hier ook het beheer van de speler. Trekken =
/// verversen.
class PlayerDetailScreen extends ConsumerStatefulWidget {
  const PlayerDetailScreen({super.key, required this.playerId});

  /// Id van de speler uit het pad (al geparsed door de router).
  final int playerId;

  @override
  ConsumerState<PlayerDetailScreen> createState() => _PlayerDetailScreenState();
}

class _PlayerDetailScreenState extends ConsumerState<PlayerDetailScreen> {
  PlayerKey _key(int teamId) => (teamId: teamId, playerId: widget.playerId);

  String _errorText(Object? error) {
    final l10n = AppLocalizations.of(context);
    return switch (error) {
      NotFoundException() => l10n.playerDetailNotFound,
      _ => rosterErrorText(l10n, error),
    };
  }

  Future<void> _refresh(int teamId) async {
    final error = await ref
        .read(playerDetailControllerProvider(_key(teamId)).notifier)
        .refresh();
    if (error != null && mounted) {
      showRosterError(
        context,
        AppLocalizations.of(context).rosterRefreshFailed,
        error,
      );
    }
  }

  bool _manageBusy = false;

  /// Hetzelfde beheer als op Spelers. Daarna laadt deze pagina opnieuw; een
  /// verwijderde speler heeft geen pagina meer.
  Future<void> _manage(TeamMembership membership) async {
    if (_manageBusy) return;
    _manageBusy = true;
    unawaited(Haptics.light());
    final teamId = membership.team.id;
    final provider = playerManagementControllerProvider(teamId);
    // Houdt de provider (autoDispose) vast zolang het beheer openstaat.
    final subscription = ref.listenManual(provider, (_, _) {});
    try {
      final state = await ref.read(provider.future);
      if (!mounted) return;
      final player = state.player(widget.playerId);
      if (player == null) throw const NotFoundException();
      final result = await managePlayer(
        context,
        ref,
        membership: membership,
        player: player,
        readOnly: state.writesForbidden,
        showProfile: false,
      );
      if (!mounted) return;
      if (result == PlayerManageResult.deleted) {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(AppRoutes.players);
        }
        return;
      }
      await _refresh(teamId);
    } on Object catch (error) {
      if (mounted) {
        showRosterError(
          context,
          AppLocalizations.of(context).pmLoadError,
          error,
        );
      }
    } finally {
      subscription.close();
      _manageBusy = false;
    }
  }

  Future<void> _setInjured(int teamId, {required bool injured}) async {
    unawaited(injured ? Haptics.error() : Haptics.light());
    final error = await ref
        .read(playerDetailControllerProvider(_key(teamId)).notifier)
        .setInjured(injured: injured);
    if (error != null && mounted) {
      showRosterError(
        context,
        AppLocalizations.of(context).playerInjuryFailed,
        error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(playerDetailControllerProvider(_key(teamId)));
    final detail = async.value;

    final List<Widget> content;
    if (detail != null) {
      content = [
        SliverReveal(
          sliver: SliverMainAxisGroup(slivers: _content(membership, detail)),
        ),
      ];
    } else if (async.hasError) {
      content = [
        SliverToBoxAdapter(
          child: EmptyState(
            presenter: Presenter.daanPlayer,
            key: const ValueKey('player-error'),
            icon: PhosphorIconsDuotone.warningCircle,
            title: l10n.playerDetailLoadError,
            description: _errorText(async.error),
            action: PrimaryButton(
              key: const ValueKey('player-retry'),
              label: l10n.retry,
              onPressed: () => _refresh(teamId),
            ),
          ),
        ),
      ];
    } else {
      content = const [SliverToBoxAdapter(child: PlayerDetailSkeleton())];
    }

    // Titel in de topbar. Zelfde key als de placeholder: de shell-tests lezen
    // de titel via `placeholder-title`. Opzij 18 (zoals de borden).
    const side = 18.0;
    return ShellBar(
      title: l10n.screenPlayer,
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        key: const ValueKey('player-detail-screen'),
        body: AppRefresh(
          onRefresh: () => _refresh(teamId),
          padding: EdgeInsets.fromLTRB(
            side,
            ShellInsets.top(context),
            side,
            ShellInsets.bottom(context),
          ),
          slivers: content,
        ),
      ),
    );
  }

  List<Widget> _content(TeamMembership membership, PlayerDetail detail) {
    final sport = SportInfo.of(membership);
    final player = detail.player;
    final stats = detail.personalStats;
    final absences = detail.standingAbsences;

    final children = <Widget>[
      PlayerHeaderCard(
        player: player,
        positionLabel: sport.positionLabel(player.position),
      ),
      if (detail.canManage)
        PlayerManageCard(
          player: player,
          onManage: membership.isTrainer && !membership.team.isDemo
              ? () => _manage(membership)
              : null,
        ),
      // Geblesseerd melden doet een speler met een account zelf (de server
      // weigert het de trainer); fit melden mag de trainer altijd. Staat hij
      // niet geblesseerd en heeft hij een account, dan geen schakelaar.
      if (detail.canManage &&
          !player.isGuest &&
          membership.hasFeature('injuries') &&
          (!player.hasAccount || player.isSelf || player.isInjured))
        PlayerInjuryCard(
          player: player,
          onChanged: (injured) =>
              _setInjured(membership.team.id, injured: injured),
        ),
      if (detail.canManage &&
          (detail.vacations.isNotEmpty ||
              (!player.isGuest && membership.hasFeature('vacations'))))
        PlayerVacationsCard(vacations: detail.vacations),
      if (detail.canManage && absences != null && absences.choices.isNotEmpty)
        PlayerStandingAbsencesCard(name: player.name, absences: absences),
      if (detail.achievements.isNotEmpty)
        PlayerAchievementsCard(
          achievements: detail.achievements,
          onOpen: (a) => unawaited(
            openMilestoneOf(
              context,
              ref,
              teamId: membership.team.id,
              profile: SportStatsProfile.fromSport(membership.sport),
              titleKey: a.key,
              icon: a.icon,
              label: a.label,
              detail: a.detail,
              holder: HofPerson(
                playerId: player.id,
                name: player.name,
                avatarUrl: player.avatarUrl,
              ),
              // Already here: closing the sheet is enough.
              onOpenPlayer: (id) {
                if (id != player.id) {
                  unawaited(context.push(AppRoutes.player(id)));
                }
              },
            ),
          ),
        ),
      if (stats != null)
        PlayerStatsSection(
          stats: stats,
          sport: sport,
          showTrainingPoints: membership.hasFeature('training_points'),
        ),
      if (detail.duties.isNotEmpty) PlayerDutiesCard(duties: detail.duties),
    ];

    // 14 tussen de blokken.
    const gap = 14.0;
    return [
      SliverList.separated(
        itemCount: children.length,
        itemBuilder: (context, index) => children[index],
        separatorBuilder: (context, index) => const SizedBox(height: gap),
      ),
    ];
  }
}
