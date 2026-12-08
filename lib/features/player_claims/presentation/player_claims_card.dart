import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../event/presentation/widgets/event_section_card.dart';
import '../../player_management/presentation/widgets/pm_ui.dart';
import '../application/player_claims_controller.dart';
import '../data/player_claims_repository.dart';

/// "Wie is dit?" bovenaan het spelersbeheer: wie via de teamlink zei een
/// speler uit de selectie te zijn. De trainer weet wie wie is; tot hij
/// koppelt is de aanvrager toeschouwer. Niets open (of laden mislukt): geen
/// kaart — het spelersbeheer wacht er nooit op.
class PlayerClaimsCard extends ConsumerWidget {
  const PlayerClaimsCard({super.key, required this.teamId});

  final int teamId;

  Future<void> _decide(
    BuildContext context,
    WidgetRef ref,
    PlayerClaim claim, {
    required bool approve,
  }) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: approve
          ? l10n.claimApproveTitle(claim.playerName)
          : l10n.claimRejectTitle(claim.playerName),
      message: approve
          ? l10n.claimApproveMessage(claim.userName, claim.playerName)
          : l10n.claimRejectMessage(claim.userName),
      confirmLabel: approve ? l10n.claimApprove : l10n.claimReject,
      cancelLabel: l10n.cancel,
      destructive: !approve,
      confirmKey: ValueKey('claim-confirm-${claim.id}'),
    );
    if (!ok || !context.mounted) return;
    final error = await decidePlayerClaim(
      ref,
      teamId: teamId,
      claimId: claim.id,
      approve: approve,
    );
    if (!context.mounted) return;
    if (error != null) {
      showPmError(context, l10n.pmActionFailed, error);
    } else {
      showPmSuccess(
        context,
        approve ? l10n.claimApproved(claim.playerName) : l10n.claimRejected,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final claims = ref.watch(playerClaimsProvider(teamId)).value ?? const [];
    if (claims.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return EventSectionCard(
      key: const ValueKey('pm-claims'),
      title: l10n.claimSectionTitle,
      icon: PhosphorIconsDuotone.userCircleCheck,
      count: claims.length,
      child: Column(
        children: [
          for (var i = 0; i < claims.length; i++) ...[
            if (i > 0) Divider(height: 1, color: t.lineSoft),
            Padding(
              key: ValueKey('claim-${claims[i].id}'),
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.claimLine(claims[i].userName, claims[i].playerName),
                    style: TextStyle(fontSize: 15, color: t.ink),
                  ),
                  if (claims[i].shirtNumber != null)
                    Text(
                      l10n.claimShirt(claims[i].shirtNumber!),
                      style: TextStyle(fontSize: 13, color: t.muted),
                    ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: PrimaryButton(
                          key: ValueKey('claim-approve-${claims[i].id}'),
                          label: l10n.claimApprove,
                          onPressed: () => unawaited(
                            _decide(context, ref, claims[i], approve: true),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SecondaryButton(
                          key: ValueKey('claim-reject-${claims[i].id}'),
                          label: l10n.claimReject,
                          onPressed: () => unawaited(
                            _decide(context, ref, claims[i], approve: false),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Voor wie een naam claimde en wacht op de trainer: bovenaan de agenda.
/// Verdwijnt vanzelf zodra `/me` geen `pending_claim` meer heeft.
class PendingClaimNotice extends StatelessWidget {
  const PendingClaimNotice({super.key, required this.playerName});

  final String playerName;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PmNotice(
        key: const ValueKey('pending-claim'),
        icon: PhosphorIconsDuotone.hourglassMedium,
        text: l10n.claimPending(playerName),
      ),
    );
  }
}
