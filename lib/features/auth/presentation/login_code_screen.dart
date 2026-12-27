import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/widgets/sticker_icon_button.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'widgets/door_board.dart';
import 'widgets/login_code_card.dart';

export 'widgets/login_code_card.dart' show LoginCodeFormatter, loginCodeLength;

/// Stap 2: de zescijferige code uit de mail ([LoginCodeCard]).
///
/// De server stuurt alleen een code naar een bekend adres (en zegt niet of
/// het adres bestaat). Wie nog in geen team zit, wacht dus vergeefs: daarom
/// zegt Daan onderaan hoe je dan wél binnenkomt.
class LoginCodeScreen extends ConsumerWidget {
  const LoginCodeScreen({required this.email, super.key});

  final String email;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final auth = ref.read(authControllerProvider.notifier);
    void back() =>
        context.goNamed(AppRoutes.loginName, queryParameters: {'email': email});
    return DoorBoardScaffold(
      onBack: back,
      leading: StickerIconButton(
        tapKey: const Key('login-code-back'),
        label: l10n.shellBack,
        haptic: false,
        onTap: back,
        icon: const PhosphorIcon(
          PhosphorIconsBold.caretLeft,
          size: 20,
          color: AssistjeDesign.ink,
        ),
      ),
      // Het logo ligt op de middenstip, als de bal bij de aftrap.
      hero: const DoorBoardHero(compact: true),
      heroTop: DoorFieldPainter.centerY - DoorBoardHero.compactBadgeSize / 2,
      card: LoginCodeCard(
        intro: [
          DoorBoardHeading(title: l10n.loginCodeHeadline),
          DoorBoardNote(text: l10n.loginCodeIntro(email)),
        ],
        onSubmit: (code) => auth.signInWithCode(email: email, code: code),
        onResend: () => auth.requestCode(email),
        helpText: l10n.loginCodeNoAccount,
        helpLinks: [
          DoorBoardLink(
            key: const Key('login-code-teamlink'),
            label: l10n.loginTeamLink,
            onPressed: () => context.push(AppRoutes.pasteLink),
          ),
          DoorBoardLink(
            key: const Key('login-code-signup'),
            label: l10n.loginCodeCreateTeam,
            onPressed: () => context.go(AppRoutes.signup),
          ),
        ],
      ),
    );
  }
}
