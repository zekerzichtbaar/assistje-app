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

/// Rugnummers 1–99, zoals de server ze toestaat.
const _numbers = 99;

/// Bovenaan de agenda: Daan vraagt een speler zonder rugnummer om zijn
/// nummer. Eén tik op "Kies je nummer" opent het wieltje; het kruisje vraagt
/// het nooit meer. Niet bij toeschouwers, niet in een demoteam, en weg zodra
/// er een nummer is (ook als de trainer het invult).
class ShirtNumberAskCard extends ConsumerStatefulWidget {
  const ShirtNumberAskCard({super.key, required this.membership});

  final TeamMembership membership;

  @override
  ConsumerState<ShirtNumberAskCard> createState() => _ShirtNumberAskCardState();
}

class _ShirtNumberAskCardState extends ConsumerState<ShirtNumberAskCard> {
  bool _hidden = false;
  bool _busy = false;

  int get _teamId => widget.membership.team.id;

  bool _eligible(int? userId) =>
      userId != null &&
      !_hidden &&
      !widget.membership.isSpectator &&
      !widget.membership.team.isDemo &&
      !ref.read(shirtNumberAskStoreProvider).isDone(userId, _teamId);

  Future<void> _done(int userId) async {
    setState(() => _hidden = true);
    try {
      await ref.read(shirtNumberAskStoreProvider).markDone(userId, _teamId);
    } on Object {
      // Niet kunnen opslaan is niet erg: deze sessie blijft hij weg.
    }
  }

  Future<void> _pick(int userId) async {
    final l10n = AppLocalizations.of(context);
    final index = await showAppWheelPicker(
      context: context,
      labels: [for (var n = 1; n <= _numbers; n++) '$n'],
      initialIndex: 9,
    );
    if (index == null || !mounted) return;
    final number = index + 1;
    setState(() => _busy = true);
    final error = await ref
        .read(profileControllerProvider(_teamId).notifier)
        .setShirtNumber(number);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      unawaited(Haptics.error());
      showAppToast(
        context,
        title: l10n.errorGeneric,
        variant: AppToastVariant.error,
        closeLabel: l10n.close,
      );
      return;
    }
    unawaited(Haptics.success());
    await _done(userId);
    if (mounted) showPresenterNote(context, l10n.shirtAskSaved(number));
  }

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(meProvider).value?.user.id;
    if (!_eligible(userId)) return const SizedBox.shrink();
    final player = ref.watch(profileControllerProvider(_teamId)).value?.player;
    if (player == null || player.shirtNumber != null) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final firstName = player.name.trim().split(RegExp(r'\s+')).first;

    return Padding(
      key: const ValueKey('shirt-ask-card'),
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(
            AssistjeDesign.of(context).fieldCorner,
          ),
          border: Border.all(
            color: dark ? t.line : AssistjeDesign.ink,
            width: dark ? 1 : 1.5,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ExcludeSemantics(
              child: PresenterAvatar(presenter: Presenter.daan, size: 64),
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
                    onPressed: _busy ? null : () => _pick(userId!),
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
