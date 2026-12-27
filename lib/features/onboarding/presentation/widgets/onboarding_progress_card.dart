import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/models/team_membership.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../application/onboarding_controller.dart';
import '../../data/models/onboarding_models.dart';
import 'onboarding_ui.dart';

/// De voortgangskaart bovenaan de agenda: "Nog N stappen" met de
/// eerstvolgende actie uit de checklist. Tikken opent "Aan de slag"; het
/// kruisje haalt de stappen na een vraag voorgoed weg.
///
/// Alleen voor de trainer van een echt (geen demo-)team met open onboarding.
/// Laden, een laadfout of een checklist waarin alles al gedaan is: geen kaart.
/// De agenda wacht er nooit op.
///
/// Een tikbare sticker (schaduw 4, stickervel regel 2) met de tekening in een
/// crème vak met inkrand, de titel 700 16 en een inkt-pijltje.
class OnboardingProgressCard extends ConsumerWidget {
  const OnboardingProgressCard({super.key, required this.membership});

  final TeamMembership membership;

  /// Krijgt [membership] de kaart (en dus de checklist-call)?
  static bool appliesTo(TeamMembership membership) =>
      membership.isTrainer &&
      membership.onboardingOpen &&
      !membership.team.isDemo;

  /// Stil opnieuw laden (trekken om te verversen op de agenda).
  static Future<void> refresh(WidgetRef ref, TeamMembership membership) async {
    if (!appliesTo(membership)) return;
    await ref
        .read(onboardingControllerProvider(membership.team.id).notifier)
        .refresh();
  }

  /// De eerstvolgende actie, kort, voor de kaart.
  static String _nextAction(
    AppLocalizations l10n,
    Onboarding onboarding,
    OnboardingStep step,
  ) => switch (step.key) {
    'team' => l10n.onboardingCardNextTeam,
    'schedule' =>
      onboarding.scheduleRequest == ScheduleRequestState.available
          ? l10n.onboardingCardNextScheduleRequest
          : l10n.onboardingCardNextSchedule,
    'attendance' => l10n.onboardingCardNextAttendance,
    _ =>
      step.title.endsWith('.')
          ? step.title.substring(0, step.title.length - 1)
          : step.title,
  };

  /// The cross: gone for good, so it asks first and says where things are.
  Future<void> _dismiss(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    unawaited(Haptics.light());
    final ok = await showConfirmDialog(
      context,
      title: l10n.onboardingDismissTitle,
      message: l10n.onboardingDismissBody,
      confirmLabel: l10n.onboardingDismissConfirm,
      cancelLabel: l10n.cancel,
      cancelKey: const ValueKey('onboarding-dismiss-cancel'),
      confirmKey: const ValueKey('onboarding-dismiss-confirm'),
    );
    if (!ok || !context.mounted) return;
    final error = await ref
        .read(onboardingControllerProvider(membership.team.id).notifier)
        .complete();
    if (error != null && context.mounted) {
      showOnboardingError(context, l10n.onboardingDismissFailed, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!appliesTo(membership)) return const SizedBox.shrink();
    final onboarding = ref
        .watch(onboardingControllerProvider(membership.team.id))
        .value;
    if (onboarding == null || onboarding.steps.isEmpty || onboarding.allDone) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    final shared = ref.watch(teamLinkSharedProvider(membership.team.id));
    final step = onboarding.steps[onboarding.focusIndex(shared: shared)];
    final title = l10n.onboardingCardTitle(onboarding.left);
    final next = shared && step.key == 'team'
        ? l10n.onboardingCardWaiting
        : l10n.onboardingCardNext(_nextAction(l10n, onboarding, step));

    void open() {
      unawaited(Haptics.light());
      unawaited(context.push(AppRoutes.onboarding));
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        key: const ValueKey('onboarding-progress-card'),
        // The cross brings its own room at the top and on the right.
        padding: const EdgeInsets.fromLTRB(14, 4, 4, 14),
        onTap: open,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              key: const ValueKey('onboarding-progress-tile'),
              margin: const EdgeInsets.only(top: 10),
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: t.raised,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AssistjeDesign.ink,
                  width: AssistjeDesign.stickerBorder,
                ),
              ),
              alignment: Alignment.center,
              child: Glyph(onboardingStepGlyph(step.key), size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              // Inside the card, so it names the button and not a node beside it.
              child: Semantics(
                label: '$title. $next',
                excludeSemantics: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 10),
                    Text(
                      title,
                      key: const ValueKey('onboarding-progress-title'),
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                        color: t.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      next,
                      key: const ValueKey('onboarding-progress-next'),
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.3,
                        color: t.inkSoft,
                      ),
                    ),
                    const SizedBox(height: 8),
                    StickerProgressBar(
                      key: const ValueKey('onboarding-progress-bar'),
                      value: onboarding.completed / onboarding.steps.length,
                    ),
                  ],
                ),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  key: const ValueKey('onboarding-progress-dismiss'),
                  tooltip: l10n.onboardingDismiss,
                  onPressed: () => _dismiss(context, ref),
                  icon: PhosphorIcon(
                    PhosphorIconsBold.x,
                    size: 18,
                    color: t.muted,
                  ),
                ),
                const SizedBox(height: 8),
                PhosphorIcon(
                  PhosphorIconsBold.caretRight,
                  key: const ValueKey('onboarding-progress-chevron'),
                  size: 14,
                  color: t.ink,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
