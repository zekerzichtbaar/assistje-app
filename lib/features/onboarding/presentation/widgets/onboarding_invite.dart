import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../player_management/application/share_service.dart';
import '../../../player_management/application/teamlink_controller.dart';
import '../../../player_management/data/models/player_management_models.dart';
import '../../../player_management/presentation/widgets/pm_ui.dart';
import '../../../teamlink/presentation/widgets/teamlink_qr_sheet.dart';
import '../../application/onboarding_controller.dart';
import 'intro_notifications.dart';

/// Stap 1 van "Aan de slag" (de `team`-stap): het team uitnodigen met de
/// teamlink. Delen (het deelmenu, met WhatsApp bovenaan bij de meeste
/// trainers), kopiëren en de QR-code.
///
/// Na delen of kopiëren vraagt Daan eenmalig om meldingen ([offerPush]):
/// dan hoort de trainer het meteen als iemand meedoet.
///
/// Geen werkende link (nog nooit gemaakt, verlopen of ingetrokken)? Dan legt
/// Daan dat uit, met een knop om er een te maken. Laden mislukt → in gewone
/// taal, met opnieuw proberen; geen rood vlak.
class OnboardingInvite extends ConsumerStatefulWidget {
  const OnboardingInvite({
    super.key,
    required this.teamId,
    required this.teamName,
    this.primary = true,
  });

  final int teamId;
  final String teamName;

  /// Is this the step to do now? Otherwise its button does not stand out.
  final bool primary;

  @override
  ConsumerState<OnboardingInvite> createState() => _OnboardingInviteState();
}

class _OnboardingInviteState extends ConsumerState<OnboardingInvite> {
  final _shareKey = GlobalKey();
  bool _busy = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  TeamLinkController get _controller =>
      ref.read(teamLinkControllerProvider(widget.teamId).notifier);

  Future<void> _retry() async {
    final error = await _controller.refresh();
    if (error != null && mounted) {
      showPmError(context, _l10n.pmTlLoadError, error);
    }
  }

  Future<void> _create() async {
    if (_busy) return;
    final l10n = _l10n;
    setState(() => _busy = true);
    final error = await _controller.create();
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) showPmError(context, l10n.pmActionFailed, error);
  }

  Future<void> _share(String message) async {
    unawaited(Haptics.light());
    final l10n = _l10n;
    final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
    final origin = box == null || !box.hasSize
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    final bool shared;
    try {
      shared = await ref
          .read(shareServiceProvider)
          .share(
            message,
            subject: l10n.pmTlInviteSubject(widget.teamName),
            origin: origin,
          );
    } on Object catch (error) {
      if (mounted) showPmError(context, l10n.pmActionFailed, error);
      return;
    }
    // Closed without choosing: nothing was shared.
    if (!shared || !mounted) return;
    await ref.read(teamLinkSharedProvider(widget.teamId).notifier).set(true);
    await _offerPush();
  }

  Future<void> _copy(String message) async {
    final l10n = _l10n;
    await ref.read(shareServiceProvider).copy(message);
    if (!mounted) return;
    showPmSuccess(context, l10n.pmTlCopied, message: l10n.pmTlCopiedMessage);
    await _offerPush();
  }

  /// Gedeeld of gekopieerd: het moment om om meldingen te vragen.
  Future<void> _offerPush() async {
    if (!mounted) return;
    await offerPush(context, ref, daan: _l10n.onboardingPushDaan);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n;
    final t = AssistjeTokens.of(context);
    final async = ref.watch(teamLinkControllerProvider(widget.teamId));
    final overview = async.value;

    if (overview != null) return _actions(overview, t);
    if (async.hasError) {
      return Column(
        key: const ValueKey('onboarding-invite-error'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${l10n.onboardingInviteLoadError} '
            '${pmErrorText(l10n, async.error)}',
            style: _noteStyle(t),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            key: const ValueKey('onboarding-invite-retry'),
            label: l10n.retry,
            expand: true,
            onPressed: _retry,
          ),
        ],
      );
    }
    return const Skeleton(
      key: ValueKey('onboarding-invite-loading'),
      height: _actionsHeight,
      radius: AssistjeDesign.buttonRadius,
    );
  }

  /// Ongeveer de hoogte van de knoppen, voor het laadblok.
  static const double _actionsHeight = 112;

  static TextStyle _noteStyle(AssistjeTokens t) =>
      TextStyle(fontSize: 14, height: 1.35, color: t.inkSoft);

  Widget _actions(TeamLinkOverview overview, AssistjeTokens t) {
    final l10n = _l10n;
    final link = overview.link;

    if (link == null) {
      final revoked = overview.linkState == TeamLinkState.revoked;
      return Column(
        key: ValueKey('onboarding-invite-${revoked ? 'revoked' : 'no-link'}'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            revoked
                ? l10n.onboardingInviteRevoked
                : l10n.onboardingInviteNoLink,
            style: _noteStyle(t),
          ),
          const SizedBox(height: 12),
          _tall(
            PrimaryButton(
              key: const ValueKey('onboarding-invite-create'),
              label: l10n.onboardingInviteCreate,
              expand: true,
              loading: _busy,
              icon: const PhosphorIcon(PhosphorIconsBold.linkSimple, size: 18),
              onPressed: _busy ? null : _create,
            ),
          ),
        ],
      );
    }

    final message = l10n.pmTlInviteMessage(widget.teamName, link.url);
    const shareIcon = PhosphorIcon(PhosphorIconsBold.shareNetwork, size: 20);
    const buttonKey = ValueKey('onboarding-invite-share');
    return Column(
      key: const ValueKey('onboarding-invite-active'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // De knop zelf is het anker van het deelmenu op de iPad.
        KeyedSubtree(
          key: _shareKey,
          child: _tall(
            widget.primary
                ? PrimaryButton(
                    key: buttonKey,
                    label: l10n.onboardingInviteShare,
                    expand: true,
                    icon: shareIcon,
                    onPressed: () => _share(message),
                  )
                : SecondaryButton(
                    key: buttonKey,
                    label: l10n.onboardingInviteShare,
                    expand: true,
                    icon: shareIcon,
                    onPressed: () => _share(message),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        // Bij grote tekst passen twee knoppen niet naast elkaar.
        LayoutBuilder(
          builder: (context, constraints) {
            final copy = SecondaryButton(
              key: const ValueKey('onboarding-invite-copy'),
              label: l10n.onboardingInviteCopy,
              expand: true,
              icon: const PhosphorIcon(PhosphorIconsBold.copy, size: 18),
              onPressed: () => _copy(message),
            );
            final qr = SecondaryButton(
              key: const ValueKey('onboarding-invite-qr'),
              label: l10n.onboardingInviteQr,
              expand: true,
              icon: const PhosphorIcon(PhosphorIconsBold.qrCode, size: 18),
              onPressed: () => showTeamLinkQrSheet(
                context,
                url: link.url,
                teamName: widget.teamName,
              ),
            );
            final scale = MediaQuery.textScalerOf(context).scale(1);
            if (scale > 1.5 || constraints.maxWidth < 260) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [copy, const SizedBox(height: 10), qr],
              );
            }
            return Row(
              children: [
                Expanded(child: copy),
                const SizedBox(width: 10),
                Expanded(child: qr),
              ],
            );
          },
        ),
      ],
    );
  }

  /// De hoofdactie van de stap: 52 hoog, zoals de hoofdknop van een sheet.
  static Widget _tall(Widget button) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 52),
    child: button,
  );
}
