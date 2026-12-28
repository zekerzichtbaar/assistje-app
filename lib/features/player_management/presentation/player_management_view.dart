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
import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../event/presentation/widgets/event_section_card.dart';
import '../../profile/presentation/widgets/settings_group.dart';
import '../../team/application/sport_info.dart';
import '../application/player_management_controller.dart';
import '../application/player_sections.dart';
import '../data/csv_file_picker.dart';
import '../data/models/player_management_models.dart';
import 'manage_player_flow.dart';
import 'widgets/add_person_sheet.dart';
import 'widgets/person_tiles.dart';
import 'widgets/player_manage_sheet.dart';
import 'widgets/pm_ui.dart';

/// Spelersbeheer voor de trainer (`Trainer/Players/Index.tsx`): de spelers
/// per linie, trainers, gasten en toeschouwers; toevoegen (speler, trainer,
/// toeschouwer), per speler het beheer (bewerken, rol, aanvoerder,
/// bevoegdheden, uitnodigen, verwijderen) en een kaart naar de teamlink.
/// Trekken = verversen.
class PlayerManagementView extends ConsumerStatefulWidget {
  const PlayerManagementView({super.key, required this.title});

  final String title;

  @override
  ConsumerState<PlayerManagementView> createState() =>
      _PlayerManagementViewState();
}

class _PlayerManagementViewState extends ConsumerState<PlayerManagementView> {
  /// Is het scherm al eens in beeld geweest? Onder een spelerpagina
  /// (`/players/7`, bv. via een deeplink) staat het verborgen en hoeft het
  /// overzicht nog niet geladen te worden.
  bool _activated = false;

  /// Being brought back right now, by player id.
  final Set<int> _restoring = {};

  AppLocalizations get _l10n => AppLocalizations.of(context);

  PlayerManagementController _controller(int teamId) =>
      ref.read(playerManagementControllerProvider(teamId).notifier);

  Future<void> _refresh(int teamId) async {
    final error = await _controller(teamId).refresh();
    if (error != null && mounted) {
      showPmError(context, _l10n.pmLoadError, error);
    }
  }

  void _openTeamLink() => unawaited(context.push(AppRoutes.teamlink));

  Future<void> _add(int teamId, SportInfo sport) async {
    unawaited(Haptics.light());
    final l10n = _l10n;
    final controller = _controller(teamId);
    var openTeamLink = false;
    final kind = await showAddPersonSheet(
      context,
      players:
          ref
              .read(playerManagementControllerProvider(teamId))
              .value
              ?.data
              .players ??
          const [],
      positions: sport.positions,
      actions: AddPersonActions(
        createPlayer: controller.createPlayer,
        addTrainer: controller.addTrainer,
        addSpectator: controller.addSpectator,
        openTeamLink: () {
          openTeamLink = true;
          Navigator.of(context, rootNavigator: true).pop();
        },
        pickCsv: ref.read(csvFilePickerProvider).pickCsv,
        importCsv: controller.importPlayers,
      ),
    );
    if (!mounted) return;
    if (openTeamLink) {
      _openTeamLink();
      return;
    }
    final message = switch (kind) {
      AddPersonKind.player => l10n.pmPlayerAdded,
      AddPersonKind.trainer => l10n.pmTrainerAdded,
      AddPersonKind.spectator => l10n.pmSpectatorAdded,
      // De CSV-import toont zijn samenvatting in de sheet zelf.
      AddPersonKind.csv || null => null,
    };
    if (message != null) showPmSuccess(context, message);
  }

  Future<void> _openPlayer(
    TeamMembership membership,
    ManagedPlayer player, {
    required bool readOnly,
  }) async {
    unawaited(Haptics.light());
    final result = await managePlayer(
      context,
      ref,
      membership: membership,
      player: player,
      readOnly: readOnly,
    );
    if (result == PlayerManageResult.profile && mounted) {
      unawaited(context.push(AppRoutes.player(player.id)));
    }
  }

  Future<void> _removeTrainer(int teamId, ManagedTrainer trainer) async {
    final l10n = _l10n;
    final pending = trainer.inviteStatus == InviteStatus.pending;
    if (!await confirmPm(
      context,
      message: pending
          ? l10n.pmInviteRevokeConfirm(trainer.name)
          : l10n.pmRemoveTrainerConfirm(trainer.name),
      confirmLabel: pending ? l10n.pmInviteRevoke : l10n.pmRemove,
      destructive: true,
    )) {
      return;
    }
    final error = await _controller(teamId).removeTrainer(trainer.id);
    if (!mounted) return;
    if (error != null) {
      showPmError(context, l10n.pmActionFailed, error);
    } else {
      showPmSuccess(
        context,
        pending ? l10n.pmInviteRevoked : l10n.pmTrainerRemoved,
      );
    }
  }

  Future<void> _removeSpectator(int teamId, ManagedSpectator spectator) async {
    final l10n = _l10n;
    final pending = spectator.inviteStatus == InviteStatus.pending;
    if (!await confirmPm(
      context,
      message: pending
          ? l10n.pmInviteRevokeConfirm(spectator.name)
          : l10n.pmRemoveSpectatorConfirm(spectator.name),
      confirmLabel: pending ? l10n.pmInviteRevoke : l10n.pmRemove,
      destructive: true,
    )) {
      return;
    }
    final error = await _controller(teamId).removeSpectator(spectator.id);
    if (!mounted) return;
    if (error != null) {
      showPmError(context, l10n.pmActionFailed, error);
    } else {
      showPmSuccess(
        context,
        pending ? l10n.pmInviteRevoked : l10n.pmSpectatorRemoved,
      );
    }
  }

  Future<void> _restore(int teamId, RemovedPlayer removed) async {
    final l10n = _l10n;
    if (!await confirmPm(
      context,
      title: l10n.pmRestoreTitle(removed.name),
      message: l10n.pmRestoreMessage,
      confirmLabel: l10n.pmRestore,
    )) {
      return;
    }
    if (!mounted || !_restoring.add(removed.id)) return;
    setState(() {});
    final (:player, :error) = await _controller(
      teamId,
    ).restorePlayer(removed.id);
    if (!mounted) return;
    setState(() => _restoring.remove(removed.id));
    if (error != null) {
      showPmError(context, l10n.pmActionFailed, error);
      return;
    }
    final number = removed.shirtNumber;
    showPmSuccess(
      context,
      l10n.pmRestored(removed.name),
      message: number != null && player?.shirtNumber == null
          ? l10n.pmRestoredNoNumber(number)
          : null,
    );
  }

  Future<void> _resend(Future<Object?> Function() send) async {
    final l10n = _l10n;
    final error = await send();
    if (!mounted) return;
    if (error != null) {
      showPmError(context, l10n.pmActionFailed, error);
    } else {
      showPmSuccess(context, l10n.pmInviteResent);
    }
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    _activated = _activated || TickerMode.valuesOf(context).enabled;
    final async = _activated
        ? ref.watch(playerManagementControllerProvider(teamId))
        : const AsyncLoading<PlayerManagementState>();
    final state = async.value;
    final sport = SportInfo.of(membership);
    final readOnly =
        membership.team.isDemo || (state?.writesForbidden ?? false);

    final List<Widget> content;
    if (state != null) {
      content = [
        SliverReveal(
          sliver: SliverMainAxisGroup(
            slivers: _content(membership, state, sport, readOnly: readOnly),
          ),
        ),
      ];
    } else if (async.hasError) {
      content = [SliverToBoxAdapter(child: _errorState(teamId, async.error))];
    } else {
      content = [
        SliverToBoxAdapter(
          child: Column(
            key: const ValueKey('pm-loading'),
            children: [
              // De ronding van een kaart (18).
              const Skeleton(height: 72, radius: AssistjeDesign.cardRadius),
              SizedBox(height: pmGap(context)),
              const SkeletonList(count: 6),
            ],
          ),
        ),
      ];
    }

    // Titel in de topbar (zelfde key als de placeholder: de shell-tests
    // lezen de schermtitel via `placeholder-title`); toevoegen als groen
    // plusje.
    return ShellBar(
      title: widget.title,
      titleKey: const Key('placeholder-title'),
      actions: [
        if (state != null && !readOnly)
          ShellAction(
            key: const ValueKey('pm-add'),
            add: true,
            label: _l10n.pmAdd,
            icon: PhosphorIconsBold.plus,
            onTap: () => _add(teamId, sport),
          ),
      ],
      child: Scaffold(
        key: const ValueKey('players-screen'),
        body: AppRefresh(
          onRefresh: () => _refresh(teamId),
          // 18 van de kant, zoals de borden.
          padding: EdgeInsets.fromLTRB(
            pmSide(context),
            ShellInsets.top(context),
            pmSide(context),
            ShellInsets.bottom(context),
          ),
          slivers: content,
        ),
      ),
    );
  }

  Widget _errorState(int teamId, Object? error) {
    final l10n = _l10n;
    return switch (error) {
      ForbiddenException() => EmptyState(
        presenter: Presenter.daanTrainer,
        key: const ValueKey('pm-forbidden'),
        icon: PhosphorIconsDuotone.lockSimple,
        title: l10n.pmForbiddenTitle,
        description: l10n.pmForbidden,
      ),
      _ => EmptyState(
        presenter: Presenter.daanTrainer,
        key: const ValueKey('pm-error'),
        icon: PhosphorIconsDuotone.warningCircle,
        title: l10n.pmLoadError,
        description: pmErrorText(l10n, error),
        action: PrimaryButton(
          key: const ValueKey('pm-retry'),
          label: l10n.retry,
          onPressed: () => _refresh(teamId),
        ),
      ),
    };
  }

  List<Widget> _content(
    TeamMembership membership,
    PlayerManagementState state,
    SportInfo sport, {
    required bool readOnly,
  }) {
    final l10n = _l10n;
    final teamId = membership.team.id;
    final data = state.data;
    final sections = PlayerSections.of(data, sport);
    final isEmpty = data.players.isEmpty && data.spectators.isEmpty;

    final selfId = [
      for (final trainer in data.trainers)
        if (trainer.isSelf) trainer.id,
    ].firstOrNull;

    bool isSelf(ManagedPlayer player) =>
        selfId != null && player.userId == selfId;

    Widget playerTile(ManagedPlayer player) => ManagedPlayerTile(
      player: player,
      positionLabel: sport.positionLabel(player.position) ?? '',
      isSelf: isSelf(player),
      onTap: () => _openPlayer(membership, player, readOnly: readOnly),
    );

    // Stippellijnen tussen de rijen; licht niet rond jouw eigen (gele) rij,
    // die ligt als sticker in de kaart.
    Widget rows(List<(Widget, bool)> tiles) => Column(
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0 && !(tiles[i - 1].$2 || tiles[i].$2))
            const StickerDivider(),
          tiles[i].$1,
        ],
      ],
    );

    final children = <Widget>[
      if (readOnly)
        PmNotice(
          key: const ValueKey('pm-read-only'),
          icon: PhosphorIconsDuotone.eye,
          text: membership.team.isDemo
              ? l10n.pmReadOnlyDemo
              : l10n.pmReadOnlyForbidden,
        ),
      if (isEmpty)
        EmptyState(
          presenter: Presenter.daanTrainer,
          key: const ValueKey('pm-empty'),
          icon: PhosphorIconsDuotone.users,
          glyph: GlyphName.team,
          title: l10n.pmEmptyTitle,
          description: l10n.pmEmptyDescription,
          action: readOnly
              ? null
              : PrimaryButton(
                  key: const ValueKey('pm-empty-invite'),
                  label: l10n.pmEmptyAction,
                  onPressed: _openTeamLink,
                ),
        ),
      _TeamLinkCard(
        link: data.teamLink,
        state: data.teamLinkState,
        onTap: _openTeamLink,
      ),
      // Licht (stickervel, regel 2): elke kaart ligt plat met inkrand; de
      // spelersrijen zijn tikbaar, trainers zonder spelersprofiel en
      // toeschouwers hebben alleen eigen knoppen.
      if (sections.hasTrainers)
        EventSectionCard(
          key: const ValueKey('pm-section-trainers'),
          title: l10n.pmSectionTrainers,
          child: rows([
            for (final p in sections.trainerPlayers) (playerTile(p), isSelf(p)),
            for (final trainer in sections.coaches)
              (
                ManagedTrainerTile(
                  trainer: trainer,
                  onResend: readOnly
                      ? null
                      : () => _resend(
                          () => _controller(
                            teamId,
                          ).resendTrainerInvite(trainer.id),
                        ),
                  onRemove: readOnly || trainer.isSelf
                      ? null
                      : () => _removeTrainer(teamId, trainer),
                ),
                trainer.isSelf,
              ),
          ]),
        ),
      for (final section in sections.sections)
        EventSectionCard(
          key: ValueKey('pm-section-${section.key}'),
          title:
              section.label ??
              (section.key == 'guests'
                  ? l10n.pmSectionGuests
                  : l10n.pmSectionOther),
          // De telling gedempt achter het kopje ("KEEPERS  2"), zoals op
          // het wedstrijdscherm.
          count: section.players.length,
          child: rows([
            for (final p in section.players) (playerTile(p), isSelf(p)),
          ]),
        ),
      if (data.spectators.isNotEmpty)
        EventSectionCard(
          key: const ValueKey('pm-section-spectators'),
          title: l10n.pmSectionSpectators,
          count: data.spectators.length,
          child: rows([
            for (final spectator in data.spectators)
              (
                ManagedSpectatorTile(
                  spectator: spectator,
                  onResend: readOnly
                      ? null
                      : () => _resend(
                          () => _controller(
                            teamId,
                          ).resendSpectatorInvite(spectator.id),
                        ),
                  onRemove: readOnly
                      ? null
                      : () => _removeSpectator(teamId, spectator),
                ),
                false,
              ),
          ]),
        ),
      if (!readOnly &&
          (data.spectators.isNotEmpty ||
              sections.coaches.any((trainer) => !trainer.isSelf)))
        PmNotice(key: const ValueKey('pm-names-note'), text: l10n.pmNamesNote),
      if (data.removedPlayers case final removed? when removed.isNotEmpty)
        EventSectionCard(
          key: const ValueKey('pm-section-removed'),
          title: l10n.pmSectionRemoved,
          count: removed.length,
          child: rows([
            for (final player in removed)
              (
                RemovedPlayerTile(
                  player: player,
                  busy: _restoring.contains(player.id),
                  onRestore: readOnly ? null : () => _restore(teamId, player),
                ),
                false,
              ),
          ]),
        ),
    ];

    final gap = pmGap(context);
    return [
      SliverList.separated(
        itemCount: children.length,
        itemBuilder: (context, index) => children[index],
        separatorBuilder: (context, index) => SizedBox(height: gap),
      ),
    ];
  }
}

/// De kaart naar `/teamlink`, met de stand van de link.
///
/// Een tikbare sticker (schaduw 4) zoals "Seizoenen en periodes": een rondje
/// met inkrand in de soortkleur (werkt = veldgroen, verlopen of ingetrokken =
/// roze, nooit rood), titel 700 16, uitleg 13 en een inkt-pijltje.
class _TeamLinkCard extends StatelessWidget {
  const _TeamLinkCard({
    required this.link,
    required this.state,
    required this.onTap,
  });

  final TeamLink? link;
  final TeamLinkState state;
  final VoidCallback onTap;

  Widget _board(AssistjeTokens t, String title, String text) => AppCard(
    key: const ValueKey('pm-teamlink-card'),
    onTap: onTap,
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    child: Row(
      children: [
        Container(
          key: const ValueKey('pm-teamlink-disc'),
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: link != null
                ? AssistjeDesign.grass
                : AssistjeDesign.chosenAbsent,
            shape: BoxShape.circle,
            border: Border.all(
              color: AssistjeDesign.ink,
              width: AssistjeDesign.stickerBorder,
            ),
          ),
          alignment: Alignment.center,
          child: PhosphorIcon(
            link != null
                ? PhosphorIconsBold.linkSimple
                : PhosphorIconsBold.linkBreak,
            size: 20,
            color: AssistjeDesign.ink,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: SettingsRow.boardTitleStyle(t)),
              Text(text, style: SettingsRow.boardDetailStyle(t)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        SettingsRow.boardChevron,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final text = link != null
        ? l10n.pmTeamlinkCardActive
        : state == TeamLinkState.revoked
        ? l10n.pmTeamlinkCardRevoked
        : l10n.pmTeamlinkCardExpired;
    return _board(t, l10n.pmTeamlinkCardTitle, text);
  }
}
