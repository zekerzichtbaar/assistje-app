import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/deep_links/deep_link_mapper.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../settings/presentation/widgets/settings_ui.dart';
import '../application/onboarding_controller.dart';
import '../data/models/onboarding_models.dart';
import 'widgets/onboarding_step_row.dart';
import 'widgets/onboarding_ui.dart';

/// "Aan de slag" (`Pages/Onboarding/Index` in de PWA): de checklist van een
/// nog niet ingericht team, voor de trainer. Drie stappen (alleen de eerste
/// open stap heeft een knop), de eerste wedstrijd met hoeveel spelers al
/// reageerden, en "Naar de app" om af te ronden.
///
/// Een startpunt, geen slagboom: het scherm staat in het menu zolang
/// `onboarding_open` in `/me` aan staat; de app stuurt er niet automatisch
/// heen.
///
/// Licht (ronde zonder bord, in de stijl van het bord Profiel): 18 van de
/// kant, het team als kop (logo in een sticker, naam in Archivo Black), Daan
/// zegt hoe ver jullie zijn (de enige Daan op het scherm), sectiekoppen in
/// cond 14 inkt, de stappen in één kaart met stippellijnen en "Overslaan"
/// als witte stickerknop. Donker: zoals altijd.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  bool _completing = false;

  OnboardingController _controller(int teamId) =>
      ref.read(onboardingControllerProvider(teamId).notifier);

  Future<void> _refresh(int teamId) async {
    final error = await _controller(teamId).refresh();
    if (error != null && mounted) {
      showOnboardingError(
        context,
        AppLocalizations.of(context).onboardingLoadError,
        error,
      );
    }
  }

  /// Een webpad uit de checklist (`/players`, `/agenda`, `/events/412`) op
  /// het eigen scherm openen.
  void _open(String href) {
    final target = DeepLinkMapper.map(Uri.parse(href));
    if (target is OpenRoute) {
      unawaited(Haptics.light());
      unawaited(context.push(target.location));
    }
  }

  Future<void> _complete(int teamId) async {
    if (_completing) return;
    setState(() => _completing = true);
    unawaited(Haptics.light());
    final error = await _controller(teamId).complete();
    if (!mounted) return;
    setState(() => _completing = false);
    if (error != null) {
      showOnboardingError(
        context,
        AppLocalizations.of(context).onboardingCompleteFailed,
        error,
      );
      return;
    }
    unawaited(Haptics.success());
    context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(onboardingControllerProvider(teamId));
    final onboarding = async.value;
    final side = AssistjeDesign.of(context).dark ? 16.0 : 18.0;

    final List<Widget> body;
    if (onboarding != null) {
      body = _checklist(
        teamId,
        onboarding,
        logoUrl: membership.team.logoUrl,
        logoFills: membership.team.logoFills,
      );
    } else if (async.hasError) {
      body = [
        EmptyState(
          key: const ValueKey('onboarding-error'),
          icon: PhosphorIconsDuotone.warningCircle,
          title: l10n.onboardingLoadError,
          description: onboardingErrorText(l10n, async.error),
          action: PrimaryButton(
            key: const ValueKey('onboarding-retry'),
            label: l10n.retry,
            onPressed: () => _refresh(teamId),
          ),
        ),
      ];
    } else {
      body = const [
        SkeletonList(key: ValueKey('onboarding-loading'), count: 3),
      ];
    }

    // Titel in de topbar. Zelfde key als de placeholder: de shell-tests
    // lezen de schermtitel via `placeholder-title`.
    return ShellBar(
      title: l10n.navOnboarding,
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        key: const ValueKey('onboarding-screen'),
        body: AppRefresh(
          onRefresh: () => _refresh(teamId),
          padding: EdgeInsets.fromLTRB(
            side,
            ShellInsets.top(context),
            side,
            ShellInsets.bottom(context),
          ),
          slivers: [
            SliverToBoxAdapter(
              child: Reveal(
                // Nieuwe key zodra de data er is: dan fadet hij in.
                key: ValueKey(onboarding != null),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: body,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _checklist(
    int teamId,
    Onboarding onboarding, {
    String? logoUrl,
    bool logoFills = false,
  }) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final match = onboarding.nextMatch;
    final steps = onboarding.steps;
    final summary = onboarding.allDone
        ? l10n.onboardingAllDone
        : l10n.onboardingStepsLeft(onboarding.left);

    return [
      if (dark) ...[
        // Grote titel op de achtergrond, zoals iOS een scherm opent.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: t.surfaceHairline),
                ),
                clipBehavior: Clip.antiAlias,
                alignment: Alignment.center,
                child: logoUrl == null
                    ? AppIcon(
                        PhosphorIconsDuotone.rocket,
                        size: 32,
                        color: t.primary,
                      )
                    : Padding(
                        padding: EdgeInsets.all(logoFills ? 0 : 8),
                        child: NetworkLogo(
                          logoUrl,
                          fallback: AppIcon(
                            PhosphorIconsDuotone.rocket,
                            size: 32,
                            color: t.primary,
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.onboardingWelcome,
                      style: TextStyle(fontSize: 15, color: t.muted),
                    ),
                    Text(
                      onboarding.team.name,
                      key: const ValueKey('onboarding-team-name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 28,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        color: t.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            summary,
            key: const ValueKey('onboarding-summary'),
            style: TextStyle(fontSize: 15, height: 1.35, color: t.inkSoft),
          ),
        ),
      ] else ...[
        _BoardTeamHeader(
          name: onboarding.team.name,
          logoUrl: logoUrl,
          logoFills: logoFills,
        ),
        const SizedBox(height: 14),
        // Daan zegt hoe ver jullie zijn (stickervel, regel 6).
        DaanBubble(key: const ValueKey('onboarding-summary'), text: summary),
      ],
      _Caption(
        l10n.onboardingStepsCaption(onboarding.completed, steps.length),
        key: const ValueKey('onboarding-steps-caption'),
      ),
      AppCard(
        key: const ValueKey('onboarding-steps'),
        radius: dark ? AssistjeTokens.radiusXl : AssistjeDesign.cardRadius,
        padding: EdgeInsets.zero,
        // De kaart informeert; wat erin tikbaar is (de knop, een gedane
        // stap) zegt dat zelf.
        lifted: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, step) in steps.indexed)
              OnboardingStepRow(
                step: step,
                state: onboarding.stateOf(index),
                first: index == 0,
                scheduleRequest: step.key == 'schedule'
                    ? onboarding.scheduleRequest
                    : ScheduleRequestState.none,
                waiting: step.key == 'attendance' && match == null,
                onOpen: () => _open(step.href),
              ),
          ],
        ),
      ),
      if (match != null) ...[
        _Caption(l10n.onboardingFirstMatch),
        OnboardingMatchRow(
          match: match,
          moment: formatOnboardingMoment(match.startsAt),
          onTap: () => _open(AppRoutes.event(match.id)),
        ),
      ],
      SizedBox(height: dark ? 32 : 24),
      if (onboarding.allDone)
        if (dark)
          PrimaryButton(
            key: const ValueKey('onboarding-finish'),
            label: l10n.onboardingFinish,
            expand: true,
            loading: _completing,
            onPressed: () => _complete(teamId),
          )
        else
          SettingsSaveButton(
            key: const ValueKey('onboarding-finish'),
            label: l10n.onboardingFinish,
            loading: _completing,
            onPressed: () => _complete(teamId),
          )
      else if (dark)
        Center(
          child: TextButton(
            key: const ValueKey('onboarding-skip'),
            onPressed: _completing ? null : () => _complete(teamId),
            child: Text(
              l10n.onboardingSkip,
              style: TextStyle(
                fontSize: 15,
                color: t.muted,
                decoration: TextDecoration.underline,
                decorationColor: t.muted,
              ),
            ),
          ),
        )
      else
        // Licht: een witte stickerknop (tikbaar = schaduw), naast de
        // hoofdknop van een stap de tweede keus.
        SecondaryButton(
          key: const ValueKey('onboarding-skip'),
          label: l10n.onboardingSkip,
          expand: true,
          loading: _completing,
          onPressed: _completing ? null : () => _complete(teamId),
        ),
    ];
  }
}

/// De kop in licht, zoals de accountkop van het bord Profiel: het logo (of
/// de raket) in een witte sticker van 68 met inkrand, zonder schaduw (je
/// tikt er niet op), en ernaast "Welkom bij" met de teamnaam in Archivo
/// Black 22.
class _BoardTeamHeader extends StatelessWidget {
  const _BoardTeamHeader({
    required this.name,
    required this.logoUrl,
    required this.logoFills,
  });

  final String name;
  final String? logoUrl;
  final bool logoFills;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final logoUrl = this.logoUrl;
    const rocket = Glyph(GlyphName.rocket, size: 40);
    return Row(
      children: [
        Container(
          key: const ValueKey('onboarding-team-logo'),
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
            border: Border.all(
              color: AssistjeDesign.ink,
              width: AssistjeDesign.stickerBorder,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          alignment: Alignment.center,
          child: logoUrl == null
              ? rocket
              : Padding(
                  padding: EdgeInsets.all(logoFills ? 0 : 8),
                  child: NetworkLogo(logoUrl, fallback: rocket),
                ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.onboardingWelcome,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: t.inkSoft,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                name,
                key: const ValueKey('onboarding-team-name'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: DesignType.wide(fontSize: 22, height: 1.1, color: t.ink),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Kop boven een groep (`SectionCaption` in de PWA). Licht: de sectiekop
/// van het bord Profiel (cond 14 in inkt, 4 van de kant, 7 tot de kaart),
/// 14 onder het vorige blok; donker grijs 13.
class _Caption extends StatelessWidget {
  const _Caption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return Padding(
      padding: dark
          ? const EdgeInsets.fromLTRB(16, 28, 16, 6)
          : const EdgeInsets.fromLTRB(4, 18, 4, 7),
      child: Semantics(
        header: true,
        child: Text(
          text.toUpperCase(),
          style: dark
              ? TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.4,
                  color: t.muted,
                )
              : SettingsSection.boardTitleStyle(),
        ),
      ),
    );
  }
}
