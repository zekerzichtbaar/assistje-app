import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/deep_links/deep_link_handler.dart';
import '../../../core/deep_links/deep_link_mapper.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/widgets/sticker_icon_button.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/widgets/door_board.dart';
import '../../auth/presentation/widgets/login_code_card.dart';
import '../../join/presentation/widgets/join_board.dart';
import '../application/pending_signup.dart';
import '../application/signup_controller.dart';

/// Na het aanmelden (uitgelogd): de code uit de welkomstmail invullen, in de
/// app ([AppRoutes.signupCode]). Adres en team komen uit de lopende
/// aanmelding ([pendingSignupProvider]), zodat dit scherm terugkomt na een
/// uitstapje naar Mail of een herstart van de app.
///
/// Een geldige code logt in en opent "Aan de slag" van het nieuwe team,
/// net als de link uit de mail (het team van het subdomein). Die link blijft werken als reserve,
/// bijvoorbeeld op de laptop; ook dan ruimt de lopende aanmelding zichzelf op.
class SignupCodeScreen extends ConsumerStatefulWidget {
  const SignupCodeScreen({super.key});

  @override
  ConsumerState<SignupCodeScreen> createState() => _SignupCodeScreenState();
}

class _SignupCodeScreenState extends ConsumerState<SignupCodeScreen> {
  /// De laatst bekende aanmelding: na het inloggen wordt hij opgeruimd
  /// terwijl dit scherm nog even staat, tot de router doorstuurt.
  PendingSignup? _pending;

  /// De route voor na het inloggen, zolang de code nog niet geslaagd is.
  OpenRoute? _target;

  Future<void> _submit(PendingSignup pending, String code) async {
    // Op "Aan de slag" van het nieuwe team, net als de link uit de
    // welkomstmail (die opent het team op home, en de router stuurt een
    // nieuwe trainer van daar naar onboarding). Al vóór het inloggen gezet:
    // de router speelt hem af zodra je ingelogd bent.
    final handler = ref.read(deepLinkHandlerProvider);
    if (pending.teamSlug.isNotEmpty) {
      final target = OpenRoute(
        AppRoutes.onboarding,
        teamSlug: pending.teamSlug,
      );
      _target = target;
      handler.openAfterSignIn(target);
    }
    try {
      await ref
          .read(authControllerProvider.notifier)
          .signInWithCode(email: pending.email, code: code);
    } on Object {
      // Foute of verlopen code: een latere login komt hier niet op uit.
      _forgetTarget(handler);
      rethrow;
    }
  }

  void _forgetTarget(DeepLinkHandler handler) {
    final target = _target;
    if (target != null) handler.forgetAfterSignIn(target);
    _target = null;
  }

  void _leave() {
    _forgetTarget(ref.read(deepLinkHandlerProvider));
    // The team is there: one tap on login sends a new code to this address.
    final email = ref.read(pendingSignupProvider)?.email;
    unawaited(ref.read(pendingSignupProvider.notifier).clear());
    context.goNamed(AppRoutes.loginName, queryParameters: {'email': ?email});
  }

  /// De wachttijd voor "Stuur een nieuwe code" loopt vanaf het versturen
  /// van de aanmelding, ook als de app intussen herstartte.
  Duration _initialCooldown(PendingSignup pending) {
    final elapsed = ref
        .read(pendingSignupClockProvider)()
        .difference(pending.savedAt);
    final left = loginCodeResendCooldown - elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pending = ref.watch(pendingSignupProvider) ?? _pending;
    _pending = pending;

    return DoorBoardScaffold(
      onBack: _leave,
      leading: StickerIconButton(
        tapKey: const Key('signup-code-back'),
        label: l10n.shellBack,
        haptic: false,
        onTap: _leave,
        icon: const PhosphorIcon(
          PhosphorIconsBold.caretLeft,
          size: 20,
          color: AssistjeDesign.ink,
        ),
      ),
      hero: const DoorBoardHero(compact: true),
      heroTop: DoorFieldPainter.centerY - DoorBoardHero.compactBadgeSize / 2,
      card: pending == null
          // Alleen heel even: zonder lopende aanmelding stuurt de router door.
          ? const DoorBoardCard(children: [])
          : LoginCodeCard(
              key: const ValueKey('signup-code'),
              initialCooldown: _initialCooldown(pending),
              intro: [
                DoorBoardHeading(
                  title: pending.already
                      ? l10n.signupSentAlreadyTitle(pending.teamName)
                      : l10n.signupSentTitle(pending.teamName),
                ),
                // Daan zegt wat er nu gebeurt, en waar je kijkt als er
                // niets komt.
                DoorBoardNote(
                  key: const ValueKey('signup-daan'),
                  text:
                      '${pending.already ? l10n.signupCodeDaanAlready : l10n.signupCodeDaan} '
                      '${l10n.signupSentFootnote}',
                ),
                // Alleen informerend: crème zonder schaduw.
                JoinBoardPanel(
                  key: const Key('signup-code-email'),
                  child: Text(pending.email, textAlign: TextAlign.center),
                ),
              ],
              onSubmit: (code) => _submit(pending, code),
              onResend: () => ref
                  .read(signupFlowProvider)
                  .requestLoginCode(
                    email: pending.email,
                    teamSlug: pending.teamSlug,
                  ),
            ),
    );
  }
}
