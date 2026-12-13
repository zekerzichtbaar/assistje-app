import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/push/push_messaging.dart';
import '../../../core/push/push_prompt.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../application/onboarding_intro.dart';
import 'widgets/intro_frame.dart';
import 'widgets/intro_highlight.dart';
import 'widgets/intro_invite_step.dart';
import 'widgets/intro_notifications.dart';

/// De trainer-intro ([AppRoutes.intro]): schermvullend, direct na het
/// activeren van een nieuw team. Drie stappen: het team uitnodigen via de
/// teamlink, boetes & taken, opstelling & live. Heeft dit toestel nog niets
/// besloten over meldingen ([PushPrompt.shouldOffer]), dan sluit een
/// vierde stap af met uitleg en pas op "Meldingen aanzetten" de
/// systeemvraag.
///
/// "Later" staat altijd in beeld. Overslaan of afronden zet de intro op
/// gezien ([OnboardingIntroStore]) en gaat naar de agenda; de checklist
/// "Aan de slag" blijft daarbij gewoon open.
class OnboardingIntroScreen extends ConsumerStatefulWidget {
  const OnboardingIntroScreen({super.key});

  /// Stappen zonder de meldingen-stap.
  static const int baseStepCount = 3;

  @override
  ConsumerState<OnboardingIntroScreen> createState() =>
      _OnboardingIntroScreenState();
}

class _OnboardingIntroScreenState extends ConsumerState<OnboardingIntroScreen> {
  final _pages = PageController();
  int _page = 0;
  bool _leaving = false;

  /// Komt er een meldingen-stap? Pas bekend na een (snelle) asynchrone
  /// check; tot die tijd drie stappen en laadt de knop op de laatste.
  bool _offerPush = false;
  bool _checked = false;
  bool _asking = false;
  PushPermission? _pushResult;

  @override
  void initState() {
    super.initState();
    unawaited(_checkPush());
  }

  Future<void> _checkPush() async {
    final offer = await ref.read(pushPromptProvider).shouldOffer();
    if (!mounted) return;
    setState(() {
      _checked = true;
      _offerPush = offer;
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  int get _stepCount =>
      OnboardingIntroScreen.baseStepCount + (_offerPush ? 1 : 0);

  bool get _isLast => _page == _stepCount - 1;

  /// Op de meldingen-stap, nog zonder antwoord: de knop stelt de vraag.
  bool get _askNext => _offerPush && _isLast && _pushResult == null;

  Future<void> _askPush() async {
    if (_asking) return;
    setState(() => _asking = true);
    unawaited(Haptics.light());
    final result = await ref.read(pushPromptProvider).ask();
    if (!mounted) return;
    setState(() {
      _asking = false;
      _pushResult = result;
    });
  }

  void _next() {
    if (_isLast) {
      // Nog niet bekend of er een meldingen-stap volgt.
      if (!_checked) return;
      unawaited(_leave());
      return;
    }
    nextIntroPage(_pages);
  }

  /// Gezien zetten en naar de agenda (ook bij "Later").
  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    unawaited(Haptics.light());
    final user = ref.read(meProvider).value?.user;
    final membership = ref.read(currentMembershipProvider);
    if (user != null && membership != null) {
      try {
        await ref
            .read(onboardingIntroStoreProvider)
            .markSeen(user.id, membership.team.id);
      } on Object {
        // Niet kunnen opslaan is niet erg: deze sessie blijft hij weg
        // (in het geheugen), na een herstart zie je hem nog een keer.
      }
    }
    if (mounted) context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    final l10n = AppLocalizations.of(context);
    if (membership == null) return const SizedBox.shrink();

    final steps = <Widget>[
      IntroInviteStep(
        key: const ValueKey('intro-step-invite'),
        teamId: membership.team.id,
        teamName: membership.team.name,
        daan: l10n.introDaanInvite,
      ),
      IntroHighlight(
        key: const ValueKey('intro-step-fines'),
        icon: PhosphorIconsDuotone.coins,
        glyph: GlyphName.coins,
        daan: l10n.introDaanFines,
        tint: IntroTint.peach,
        title: l10n.introFinesTitle,
        body: l10n.introFinesBody,
        points: [
          IntroPoint(
            PhosphorIconsDuotone.piggyBank,
            l10n.introFinesPot,
            glyph: GlyphName.piggy,
          ),
          IntroPoint(
            PhosphorIconsDuotone.car,
            l10n.introFinesDuties,
            glyph: GlyphName.car,
          ),
          IntroPoint(
            PhosphorIconsDuotone.listChecks,
            l10n.introFinesReminders,
            glyph: GlyphName.clipboard,
          ),
        ],
      ),
      IntroHighlight(
        key: const ValueKey('intro-step-lineup'),
        icon: PhosphorIconsDuotone.strategy,
        glyph: GlyphName.tactics,
        // Opstelling en live horen bij de wedstrijd: veldgroen (regel 3,
        // de standaard).
        daan: l10n.introDaanLineup,
        title: l10n.introLineupTitle,
        body: l10n.introLineupBody,
        points: [
          IntroPoint(
            PhosphorIconsDuotone.soccerBall,
            l10n.introLineupField,
            glyph: sportGlyph(membership.team.sport) ?? GlyphName.football,
          ),
          IntroPoint(
            PhosphorIconsDuotone.broadcast,
            l10n.introLineupLive,
            glyph: GlyphName.timer,
          ),
          IntroPoint(
            PhosphorIconsDuotone.trophy,
            l10n.introLineupReport,
            glyph: GlyphName.trophy,
          ),
        ],
      ),
      if (_offerPush)
        IntroNotificationsStep(
          key: const ValueKey('intro-step-push'),
          result: _pushResult,
          daan: l10n.introDaanPush,
        ),
    ];

    // Terug (Android) telt als "Later".
    return IntroFrame(
      key: const ValueKey('intro-screen'),
      controller: _pages,
      page: _page,
      steps: steps,
      onPageChanged: (page) => setState(() => _page = page),
      onLeave: () => unawaited(_leave()),
      onNext: _next,
      busy: _isLast && !_checked,
      askPush: _askNext,
      asking: _asking,
      onAskPush: _askPush,
    );
  }
}
