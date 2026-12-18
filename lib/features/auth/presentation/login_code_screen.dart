import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/widgets/sticker_icon_button.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'login_screen.dart' show teamLinkFromClipboard;
import 'widgets/door_board.dart';
import 'widgets/login_code_card.dart';

export 'widgets/login_code_card.dart' show LoginCodeFormatter, loginCodeLength;

/// Stap 2: de zescijferige code uit de mail ([LoginCodeCard]).
///
/// De server stuurt alleen een code naar een bekend adres (en zegt niet of
/// het adres bestaat). Wie nog in geen team zit, wacht dus vergeefs: daarom
/// zegt Daan onderaan hoe je dan wél binnenkomt.
class LoginCodeScreen extends ConsumerStatefulWidget {
  const LoginCodeScreen({required this.email, super.key});

  final String email;

  @override
  ConsumerState<LoginCodeScreen> createState() => _LoginCodeScreenState();
}

class _LoginCodeScreenState extends ConsumerState<LoginCodeScreen> {
  bool _teamLinkMissing = false;

  /// "Geen code gekregen?" is opengeklapt.
  bool _help = false;

  Future<void> _pasteTeamLink() async {
    final token = await teamLinkFromClipboard();
    if (!mounted) return;
    if (token == null) {
      setState(() => _teamLinkMissing = true);
      return;
    }
    context.go(AppRoutes.joinLink(token));
  }

  Widget _helpBlock(AppLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DoorBoardNote(
        key: const Key('login-code-no-account'),
        text: _teamLinkMissing
            ? l10n.loginTeamLinkMissing
            : l10n.loginCodeNoAccount,
        error: _teamLinkMissing,
      ),
      const SizedBox(height: DoorBoardCard.gap),
      DoorBoardLink(
        key: const Key('login-code-teamlink'),
        label: l10n.loginTeamLink,
        onPressed: _pasteTeamLink,
      ),
      DoorBoardLink(
        key: const Key('login-code-signup'),
        label: l10n.loginCodeCreateTeam,
        onPressed: () => context.go(AppRoutes.signup),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = ref.read(authControllerProvider.notifier);
    final email = widget.email;
    return DoorBoardScaffold(
      leading: StickerIconButton(
        tapKey: const Key('login-code-back'),
        label: l10n.shellBack,
        haptic: false,
        onTap: () => context.goNamed(AppRoutes.loginName),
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
        onOtherEmail: () => context.goNamed(AppRoutes.loginName),
        // De link past naast "Ander e-mailadres", dus dicht is de kaart
        // even hoog als de andere codeschermen; de uitleg komt na een tik.
        helpLink: _help
            ? null
            : DoorBoardLink(
                key: const Key('login-code-help'),
                label: l10n.loginCodeHelp,
                onPressed: () => setState(() => _help = true),
                centered: false,
              ),
        footer: [if (_help) _helpBlock(l10n)],
      ),
    );
  }
}
