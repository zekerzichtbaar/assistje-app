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

/// De voortgangskaart bovenaan de agenda: "Nog N stappen" met de
/// eerstvolgende actie uit de checklist. Tikken opent "Aan de slag".
///
/// Alleen voor de trainer van een echt (geen demo-)team met open onboarding.
/// Laden, een laadfout of een checklist waarin alles al gedaan is: geen kaart.
/// De agenda wacht er nooit op.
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

  static IconData _icon(String key) => switch (key) {
    'team' => PhosphorIconsDuotone.usersThree,
    'attendance' => PhosphorIconsDuotone.flagCheckered,
    _ => PhosphorIconsDuotone.calendarPlus,
  };

  /// De getekende versie van [_icon] (nieuwe stijl).
  static GlyphName _glyph(String key) => switch (key) {
    'team' => GlyphName.team,
    'attendance' => GlyphName.flag,
    _ => GlyphName.calendarPlus,
  };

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
    final next = AssistjeDesign.isNextOf(context);
    final step = onboarding.steps[onboarding.currentIndex];
    final title = l10n.onboardingCardTitle(onboarding.left);
    final action = nextAction(l10n, onboarding);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        button: true,
        label: '$title. ${l10n.onboardingCardNext(action)}',
        excludeSemantics: true,
        child: AppCard(
          key: const ValueKey('onboarding-progress-card'),
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          onTap: () {
            unawaited(Haptics.light());
            unawaited(context.push(AppRoutes.onboarding));
          },
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: next ? t.raised : t.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
                ),
                alignment: Alignment.center,
                child: next
                    ? Glyph(_glyph(step.key), size: 30)
                    : PhosphorIcon(_icon(step.key), size: 24, color: t.primary),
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
                        fontWeight: FontWeight.w600,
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
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        key: const ValueKey('onboarding-progress-bar'),
                        value: onboarding.completed / onboarding.steps.length,
                        minHeight: 4,
                        backgroundColor: t.raised,
                        color: t.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PhosphorIcon(
                PhosphorIconsRegular.caretRight,
                size: 18,
                color: t.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
