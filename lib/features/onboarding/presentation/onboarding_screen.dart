import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/attribution/install_referrer.dart';
import '../../../core/deep_links/deep_link_mapper.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/models/team_membership.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../settings/presentation/widgets/settings_ui.dart';
import '../application/onboarding_controller.dart';
import '../application/onboarding_landing.dart';
import '../application/onboarding_source.dart';
import '../application/screen_tips.dart';
import '../data/models/onboarding_models.dart';
import 'widgets/onboarding_invite.dart';
import 'widgets/onboarding_schedule.dart';
import 'widgets/onboarding_source.dart';
import 'widgets/onboarding_step_row.dart';
import 'widgets/onboarding_ui.dart';

/// "Aan de slag" (`Pages/Onboarding/Index` in de PWA): de checklist van een
/// nog niet ingericht team, voor de trainer. Drie stappen, elk met een knop
/// (alleen die van de stap van nu valt op), en de eerste wedstrijd met hoeveel
/// spelers al reageerden. "Later, naar de app" laat de stappen in de agenda
/// staan; is alles gedaan, dan rondt "Naar de app" af. Stap 1 deelt de teamlink
/// hier zelf (WhatsApp, kopiëren, QR), stap 2 koppelt het programma of laat
/// het ons invoeren.
///
/// Een startpunt, geen slagboom: het scherm staat in het menu zolang
/// `onboarding_open` in `/me` aan staat. Een nieuwe trainer landt er na het
/// inloggen één keer vanzelf ([onboardingLandingRedirect]); dit scherm zet
/// dat bij openen op geland. Onderaan vraagt Daan één keer "Hoe ken je
/// Assistje?" ([OnboardingSourceQuestion]).
///
/// Opzet (ronde zonder bord, in de stijl van het bord Profiel): 18 van de kant,
/// het team als kop (logo in een sticker, naam in Archivo Black), Daan zegt hoe
/// ver jullie zijn (en onderaan eenmalig zijn vraag), sectiekoppen in cond 14 inkt,
/// de stappen in één kaart met stippellijnen en "Later" als witte
/// stickerknop.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  bool _completing = false;

  /// Vraagt Daan bij dit bezoek "Hoe ken je Assistje?"? Per team één keer
  /// bepaald, zodat zijn bedankje blijft staan nadat de vraag beantwoord is.
  final Map<int, bool> _askSource = {};

  @override
  void initState() {
    super.initState();
    unawaited(_markLanded());
  }

  bool _shouldAskSource(int userId, TeamMembership membership) {
    // Pas beslissen als de winkellink gelezen is: had die een bron, dan
    // vraagt Daan het niet. Na een herstart vanaf het codescherm is hij
    // misschien nog onderweg.
    if (!ref.watch(installReferrerProvider).hasValue) return false;
    return _askSource.putIfAbsent(membership.team.id, () {
      final source = ref.read(onboardingSourceProvider);
      // Een eerder antwoord dat door een netwerkfout bleef hangen.
      unawaited(source.sendPending(userId, membership.team.id));
      return source.shouldAsk(userId, membership);
    });
  }

  /// Hier geweest: de router stuurt je niet nog eens vanaf de agenda hierheen.
  Future<void> _markLanded() async {
    final user = ref.read(meProvider).value?.user;
    final membership = ref.read(currentMembershipProvider);
    if (user == null || membership == null) return;
    final landing = ref.read(onboardingLandingStoreProvider);
    final tips = ref.read(screenTipStoreProvider);
    // De eerste keer hier: een nieuwe trainer, die bij boetes en opstelling
    // eenmalig Daans uitleg krijgt.
    final first = !landing.isLanded(user.id, membership.team.id);
    try {
      await landing.markLanded(user.id, membership.team.id);
    } on Object {
      // Niet kunnen opslaan is niet erg: deze sessie telt het toch (in het
      // geheugen); na een herstart land je hier hooguit nog één keer.
    }
    if (!first) return;
    try {
      await tips.markNewTrainer(user.id, membership);
    } on Object {
      // Lukt opslaan niet, dan geen tips: niet erg.
    }
  }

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
    const side = 18.0;

    final List<Widget> body;
    if (onboarding != null) {
      body = _checklist(membership, onboarding);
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

  List<Widget> _checklist(TeamMembership membership, Onboarding onboarding) {
    final l10n = AppLocalizations.of(context);
    final teamId = membership.team.id;
    final userId = ref.read(meProvider).value?.user.id;

    final match = onboarding.nextMatch;
    final steps = onboarding.steps;
    // Counts until the first player joins.
    final shared = ref.watch(teamLinkSharedProvider(teamId));
    final currentKey = onboarding.allDone
        ? null
        : steps[onboarding.focusIndex(shared: shared)].key;
    // Daan zegt wat nu de bedoeling is; bij de laatste stap hoe ver jullie
    // zijn.
    final summary = switch (currentKey) {
      null => l10n.onboardingAllDone,
      'team' => shared ? l10n.onboardingShared : l10n.onboardingDaanTeam,
      'schedule' => l10n.onboardingDaanSchedule,
      _ => l10n.onboardingStepsLeft(onboarding.left),
    };

    return [
      ...[
        _BoardTeamHeader(
          name: onboarding.team.name,
          logoUrl: membership.team.logoUrl,
          logoFills: membership.team.logoFills,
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
        radius: AssistjeDesign.cardRadius,
        padding: EdgeInsets.zero,
        // De kaart informeert; wat erin tikbaar is (de knop, een gedane
        // stap) zegt dat zelf.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, step) in steps.indexed)
              OnboardingStepRow(
                step: step,
                state: onboarding.stateOf(index, shared: shared),
                first: index == 0,
                scheduleRequest: step.key == 'schedule'
                    ? onboarding.scheduleRequest
                    : ScheduleRequestState.none,
                waiting: step.key == 'attendance' && match == null,
                shared: step.key == 'team' && shared,
                onOpen: () => _open(step.href),
                action: switch (step.key) {
                  'team' => OnboardingInvite(
                    teamId: teamId,
                    primary: currentKey == 'team' && !shared,
                    teamName: onboarding.team.name.isEmpty
                        ? membership.team.name
                        : onboarding.team.name,
                  ),
                  'schedule' => OnboardingSchedule(
                    membership: membership,
                    primary: currentKey == 'schedule',
                    request: onboarding.scheduleRequest,
                    onChanged: () => _refresh(teamId),
                  ),
                  _ => null,
                },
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
      if (userId != null && _shouldAskSource(userId, membership))
        OnboardingSourceQuestion(
          key: ValueKey('onboarding-source-$teamId'),
          userId: userId,
          teamId: teamId,
        ),
      const SizedBox(height: 24),
      if (onboarding.allDone)
        SettingsSaveButton(
          key: const ValueKey('onboarding-finish'),
          label: l10n.onboardingFinish,
          loading: _completing,
          onPressed: () => _complete(teamId),
        )
      else
        SecondaryButton(
          key: const ValueKey('onboarding-later'),
          label: l10n.onboardingLater,
          expand: true,
          // Not finished: the steps stay on the agenda and under "Meer".
          onPressed: () => context.go(AppRoutes.home),
        ),
    ];
  }
}

/// De kop, zoals de accountkop van het bord Profiel: het logo (of de raket) in
/// een witte sticker van 68 met inkrand, zonder schaduw (je tikt er niet op),
/// en ernaast "Welkom bij" met de teamnaam in Archivo Black 22.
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
                maxLines: fitLines(context, 2),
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

/// Kop boven een groep (`SectionCaption` in de PWA). De sectiekop van het bord
/// Profiel (cond 14 in inkt, 4 van de kant, 7 tot de kaart), 14 onder het
/// vorige blok.
class _Caption extends StatelessWidget {
  const _Caption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 7),
      child: Semantics(
        container: true,
        header: true,
        child: Text(
          text.toUpperCase(),
          style: SettingsSection.boardTitleStyle(context),
        ),
      ),
    );
  }
}
