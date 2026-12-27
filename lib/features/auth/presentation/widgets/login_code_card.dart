import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/auth/mail_app_launcher.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../auth_error_text.dart';
import 'door_board.dart';

/// Lengte van de inlogcode.
const int loginCodeLength = 6;

/// Hoe lang "Stuur een nieuwe code" wacht na het versturen van een mail.
/// Ruim binnen de serverlimiet (vijf aanvragen per minuut per adres).
const Duration loginCodeResendCooldown = Duration(seconds: 30);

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

/// De kaart met de zescijferige code uit de mail: gedeeld door inloggen
/// ([LoginCodeScreen]), aanmelden (`SignupCodeScreen`) en meedoen met een
/// bestaand account (`JoinScreen`).
///
/// Wat hij regelt, zodat elk codescherm zich hetzelfde gedraagt:
/// - focus op het veld zodra de overgang klaar is;
/// - `oneTimeCode`-autofill (iOS haalt de code uit Mail), cijfertoetsenbord,
///   plakken met spaties of tekst eromheen ([LoginCodeFormatter]);
/// - na het zesde cijfer meteen inwisselen;
/// - een foute of verlopen code: veld leeg, focus terug, Daan zegt wat er is;
/// - geen verbinding: de code blijft staan, de knop probeert het opnieuw;
/// - "Open je mail" (iOS/Android) als witte knop onder de hoofdknop;
/// - één link "Geen mail gekregen?" met daarachter Daans uitleg ([helpText]),
///   "Stuur een nieuwe code" met een zichtbare wachttijd en eventuele extra
///   links van het scherm ([helpLinks]). Zo staat er onder de knop niet een
///   rij losse links.
class LoginCodeCard extends ConsumerStatefulWidget {
  const LoginCodeCard({
    required this.intro,
    required this.onSubmit,
    required this.onResend,
    this.submitLabel,
    this.initialCooldown = loginCodeResendCooldown,
    this.helpText,
    this.helpLinks = const [],
    super.key,
  });

  /// Kop, Daan-notitie en wat er verder boven het veld staat.
  final List<Widget> intro;

  /// Wisselt de code in; gooit een `ApiException` bij een fout. Bij succes
  /// stuurt de router door.
  final Future<void> Function(String code) onSubmit;

  /// Vraagt een nieuwe mail met code aan; gooit een `ApiException`.
  final Future<void> Function() onResend;

  /// Tekst op de knop; standaard "Inloggen".
  final String? submitLabel;

  /// Wachttijd voor "Stuur een nieuwe code" bij het openen; de mail is
  /// meestal net verstuurd.
  final Duration initialCooldown;

  /// Wat Daan zegt achter "Geen mail gekregen?"; standaard de spamtip.
  final String? helpText;

  /// Extra links onder "Stuur een nieuwe code" (bij inloggen: teamlink en
  /// zelf een team maken).
  final List<Widget> helpLinks;

  @override
  ConsumerState<LoginCodeCard> createState() => _LoginCodeCardState();
}

class _LoginCodeCardState extends ConsumerState<LoginCodeCard> {
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  Animation<double>? _routeAnimation;
  bool _busy = false;
  bool _resending = false;

  /// "Geen mail gekregen?" is opengeklapt.
  bool _help = false;
  String? _error;

  /// Seconden tot "Stuur een nieuwe code" weer kan. Telt af met een timer
  /// (niet met de klok), zodat een widgettest de tijd kan laten lopen.
  int _cooldown = 0;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    _startCooldown(widget.initialCooldown);
  }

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

  void _startCooldown(Duration duration) {
    _cooldownTimer?.cancel();
    _cooldown = duration.inSeconds;
    if (_cooldown <= 0) {
      _cooldown = 0;
      return;
    }
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() => _cooldown--);
      if (_cooldown <= 0) timer.cancel();
    });
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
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
      await widget.onSubmit(code);
      // De router stuurt door zodra de status "ingelogd" is.
    } on Object catch (error) {
      if (!mounted) return;
      // Meteen weer klaar voor de volgende poging: het toetsenbord blijft open
      // (het veld is tijdens het versturen alleen-lezen, niet uitgeschakeld,
      // zodat het zijn focus houdt).
      // Fout of verlopen: veld leeg, en een nieuwe code zit achter "Geen mail
      // gekregen?"; klap dat meteen open. Bij elke andere fout (geen
      // verbinding) is de code nog goed: laat hem staan.
      final rejected =
          error is ValidationException || error is ThrottledException;
      setState(() {
        // Not after success: the button spins until the next screen is there.
        _busy = false;
        _error = exchangeErrorText(l10n, error);
        if (rejected) _help = true;
      });
      if (rejected) _code.clear();
      _codeFocus.requestFocus();
    }
  }

  /// Opens the help and scrolls its last line into view: on a small phone the
  /// link for a new code would otherwise appear below the edge.
  void _showHelp() {
    setState(() => _help = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _resend() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _resending = true;
      _error = null;
    });
    try {
      await widget.onResend();
      if (!mounted) return;
      _startCooldown(loginCodeResendCooldown);
      _code.clear();
      _codeFocus.requestFocus();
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

  Future<void> _openMail() async {
    final l10n = AppLocalizations.of(context);
    final opened = await ref.read(mailAppLauncherProvider).open();
    if (opened || !mounted) return;
    showAppToast(
      context,
      title: l10n.loginCodeOpenMailFailed,
      variant: AppToastVariant.info,
      closeLabel: l10n.close,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = _error;
    final canOpenMail = ref.watch(mailAppLauncherProvider).isSupported;
    final codeStyle = DesignType.wide(
      fontSize: 24,
      color: AssistjeDesign.ink,
    ).copyWith(letterSpacing: 10);

    return DoorBoardCard(
      children: [
        ...widget.intro,
        DoorBoardField(
          label: l10n.loginCodeLabel,
          field: TextField(
            key: const Key('login-code'),
            controller: _code,
            focusNode: _codeFocus,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: const [LoginCodeFormatter()],
            textAlign: TextAlign.center,
            textAlignVertical: TextAlignVertical.center,
            readOnly: _busy,
            style: codeStyle,
            cursorColor: AssistjeDesign.ink,
            // De uitleg erboven blijft in beeld; de knop is bij de code niet
            // nodig, want na het zesde cijfer gaat hij vanzelf.
            // Na een fout wel ruimte: daar staat in drie regels wat er mis is.
            scrollPadding: EdgeInsets.fromLTRB(
              20,
              56,
              20,
              error == null ? 24 : doorBoardButtonRoom(context) + 24,
            ),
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
        if (error != null)
          DoorBoardNote(
            key: const Key('login-code-error'),
            text: error,
            error: true,
          ),
        DoorBoardButton(
          label: widget.submitLabel ?? l10n.loginCodeSubmit,
          busy: _busy,
          onPressed: _submit,
        ),
        if (canOpenMail)
          DoorBoardButton(
            key: const Key('login-code-open-mail'),
            label: l10n.loginCodeOpenMail,
            secondary: true,
            onPressed: _openMail,
          ),
        if (_help) ...[
          DoorBoardNote(
            key: const Key('login-code-help-note'),
            text: widget.helpText ?? l10n.loginCodeSpam,
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DoorBoardLink(
                key: const Key('login-code-resend'),
                label: _cooldown > 0
                    ? l10n.loginCodeResendIn(_cooldown)
                    : l10n.loginCodeResend,
                onPressed: _resending || _cooldown > 0 ? null : _resend,
              ),
              ...widget.helpLinks,
            ],
          ),
        ] else
          DoorBoardLink(
            key: const Key('login-code-help'),
            label: l10n.loginCodeHelp,
            onPressed: _showHelp,
          ),
      ],
    );
  }
}
