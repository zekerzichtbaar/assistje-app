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
import 'intro_highlight.dart';

/// Stap 1 van de trainer-intro: het team uitnodigen met de teamlink. Delen
/// (het deelmenu, met WhatsApp bovenaan bij de meeste trainers), kopiëren
/// en de QR-code; met uitleg hoe het werkt.
///
/// Geen werkende link (nog nooit gemaakt, verlopen of ingetrokken)? Dan een
/// knop om er een te maken. Laden mislukt → foutmelding met opnieuw.
class IntroInviteStep extends ConsumerStatefulWidget {
  const IntroInviteStep({
    super.key,
    required this.teamId,
    required this.teamName,
    this.daan,
  });

  final int teamId;
  final String teamName;

  /// Zie [IntroBadge.daan].
  final String? daan;

  @override
  ConsumerState<IntroInviteStep> createState() => _IntroInviteStepState();
}

class _IntroInviteStepState extends ConsumerState<IntroInviteStep>
    with AutomaticKeepAliveClientMixin {
  final _shareKey = GlobalKey();
  bool _busy = false;

  // De teamlink blijft geladen als je terugbladert.
  @override
  bool get wantKeepAlive => true;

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
    try {
      await ref
          .read(shareServiceProvider)
          .share(
            message,
            subject: l10n.pmTlInviteSubject(widget.teamName),
            origin: origin,
          );
    } on Object catch (error) {
      if (mounted) showPmError(context, l10n.pmActionFailed, error);
    }
  }

  Future<void> _copy(String message) async {
    final l10n = _l10n;
    await ref.read(shareServiceProvider).copy(message);
    if (!mounted) return;
    showPmSuccess(context, l10n.pmTlCopied, message: l10n.pmTlCopiedMessage);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = _l10n;
    final t = AssistjeTokens.of(context);
    final async = ref.watch(teamLinkControllerProvider(widget.teamId));
    final overview = async.value;

    final Widget action;
    if (overview != null) {
      action = _actions(overview);
    } else if (async.hasError) {
      action = AppCard(
        key: const ValueKey('intro-invite-error'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.pmTlLoadError,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: t.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              pmErrorText(l10n, async.error),
              style: TextStyle(fontSize: 14, color: t.muted),
            ),
            const SizedBox(height: 12),
            SecondaryButton(
              key: const ValueKey('intro-invite-retry'),
              label: l10n.retry,
              expand: true,
              onPressed: _retry,
            ),
          ],
        ),
      );
    } else {
      action = const Skeleton(
        key: ValueKey('intro-invite-loading'),
        height: 112,
        radius: AssistjeTokens.radius2xl,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      children: [
        IntroBadge(
          icon: PhosphorIconsDuotone.usersThree,
          glyph: GlyphName.team,
          daan: widget.daan,
        ),
        const SizedBox(height: 22),
        IntroHeading(
          title: l10n.introInviteTitle,
          body: l10n.introInviteBody,
          withDaan: widget.daan != null,
        ),
        const SizedBox(height: 22),
        action,
        const SizedBox(height: 16),
        _HowItWorks(
          steps: [
            l10n.introInviteHow1,
            l10n.introInviteHow2,
            l10n.introInviteHow3,
          ],
        ),
        const SizedBox(height: 16),
        Text(
          l10n.introInviteLater,
          style: TextStyle(fontSize: 13, color: t.muted),
        ),
      ],
    );
  }

  Widget _actions(TeamLinkOverview overview) {
    final l10n = _l10n;
    final t = AssistjeTokens.of(context);
    final link = overview.link;

    if (link == null) {
      final revoked = overview.linkState == TeamLinkState.revoked;
      return AppCard(
        key: ValueKey('intro-invite-${revoked ? 'revoked' : 'no-link'}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              revoked ? l10n.introInviteRevoked : l10n.introInviteNoLink,
              style: TextStyle(fontSize: 14, height: 1.35, color: t.inkSoft),
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              key: const ValueKey('intro-invite-create'),
              label: l10n.introInviteCreate,
              expand: true,
              loading: _busy,
              icon: const PhosphorIcon(PhosphorIconsBold.linkSimple, size: 18),
              onPressed: _busy ? null : _create,
            ),
          ],
        ),
      );
    }

    final message = l10n.pmTlInviteMessage(widget.teamName, link.url);
    return Column(
      key: const ValueKey('intro-invite-active'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // De knop zelf is het anker van het deelmenu op de iPad.
        KeyedSubtree(
          key: _shareKey,
          child: PrimaryButton(
            key: const ValueKey('intro-invite-share'),
            label: l10n.introInviteShare,
            expand: true,
            icon: const PhosphorIcon(PhosphorIconsBold.whatsappLogo, size: 20),
            onPressed: () => _share(message),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: SecondaryButton(
                key: const ValueKey('intro-invite-copy'),
                label: l10n.introInviteCopy,
                expand: true,
                icon: const PhosphorIcon(PhosphorIconsBold.copy, size: 18),
                onPressed: () => _copy(message),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SecondaryButton(
                key: const ValueKey('intro-invite-qr'),
                label: l10n.introInviteQr,
                expand: true,
                icon: const PhosphorIcon(PhosphorIconsBold.qrCode, size: 18),
                onPressed: () => showTeamLinkQrSheet(
                  context,
                  url: link.url,
                  teamName: widget.teamName,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// "Zo werkt het": drie genummerde regels.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks({required this.steps});

  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);
    if (AssistjeDesign.isNextOf(context)) return _next(context, t, l10n);
    return AppCard(
      key: const ValueKey('intro-invite-how'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.introInviteHowTitle,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: t.ink,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: t.primary,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: t.primaryContrast,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      steps[i],
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        color: t.ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Nieuwe stijl: een stickerkaart, de cijfers in gele rondjes met een
  /// inkring en de kop in de smalle letter.
  Widget _next(BuildContext context, AssistjeTokens t, AppLocalizations l10n) =>
      IntroStickerCard(
        key: const ValueKey('intro-invite-how'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.introInviteHowTitle.toUpperCase(),
              style: DesignType.cond(
                fontSize: 13,
                color: t.ink,
                height: 1,
                letterSpacing: 13 * 0.1,
              ),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < steps.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              Row(
                children: [
                  IntroDisc(
                    color: AssistjeDesign.sun,
                    size: 28,
                    child: Text(
                      '${i + 1}',
                      style: DesignType.cond(
                        fontSize: 15,
                        color: AssistjeDesign.ink,
                        height: 1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      steps[i],
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                        color: t.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
}
