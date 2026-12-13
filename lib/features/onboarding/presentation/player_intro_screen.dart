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
import '../application/player_intro.dart';
import 'widgets/intro_frame.dart';
import 'widgets/intro_highlight.dart';
import 'widgets/intro_notifications.dart';

/// De speler-intro ([AppRoutes.playerIntro]): eenmalig, direct nadat een
/// speler via de teamlink of een uitnodiging lid werd. Eerst hoe je je aan-
/// of afmeldt, daarna (alleen als dit toestel nog niets besloot,
/// [PushPrompt.shouldOffer]) de meldingen-stap met uitleg en pas op
/// "Meldingen aanzetten" de systeemvraag. Valt er niets te vragen, dan is
/// het één scherm.
///
/// "Later" staat altijd in beeld; Android-terug telt als "Later". Verlaten
/// zet de intro op gezien ([PlayerIntroStore]) en gaat naar de agenda.
class PlayerIntroScreen extends ConsumerStatefulWidget {
  const PlayerIntroScreen({super.key});

  @override
  ConsumerState<PlayerIntroScreen> createState() => _PlayerIntroScreenState();
}

class _PlayerIntroScreenState extends ConsumerState<PlayerIntroScreen> {
  final _pages = PageController();
  int _page = 0;
  bool _leaving = false;

  /// Komt er een meldingen-stap? Tot de (snelle) check klaar is wacht de
  /// knop, anders zou hij heel even "Naar de app" zijn.
  bool _checked = false;
  bool _offerPush = false;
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

  int get _stepCount => _offerPush ? 2 : 1;

  bool get _isLast => _page == _stepCount - 1;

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
    if (!_checked) return;
    if (_isLast) {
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
            .read(playerIntroStoreProvider)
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

    final welcome = l10n.playerIntroRsvpBody(membership.team.name);
    final steps = <Widget>[
      // Daan heet de speler welkom en legt uit (regel 6); aanwezig is
      // veldgroen (regel 3).
      IntroHighlight(
        key: const ValueKey('player-intro-step-rsvp'),
        icon: PhosphorIconsDuotone.calendarCheck,
        glyph: GlyphName.agenda,
        daan: welcome,
        title: l10n.playerIntroRsvpTitle,
        body: welcome,
        points: [
          IntroPoint(
            PhosphorIconsDuotone.handTap,
            l10n.playerIntroRsvpTap,
            glyph: GlyphName.done,
          ),
          IntroPoint(
            PhosphorIconsDuotone.arrowsClockwise,
            l10n.playerIntroRsvpChange,
            glyph: GlyphName.shuffle,
          ),
          IntroPoint(
            PhosphorIconsDuotone.airplaneTilt,
            l10n.playerIntroRsvpVacation,
            glyph: GlyphName.vacation,
          ),
        ],
      ),
      if (_offerPush)
        IntroNotificationsStep(
          key: const ValueKey('player-intro-step-push'),
          result: _pushResult,
        ),
    ];

    return IntroFrame(
      key: const ValueKey('player-intro-screen'),
      controller: _pages,
      page: _page,
      steps: steps,
      onPageChanged: (page) => setState(() => _page = page),
      onLeave: () => unawaited(_leave()),
      onNext: _next,
      busy: !_checked,
      askPush: _askNext,
      asking: _asking,
      onAskPush: _askPush,
    );
  }
}
