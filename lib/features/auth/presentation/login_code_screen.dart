import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/sticker_icon_button.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'auth_error_text.dart';
import 'widgets/door_board.dart';

/// Lengte van de inlogcode.
const int loginCodeLength = 6;

/// Houdt alleen cijfers over en kapt af op [loginCodeLength], zodat plakken van
/// "042 917" of "Code: 042917" gewoon werkt.
class LoginCodeFormatter extends TextInputFormatter {
  const LoginCodeFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > loginCodeLength) {
      digits = digits.substring(0, loginCodeLength);
    }
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }
}

/// Stap 2: de zescijferige code uit de mail.
class LoginCodeScreen extends ConsumerStatefulWidget {
  const LoginCodeScreen({required this.email, super.key});

  final String email;

  @override
  ConsumerState<LoginCodeScreen> createState() => _LoginCodeScreenState();
}

class _LoginCodeScreenState extends ConsumerState<LoginCodeScreen> {
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  Animation<double>? _routeAnimation;
  bool _busy = false;
  bool _resending = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_routeAnimation != null) return;
    // Geen `autofocus`: het vorige scherm (inloggen/aanmelden) zit in een
    // AutofillGroup die bij het opruimen — ná de overgang — de
    // toetsenbordverbinding sluit. Pas focussen als de overgang klaar is,
    // anders klapt het toetsenbord direct weer dicht.
    final animation = ModalRoute.of(context)?.animation;
    _routeAnimation = animation ?? kAlwaysCompleteAnimation;
    if (animation == null || animation.isCompleted) {
      _focusSoon();
    } else {
      animation.addStatusListener(_onRouteStatus);
    }
  }

  void _onRouteStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _routeAnimation?.removeStatusListener(_onRouteStatus);
    _focusSoon();
  }

  /// Wacht een frame, zodat het vorige scherm echt is opgeruimd.
  void _focusSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_codeFocus.hasFocus) _codeFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_onRouteStatus);
    _codeFocus.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = _code.text;
    if (code.length != loginCodeLength || _busy) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authControllerProvider.notifier)
          .signInWithCode(email: widget.email, code: code);
      // De router stuurt door zodra de status "ingelogd" is.
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = exchangeErrorText(l10n, error));
      _code.clear();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _resending = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).requestCode(widget.email);
      if (!mounted) return;
      showAppToast(
        context,
        title: l10n.loginCodeResent,
        closeLabel: l10n.close,
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = requestErrorText(l10n, error));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = _error;
    final codeStyle = DesignType.wide(
      fontSize: 24,
      color: AssistjeDesign.ink,
    ).copyWith(letterSpacing: 10);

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
      // Daan ligt op de middenstip, als de bal bij de aftrap.
      hero: const DoorBoardHero(compact: true),
      heroTop: DoorFieldPainter.centerY - DoorBoardHero.compactBadgeSize / 2,
      card: DoorBoardCard(
        children: [
          DoorBoardHeading(
            title: l10n.loginCodeHeadline,
            text: l10n.loginCodeIntro(widget.email),
          ),
          DoorBoardField(
            label: l10n.loginCodeLabel,
            field: TextField(
              key: const Key('login-code'),
              controller: _code,
              focusNode: _codeFocus,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: const [LoginCodeFormatter()],
              textAlign: TextAlign.center,
              textAlignVertical: TextAlignVertical.center,
              enabled: !_busy,
              style: codeStyle,
              cursorColor: AssistjeDesign.ink,
              // De knop onder het veld blijft boven het toetsenbord.
              scrollPadding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
              decoration: doorBoardInputDecoration(
                hint: '••••••',
                hintStyle: codeStyle.copyWith(color: DoorBoardColors.muted),
              ),
              onChanged: (value) {
                if (value.length == loginCodeLength) _submit();
              },
              onSubmitted: (_) => _submit(),
            ),
          ),
          if (error != null) DoorBoardNote(text: error, error: true),
          DoorBoardButton(
            label: l10n.loginCodeSubmit,
            busy: _busy,
            onPressed: _submit,
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DoorBoardLink(
                key: const Key('login-code-resend'),
                label: l10n.loginCodeResend,
                onPressed: _resending ? null : _resend,
              ),
              DoorBoardLink(
                key: const Key('login-code-other-email'),
                label: l10n.loginCodeOtherEmail,
                onPressed: () => context.goNamed(AppRoutes.loginName),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
