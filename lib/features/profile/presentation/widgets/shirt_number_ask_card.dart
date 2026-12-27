import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/session/models/team_membership.dart';
import '../../../../core/session/session_providers.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../application/profile_controller.dart';
import '../../application/shirt_number_ask.dart';
import '../../data/models/profile_models.dart';
import 'profile_ui.dart';
import 'shirt_number_picker.dart';

/// Bovenaan de agenda: Daan vraagt een speler zonder rugnummer om zijn
/// nummer. Eén tik op "Kies je nummer" opent het wieltje; het kruisje vraagt
/// het nooit meer. Niet bij toeschouwers, niet in een demoteam, en weg zodra
/// er een nummer is (ook als de trainer het invult).
class ShirtNumberAskCard extends ConsumerStatefulWidget {
  const ShirtNumberAskCard({super.key, required this.membership});

  final TeamMembership membership;

  /// Load the profile together with the agenda (call in a build). Loading it
  /// only once the card is there pushes the agenda down a second later, right
  /// under your thumb.
  static void preload(WidgetRef ref, TeamMembership membership) {
    if (!_mayAsk(ref, membership)) return;
    ref.listen(profileControllerProvider(membership.team.id), (_, _) {});
  }

  static bool _mayAsk(WidgetRef ref, TeamMembership membership) {
    final userId = ref.watch(meProvider).value?.user.id;
    return userId != null &&
        !membership.isSpectator &&
        !membership.team.isDemo &&
        !ref
            .read(shirtNumberAskStoreProvider)
            .isDone(userId, membership.team.id);
  }

  @override
  ConsumerState<ShirtNumberAskCard> createState() => _ShirtNumberAskCardState();
}

class _ShirtNumberAskCardState extends ConsumerState<ShirtNumberAskCard> {
  bool _hidden = false;
  bool _busy = false;

  int get _teamId => widget.membership.team.id;

  Future<void> _done(int userId) async {
    setState(() => _hidden = true);
    try {
      await ref.read(shirtNumberAskStoreProvider).markDone(userId, _teamId);
    } on Object {
      // Niet kunnen opslaan is niet erg: deze sessie blijft hij weg.
    }
  }

  Future<void> _pick(int userId, OwnPlayer player) async {
    final l10n = AppLocalizations.of(context);
    final number = await showShirtNumberPicker(context, player);
    if (number == null || !mounted) return;
    setState(() => _busy = true);
    final error = await ref
        .read(profileControllerProvider(_teamId).notifier)
        .setShirtNumber(number);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      showProfileError(context, l10n.profileSaveFailed, error);
      return;
    }
    unawaited(Haptics.success());
    await _done(userId);
    if (mounted) {
      showPresenterNote(
        context,
        l10n.shirtAskSaved(number),
        presenter: Presenter.daanPlayer,
      );
    }
  }

  /// Grows and shrinks: what is below it never jumps.
  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260),
    curve: Curves.easeOutCubic,
    alignment: Alignment.topCenter,
    child: SizedBox(width: double.infinity, child: _card(context)),
  );

  Widget _card(BuildContext context) {
    if (_hidden || !ShirtNumberAskCard._mayAsk(ref, widget.membership)) {
      return const SizedBox.shrink();
    }
    final userId = ref.watch(meProvider).value?.user.id;
    final player = ref.watch(profileControllerProvider(_teamId)).value?.player;
    if (player == null || player.shirtNumber != null) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    final firstName = player.name.trim().split(RegExp(r'\s+')).first;

    return Padding(
      key: const ValueKey('shirt-ask-card'),
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
          border: Border.all(color: AssistjeDesign.ink, width: 1.5),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ExcludeSemantics(
              child: PresenterAvatar(presenter: Presenter.daanPlayer, size: 64),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.shirtAskTitle(firstName),
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.25,
                      fontWeight: FontWeight.w800,
                      color: t.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.shirtAskBody,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      color: t.inkSoft,
                    ),
                  ),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    key: const ValueKey('shirt-ask-pick'),
                    label: l10n.shirtAskPick,
                    size: AppButtonSize.sm,
                    loading: _busy,
                    onPressed: _busy ? null : () => _pick(userId!, player),
                  ),
                ],
              ),
            ),
            IconButton(
              key: const ValueKey('shirt-ask-dismiss'),
              tooltip: l10n.shirtAskDismiss,
              onPressed: _busy
                  ? null
                  : () {
                      unawaited(Haptics.light());
                      unawaited(_done(userId!));
                    },
              icon: PhosphorIcon(PhosphorIconsBold.x, size: 18, color: t.muted),
            ),
          ],
        ),
      ),
    );
  }
}
