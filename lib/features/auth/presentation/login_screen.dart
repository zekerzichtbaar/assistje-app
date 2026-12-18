import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/attribution/install_referrer.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/theme_providers.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'auth_error_text.dart';
import 'widgets/door_board.dart';

final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// "Ik heb een teamlink": op iOS komt de app na het installeren niet vanzelf
/// bij de teamlink uit, dus zette /meedoen hem op het klembord. iOS vraagt
/// hierbij zelf of plakken mag; daarom pas na een tik, nooit vanzelf.
/// Geeft het token van de teamlink, of `null` als er geen op het klembord
/// staat.
Future<String?> teamLinkFromClipboard() async {
  String? text;
  try {
    text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
  } on PlatformException {
    text = null;
  }
  return teamLinkToken(text);
}

/// Stap 1: e-mailadres → inlogmail met code.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  bool _busy = false;
  String? _error;

  /// Op Android geeft de Play-link de teamlink mee (`join=<token>`): wie de
  /// app net via /meedoen installeerde, gaat hier één keer vanzelf verder.
  static const _referrerJoinUsedKey = 'install_referrer_join_used';

  @override
  void initState() {
    super.initState();
    _continueFromReferrer();
  }

  Future<void> _continueFromReferrer() async {
    final referrer = await ref.read(installReferrerProvider.future);
    final token = referrer.joinToken;
    if (token == null || !mounted) return;
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.getBool(_referrerJoinUsedKey) ?? false) return;
    await prefs.setBool(_referrerJoinUsedKey, true);
    if (mounted) context.go(AppRoutes.joinLink(token));
  }

  Future<void> _pasteTeamLink() async {
    final l10n = AppLocalizations.of(context);
    final token = await teamLinkFromClipboard();
    if (!mounted) return;
    if (token == null) {
      setState(() => _error = l10n.loginTeamLinkMissing);
      return;
    }
    context.go(AppRoutes.joinLink(token));
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final email = _email.text.trim();
    if (!_emailPattern.hasMatch(email)) {
      setState(() => _error = l10n.loginEmailInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).requestCode(email);
      if (!mounted) return;
      context.goNamed(
        AppRoutes.loginCodeName,
        queryParameters: {'email': email},
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = requestErrorText(l10n, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = _error;
    return DoorBoardScaffold(
      hero: DoorBoardHero(tagline: l10n.loginTagline),
      card: AutofillGroup(
        child: DoorBoardCard(
          children: [
            DoorBoardHeading(title: l10n.loginHeadline),
            // Daan loodst je erdoorheen; na een verlopen sessie vertelt hij
            // eerst waarom je hier weer staat.
            if (ref.watch(sessionExpiredProvider))
              DoorBoardNote(
                key: const Key('login-session-expired'),
                text: l10n.loginSessionExpired,
              )
            else
              DoorBoardNote(
                key: const Key('login-intro'),
                text: l10n.loginIntro,
              ),
            DoorBoardField(
              label: l10n.loginEmailLabel,
              field: TextField(
                key: const Key('login-email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                autocorrect: false,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _submit(),
                style: doorBoardInputStyle,
                cursorColor: AssistjeDesign.ink,
                textAlignVertical: TextAlignVertical.center,
                // De knop onder het veld blijft boven het toetsenbord.
                scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
                decoration: doorBoardInputDecoration(hint: l10n.loginEmailHint),
              ),
            ),
            if (error != null) DoorBoardNote(text: error, error: true),
            DoorBoardButton(
              label: l10n.loginSendCode,
              busy: _busy,
              onPressed: _submit,
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DoorBoardLink(
                  key: const Key('login-signup'),
                  label: l10n.signupEntryLogin,
                  onPressed: _busy ? null : () => context.go(AppRoutes.signup),
                ),
                DoorBoardLink(
                  key: const Key('login-teamlink'),
                  label: l10n.loginTeamLink,
                  onPressed: _busy ? null : _pasteTeamLink,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
