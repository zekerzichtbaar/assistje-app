import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/session/models/team_membership.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../team/application/sport_info.dart';
import '../application/player_management_controller.dart';
import '../data/models/player_management_models.dart';
import 'widgets/player_edit_sheet.dart';
import 'widgets/player_manage_sheet.dart';
import 'widgets/pm_ui.dart';

/// Het beheer van één speler, van sheet tot melding: rechten, uitnodigen,
/// bewerken en verwijderen. Gedeeld door Spelers (trainer) en de
/// spelerpagina.
///
/// Geeft terug hoe het eindigde: [PlayerManageResult.profile] laat het openen
/// van de spelerpagina aan de aanroeper, `null` is gewoon gesloten.
Future<PlayerManageResult?> managePlayer(
  BuildContext context,
  WidgetRef ref, {
  required TeamMembership membership,
  required ManagedPlayer player,
  required bool readOnly,
  bool showProfile = true,
}) async {
  final teamId = membership.team.id;
  final l10n = AppLocalizations.of(context);
  final sport = SportInfo.of(membership);
  final result = await showPlayerManageSheet(
    context,
    teamId: teamId,
    playerId: player.id,
    readOnly: readOnly,
    showProfile: showProfile,
    features: membership.features,
    positionLabel: sport.positionLabel(player.position) ?? '',
  );
  if (!context.mounted) return result;
  switch (result) {
    case PlayerManageResult.deleted:
      showPmSuccess(context, l10n.pmPlayerDeleted);
    case PlayerManageResult.edit:
      final provider = playerManagementControllerProvider(teamId);
      final latest = ref.read(provider).value?.player(player.id) ?? player;
      String? emailClaimSentTo;
      final saved = await showPlayerEditSheet(
        context,
        player: latest,
        players: ref.read(provider).value?.data.players ?? const [],
        positions: sport.positions,
        onSave: (update) async {
          final result = await ref
              .read(provider.notifier)
              .updatePlayer(player.id, update);
          emailClaimSentTo = result.emailClaimSentTo;
          return result.error;
        },
      );
      if ((saved ?? false) && context.mounted) {
        final now = ref.read(provider).value?.player(player.id);
        final invited =
            latest.inviteStatus == InviteStatus.none &&
            now?.inviteStatus == InviteStatus.pending;
        showPmSuccess(
          context,
          l10n.pmSaved,
          message: switch (emailClaimSentTo) {
            final email? => l10n.pmEmailClaimSent(email),
            null => invited ? l10n.pmInviteSent : null,
          },
        );
      }
    case PlayerManageResult.profile || null:
      break;
  }
  return result;
}
