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
/// eerstvolgende actie uit de checklist. Tikken opent "Aan de slag".
///
/// Alleen voor de trainer van een echt (geen demo-)team met open onboarding.
/// Laden, een laadfout of een checklist waarin alles al gedaan is: geen kaart.
/// De agenda wacht er nooit op.
///
/// Licht: een tikbare sticker (schaduw 4, stickervel regel 2) met de
/// tekening in een crème vak met inkrand, de titel 700 16 en een
/// inkt-pijltje. Donker: de kaart van altijd.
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
  static String nextAction(AppLocalizations l10n, Onboarding onboarding) {
    final step = onboarding.steps[onboarding.currentIndex];
    return switch (step.key) {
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
    final dark = AssistjeDesign.of(context).dark;
    final step = onboarding.steps[onboarding.currentIndex];
    final title = l10n.onboardingCardTitle(onboarding.left);
    final action = nextAction(l10n, onboarding);

    void open() {
      unawaited(Haptics.light());
      unawaited(context.push(AppRoutes.onboarding));
    }

    return Padding(
      padding: EdgeInsets.only(bottom: dark ? 12 : 14),
      child: Semantics(
        container: true,
        button: true,
        label: '$title. ${l10n.onboardingCardNext(action)}',
        onTap: open,
        excludeSemantics: true,
        child: AppCard(
          key: const ValueKey('onboarding-progress-card'),
          padding: dark
              ? const EdgeInsets.fromLTRB(14, 14, 12, 14)
              : const EdgeInsets.all(14),
          onTap: open,
          child: Row(
            children: [
              Container(
                key: const ValueKey('onboarding-progress-tile'),
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: t.raised,
                  borderRadius: BorderRadius.circular(
                    dark ? AssistjeTokens.radiusXl : 12,
                  ),
                  border: dark
                      ? null
                      : Border.all(
                          color: AssistjeDesign.ink,
                          width: AssistjeDesign.stickerBorder,
                        ),
                ),
                alignment: Alignment.center,
                child: Glyph(
                  onboardingStepGlyph(step.key),
                  size: dark ? 30 : 28,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      key: const ValueKey('onboarding-progress-title'),
                      style: TextStyle(
                        fontSize: 16,
                        height: dark ? null : 1.25,
                        fontWeight: dark ? FontWeight.w600 : FontWeight.w700,
                        color: t.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.onboardingCardNext(action),
                      key: const ValueKey('onboarding-progress-next'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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
              const SizedBox(width: 8),
              if (dark)
                PhosphorIcon(
                  PhosphorIconsRegular.caretRight,
                  size: 18,
                  color: t.muted,
                )
              else
                const PhosphorIcon(
                  PhosphorIconsBold.caretRight,
                  key: ValueKey('onboarding-progress-chevron'),
                  size: 14,
                  color: AssistjeDesign.ink,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
