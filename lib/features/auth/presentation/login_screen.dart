import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/attribution/install_referrer.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme_providers.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../join/presentation/widgets/join_door.dart';
import 'auth_error_text.dart';
import 'widgets/door_scaffold.dart';

final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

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

  /// "Ik heb een teamlink": op iOS komt de app na het installeren niet vanzelf
  /// bij de teamlink uit, dus zette /meedoen hem op het klembord. iOS vraagt
  /// hierbij zelf of plakken mag; daarom pas na een tik, nooit vanzelf.
  Future<void> _pasteTeamLink() async {
    final l10n = AppLocalizations.of(context);
    String? text;
    try {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } on PlatformException {
      text = null;
    }
    if (!mounted) return;
    final token = teamLinkToken(text);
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
    return DoorScaffold(
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DoorHeadline(l10n.loginHeadline),
            const SizedBox(height: 12),
            Text(
              l10n.loginIntro,
              style: const TextStyle(fontSize: 16, color: DoorColors.ink),
            ),
            if (ref.watch(sessionExpiredProvider)) ...[
              const SizedBox(height: 12),
              Text(
                l10n.loginSessionExpired,
                key: const Key('login-session-expired'),
                style: const TextStyle(fontSize: 15, color: DoorColors.ink),
              ),
            ],
            const SizedBox(height: 28),
            TextField(
              key: const Key('login-email'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _submit(),
              style: const TextStyle(fontSize: 17, color: DoorColors.ink),
              decoration: doorInputDecoration(
                label: l10n.loginEmailLabel,
                hint: l10n.loginEmailHint,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              DoorError(_error!),
            ],
            const SizedBox(height: 20),
            DoorButton(
              label: l10n.loginSendCode,
              busy: _busy,
              onPressed: _submit,
            ),
            const SizedBox(height: 12),
            DoorLinkButton(
              key: const Key('login-signup'),
              label: l10n.signupEntryLogin,
              onPressed: _busy ? null : () => context.go(AppRoutes.signup),
            ),
            DoorLinkButton(
              key: const Key('login-teamlink'),
              label: l10n.loginTeamLink,
              onPressed: _busy ? null : _pasteTeamLink,
            ),
          ],
        ),
      ),
    );
  }
}
