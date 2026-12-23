import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/widgets/door_board.dart';
import '../../auth/presentation/widgets/edge_swipe_back.dart';
import '../../auth/presentation/widgets/login_code_card.dart';
import '../../signup/presentation/widgets/signup_board.dart';
import '../../signup/presentation/widgets/signup_widgets.dart';
import '../application/join_controller.dart';
import '../application/pending_join.dart';
import '../application/short_name.dart';
import '../data/models/join_models.dart';
import 'widgets/join_board.dart';
import 'widgets/join_door.dart';

final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

enum _Step { pick, confirm, name, email, sent }

/// Meedoen via de teamlink (`/meedoen/{token}`): eerst één scherm met de
/// namenlijst ("Tik je naam aan"), met daaronder "Mijn naam staat er niet
/// bij" en "Ik kijk alleen mee". Een speler die zijn naam aantikt bevestigt
/// eerst "ben jij …?" (de server laat een claim zonder bevestiging niet
/// door). Daarna het e-mailadres. Daan praat in elke stap; de kop is alleen
/// de vraag.
///
/// Native velden zoals bij het aanmelden: het veld van de stap krijgt focus,
/// Volgende/Gereed gaat verder, naast een veld tikken sluit het toetsenbord,
/// en terug (Android-terug, iOS-randveeg, "Terug") is de vorige stap met de
/// invoer erin.
///
/// Afloop: nieuw account → meteen ingelogd in dit team; bestaand adres →
/// het codescherm (stap `sent`, gedeelde [LoginCodeCard]): de code uit de
/// mail zet je in het team, de knop in de mail blijft de reserve; al lid →
/// naar dit team.
///
/// De keuze na een `202` staat in de lopende join ([pendingJoinProvider]):
/// na een uitstapje naar Mail, ook als het systeem de app intussen sloot,
/// opent dit scherm weer op het codescherm, met de invoer van toen.
class JoinScreen extends ConsumerStatefulWidget {
  const JoinScreen({required this.token, super.key});

  final String token;

  @override
  ConsumerState<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends ConsumerState<JoinScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _nameFocus = FocusNode(debugLabel: 'join-name');
  final _emailFocus = FocusNode(debugLabel: 'join-email');

  _Step _step = _Step.pick;
  JoinRole _role = JoinRole.player;

  /// De aangetikte naam, zolang hij nog bevestigd moet worden.
  JoinPlayer? _picked;

  /// De bevestigde claim.
  int? _playerId;

  /// Waar de bevestiging vandaan kwam: de lijst of het naamveld.
  _Step _claimFrom = _Step.pick;

  bool _busy = false;
  bool _entering = false;
  String? _error;
  String? _nameError;
  String? _emailError;
  String? _sentEmail;

  /// Een ongeldige link die pas bij het verzenden bleek (`404`/`410`).
  String? _invalid;

  @override
  void initState() {
    super.initState();
    // Terug van Mail na een herstart: het codescherm, met de keuze van toen
    // (dan is "Ander e-mailadres" ook weer de adresstap met alles erin).
    final pending = ref.read(pendingJoinProvider);
    if (pending != null && pending.token == widget.token) {
      _step = _Step.sent;
      _role = pending.role;
      _playerId = pending.playerId;
      _name.text = pending.name ?? '';
      _email.text = pending.email;
      _sentEmail = pending.email;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
    super.dispose();
  }

  void _goHome() => context.go(AppRoutes.home);

  /// Sluiten: een lopende join vervalt, dan de app in.
  void _close() {
    unawaited(ref.read(joinFlowProvider).cancelPending());
    _goHome();
  }

  // ── Focus ──────────────────────────────────────────────────────────────

  /// Het veld van [step], of `null` (dan gaat het toetsenbord dicht).
  FocusNode? _entryFocus(_Step step) => switch (step) {
    _Step.name => _nameFocus,
    _Step.email => _emailFocus,
    _ => null,
  };

  /// Focus op [node] na het volgende frame (dan staat het veld er); `null`
  /// sluit het toetsenbord.
  void _focus(FocusNode? node) {
    if (node == null) {
      _unfocus();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && node.context != null && !node.hasFocus) {
        node.requestFocus();
      }
    });
  }

  void _unfocus() => FocusManager.instance.primaryFocus?.unfocus();

  // ── Navigatie ──────────────────────────────────────────────────────────

  void _show(_Step step) {
    setState(() {
      _step = step;
      _error = null;
      _nameError = null;
      _emailError = null;
    });
    _focus(_entryFocus(step));
  }

  /// Terug: de vorige stap, met wat er al stond. Op het eerste scherm is
  /// terug sluiten; vanaf het codescherm is het de adresstap (ander adres),
  /// en de lopende join vervalt.
  void _back() {
    if (_busy) return;
    switch (_step) {
      case _Step.pick:
        _close();
      case _Step.sent:
        unawaited(ref.read(joinFlowProvider).cancelPending());
        _show(_Step.email);
      case _Step.confirm:
        _picked = null;
        _show(_claimFrom == _Step.name ? _Step.name : _Step.pick);
      case _Step.name:
        _show(_Step.pick);
      case _Step.email:
        _backFromEmail();
    }
  }

  /// Naar het naamveld, als speler die niet in de lijst staat of als
  /// toeschouwer.
  void _chooseRole(JoinRole role) {
    _role = role;
    _picked = null;
    _playerId = null;
    _show(_Step.name);
  }

  void _pick(JoinPlayer player) {
    _role = JoinRole.player;
    _claimFrom = _Step.pick;
    _picked = player;
    _show(_Step.confirm);
  }

  void _confirmClaim() {
    final picked = _picked;
    if (picked == null) return;
    _playerId = picked.id;
    _toEmail();
  }

  void _rejectClaim() {
    _picked = null;
    _playerId = null;
    // Tikte hij zijn naam in, dan betekent "nee": een tweede speler met
    // dezelfde naam. Terug naar de lijst zou een kringetje zijn.
    if (_claimFrom == _Step.name) {
      _toEmail();
    } else {
      _show(_Step.pick);
    }
  }

  static String _normalized(String value) =>
      value.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  bool get _nameReady => _name.text.trim().length > 1;

  /// Verder vanaf het naamveld: staat de naam onbezet in de selectie, dan
  /// dezelfde vraag als bij aantikken.
  void _afterName(JoinLink link) {
    if (!_nameReady) return;
    if (_role == JoinRole.player) {
      // De lijst toont voornaam + initiaal; een ingetypte volledige naam
      // telt als dezelfde als hij zo verkort gelijk is.
      final typed = _normalized(_name.text);
      final typedShort = _normalized(shortName(_name.text));
      for (final player in link.players) {
        final listed = _normalized(player.name);
        if (listed == typed || listed == typedShort) {
          _claimFrom = _Step.name;
          _picked = player;
          _show(_Step.confirm);
          return;
        }
      }
    }
    _toEmail();
  }

  void _toEmail() {
    // Ingelogd: het eigen adres alvast invullen — dan komt dit team via de
    // bevestigingsmail bij het bestaande account.
    if (_email.text.isEmpty) {
      final own = ref.read(meProvider).value?.user.email;
      if (own != null) _email.text = own;
    }
    _show(_Step.email);
  }

  void _backFromEmail() {
    if (_playerId == null) {
      _show(_Step.name);
      return;
    }
    _picked = null;
    _playerId = null;
    _show(_claimFrom == _Step.name ? _Step.name : _Step.pick);
  }

  /// De voornaam voor Daan: van de bevestigde plek of uit het naamveld.
  String _firstName(JoinLink link) {
    final claimed = _playerId == null
        ? null
        : link.players.where((p) => p.id == _playerId).firstOrNull?.name;
    final name = (claimed ?? _name.text).trim();
    return name.isEmpty ? '' : name.split(RegExp(r'\s+')).first;
  }

  Future<void> _submit(JoinLink link, {bool withoutEmail = false}) async {
    final l10n = AppLocalizations.of(context);
    final email = withoutEmail ? '' : _email.text.trim();
    if (email.isNotEmpty && !_emailPattern.hasMatch(email)) {
      setState(() => _emailError = l10n.joinEmailInvalid);
      _focus(_emailFocus);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _nameError = null;
      _emailError = null;
    });
    try {
      final outcome = await ref
          .read(joinFlowProvider)
          .join(
            widget.token,
            link,
            role: _role,
            playerId: _playerId,
            name: _playerId == null ? _name.text : null,
            email: email,
          );
      if (!mounted) return;
      switch (outcome) {
        case JoinSignedIn():
          _goHome();
        case JoinConfirmationSent(:final email):
          _unfocus();
          setState(() {
            _sentEmail = email;
            _step = _Step.sent;
          });
      }
    } on ConflictException {
      await _enter(link);
    } on ValidationException catch (error) {
      if (!mounted) return;
      final nameError = _playerId == null ? error.fieldError('name') : null;
      final emailError = error.fieldError('email');
      setState(() {
        _nameError = nameError;
        _emailError = nameError == null ? emailError : null;
        _error =
            error.fieldError('player_id') ??
            error.fieldError('claim_confirmed') ??
            error.fieldError('role') ??
            error.fieldError('device_name') ??
            (nameError == null && emailError == null
                ? joinErrorText(l10n, error)
                : null);
        // Een fout in de naam: terug naar die stap, het veld krijgt focus.
        if (nameError != null) _step = _Step.name;
      });
      if (nameError != null) {
        _focus(_nameFocus);
      } else if (emailError != null) {
        _focus(_emailFocus);
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        if (isInvalidLinkError(error)) {
          _invalid = joinErrorText(l10n, error);
        } else {
          _error = joinErrorText(l10n, error);
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Al lid: naar dit team en de app in.
  Future<void> _enter(JoinLink link) async {
    if (_entering) return;
    _entering = true;
    try {
      await ref.read(joinFlowProvider).enterTeam(link.team.id);
    } on Object {
      // `/me` faalt: de router toont het startscherm met "opnieuw".
    }
    if (!mounted) return;
    // Een lopende join voor deze link is klaar (al lid, bijvoorbeeld via de
    // maillink op een ander apparaat): niet steeds hierheen terugsturen.
    if (ref.read(pendingJoinProvider)?.token == widget.token) {
      unawaited(ref.read(joinFlowProvider).cancelPending());
    }
    // Pas terug naar de tabs als dit scherm helemaal open is: midden in de
    // overgang terug naar dezelfde shell botsen de GlobalKeys van de tabs.
    await _routeOpened();
    if (mounted) _goHome();
  }

  Future<void> _routeOpened() async {
    final animation = ModalRoute.of(context)?.animation;
    if (animation == null || animation.isCompleted) return;
    final opened = Completer<void>();
    void listener(AnimationStatus status) {
      if (status != AnimationStatus.forward && !opened.isCompleted) {
        opened.complete();
      }
    }

    animation.addStatusListener(listener);
    await opened.future;
    animation.removeStatusListener(listener);
  }

  /// "Stuur een nieuwe code". Bestond het account intussen niet meer, dan
  /// ben je meteen binnen: de app in. Dan geen "nieuwe code verstuurd" van
  /// de kaart: die wacht op een antwoord dat niet meer komt en verdwijnt met
  /// dit scherm.
  Future<void> _resendCode() async {
    final signedIn = await ref.read(joinFlowProvider).resendCode();
    if (!signedIn) return;
    if (mounted) _goHome();
    await Completer<void>().future;
  }

  /// De code uit de mail: in het team, en dan de agenda in.
  Future<void> _submitCode(String code) async {
    await ref.read(joinFlowProvider).joinWithCode(code);
    if (mounted) _goHome();
  }

  /// De wachttijd voor "Stuur een nieuwe code" loopt vanaf het versturen,
  /// ook als de app intussen herstartte.
  Duration _initialCooldown() {
    final pending = ref.read(pendingJoinProvider);
    if (pending == null) return loginCodeResendCooldown;
    final elapsed = ref
        .read(pendingJoinClockProvider)()
        .difference(pending.savedAt);
    final left = loginCodeResendCooldown - elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final link = ref.watch(joinLinkProvider(widget.token));
    final loaded = link.value;
    final stepping =
        loaded != null &&
        !loaded.alreadyMember &&
        _invalid == null &&
        _step != _Step.pick;
    return PopScope(
      // Terug is altijd de vorige stap (of sluiten): de stappen wisselen
      // binnen deze ene route.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) stepping ? _back() : _close();
      },
      child: GestureDetector(
        // Naast een veld tikken sluit het toetsenbord; knoppen en velden
        // winnen hun eigen tik.
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: _unfocus,
        child: KeyedSubtree(
          key: const ValueKey('join-screen'),
          child: EdgeSwipeBack(
            swipeKey: const Key('join-edge-swipe'),
            enabled: stepping,
            onBack: _back,
            child: JoinBoard(
              onClose: _close,
              card: switch (link) {
                AsyncData(:final value) => _content(l10n, value),
                AsyncError(:final error) => _loadError(l10n, error),
                _ => const JoinBoardLoading(),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _loadError(AppLocalizations l10n, Object error) {
    if (isInvalidLinkError(error)) return _invalidLink(l10n, error);
    return JoinBoardMessage(
      key: const ValueKey('join-load-error'),
      title: l10n.joinInvalidTitle,
      message: joinErrorText(l10n, error),
      actionLabel: l10n.joinRetry,
      onAction: () => ref.invalidate(joinLinkProvider(widget.token)),
      secondaryLabel: l10n.joinToApp,
      onSecondary: _close,
    );
  }

  Widget _invalidLink(AppLocalizations l10n, Object? error) {
    return JoinBoardMessage(
      key: const ValueKey('join-invalid'),
      title: l10n.joinInvalidTitle,
      message:
          _invalid ??
          (error is ApiException ? error.message : null) ??
          l10n.joinInvalidFallback,
      actionLabel: l10n.joinToApp,
      // Ook een lopende join vervalt: anders stuurt de router je hierheen
      // terug.
      onAction: _close,
    );
  }

  Widget _content(AppLocalizations l10n, JoinLink link) {
    if (link.alreadyMember) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _enter(link));
      return const JoinBoardLoading();
    }
    if (_invalid != null) return _invalidLink(l10n, null);
    if (_step == _Step.sent) return _codeCard(l10n, link);
    final children = switch (_step) {
      _Step.pick => _pickStep(l10n, link),
      _Step.confirm => _confirmStep(l10n),
      _Step.name => _nameStep(l10n, link),
      _Step.email => _emailStep(l10n, link),
      _Step.sent => const <Widget>[],
    };
    return DoorBoardCard(
      key: ValueKey('join-step-${_step.name}'),
      children: children,
    );
  }

  /// Een fout van de server: Daan zegt het, zonder rood vlak (regel 6).
  List<Widget> _errorNote() => [
    if (_error case final error?)
      DoorBoardNote(key: const Key('join-error'), text: error, error: true),
  ];

  Widget _backLink() => DoorBoardLink(
    key: const Key('join-back'),
    label: AppLocalizations.of(context).joinBack,
    onPressed: _busy ? null : _back,
  );

  /// Het eerste scherm: de namenlijst, met daaronder "Mijn naam staat er
  /// niet bij" en "Ik kijk alleen mee". Zonder selectie (nog geen spelers)
  /// de keuze meedoen of meekijken.
  List<Widget> _pickStep(AppLocalizations l10n, JoinLink link) {
    final welcome = l10n.joinDaanWelcome(link.team.name);
    final spectator = DoorBoardLink(
      key: const Key('join-role-spectator'),
      label: l10n.joinRoleSpectator,
      onPressed: () => _chooseRole(JoinRole.spectator),
    );
    if (link.players.isEmpty) {
      return [
        SignupHeading(title: l10n.joinRoleQuestion, daan: welcome),
        DoorBoardButton(
          key: const Key('join-role-player'),
          label: l10n.joinRolePlayer,
          onPressed: () => _chooseRole(JoinRole.player),
        ),
        spectator,
      ];
    }
    // Heeft iemand een rugnummer, dan staan alle namen even ver in.
    final numbered = link.players.any((player) => player.shirtNumber != null);
    return [
      SignupHeading(title: l10n.joinPickTitle, daan: welcome),
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, player) in link.players.indexed) ...[
            if (index > 0) const SizedBox(height: 10),
            JoinBoardPanel(
              key: ValueKey('join-player-${player.id}'),
              onTap: () => _pick(player),
              trailing: true,
              child: Row(
                children: [
                  if (numbered)
                    SizedBox(
                      width: 30,
                      child: player.shirtNumber == null
                          ? null
                          : Text(
                              '${player.shirtNumber}',
                              style: DesignType.cond(
                                fontSize: 15,
                                color: DoorBoardColors.muted,
                              ),
                            ),
                    ),
                  Expanded(child: Text(player.name)),
                ],
              ),
            ),
          ],
        ],
      ),
      JoinBoardLinks(
        links: [
          DoorBoardLink(
            key: const Key('join-not-listed'),
            label: l10n.joinPickNotListed,
            onPressed: () => _chooseRole(JoinRole.player),
          ),
          spectator,
        ],
      ),
    ];
  }

  List<Widget> _confirmStep(AppLocalizations l10n) {
    final picked = _picked!;
    final number = picked.shirtNumber;
    return [
      SignupHeading(
        title: l10n.joinClaimTitle(picked.name),
        daan: number == null
            ? l10n.joinClaimNoShirt
            : l10n.joinClaimShirt(number),
      ),
      DoorBoardButton(
        key: const Key('join-claim-yes'),
        label: l10n.joinClaimYes,
        onPressed: _confirmClaim,
      ),
      DoorBoardLink(
        key: const Key('join-claim-no'),
        label: l10n.joinClaimNo,
        onPressed: _rejectClaim,
      ),
    ];
  }

  List<Widget> _nameStep(AppLocalizations l10n, JoinLink link) => [
    AutofillGroup(
      child: SignupCardColumn(
        children: [
          SignupHeading(
            title: l10n.joinNameTitle,
            daan: _role == JoinRole.player
                ? l10n.joinNameDaanPlayer
                : l10n.joinNameDaanSpectator,
          ),
          SignupField(
            fieldKey: const Key('join-name'),
            controller: _name,
            focusNode: _nameFocus,
            label: l10n.joinNameLabel,
            maxLength: 120,
            keyboardType: TextInputType.name,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            textInputAction: TextInputAction.next,
            error: _nameError,
            onChanged: (_) => setState(() => _nameError = null),
            onSubmitted: (_) => _afterName(link),
          ),
        ],
      ),
    ),
    ..._errorNote(),
    DoorBoardButton(
      key: const Key('join-next'),
      label: l10n.joinNext,
      onPressed: _nameReady ? () => _afterName(link) : null,
    ),
    _backLink(),
  ];

  List<Widget> _emailStep(AppLocalizations l10n, JoinLink link) {
    final firstName = _firstName(link);
    return [
      AutofillGroup(
        child: SignupCardColumn(
          children: [
            SignupHeading(
              title: l10n.joinEmailTitle,
              text: l10n.joinEmailSkipNote,
              daan: firstName.isEmpty
                  ? l10n.joinEmailDaanNoName
                  : l10n.joinEmailDaan(firstName),
            ),
            SignupField(
              fieldKey: const Key('join-email'),
              controller: _email,
              focusNode: _emailFocus,
              label: l10n.joinEmailLabel,
              hint: l10n.joinEmailPlaceholder,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              enableSuggestions: false,
              maxLength: 255,
              textInputAction: TextInputAction.done,
              error: _emailError,
              onChanged: (_) {
                if (_emailError != null) setState(() => _emailError = null);
              },
              onSubmitted: (_) => _submit(link),
            ),
          ],
        ),
      ),
      ..._errorNote(),
      DoorBoardButton(
        key: const Key('join-submit'),
        label: l10n.joinSubmit,
        busy: _busy,
        onPressed: () => _submit(link),
      ),
      JoinBoardLinks(
        links: [
          DoorBoardLink(
            key: const Key('join-skip'),
            label: l10n.joinSkip,
            onPressed: _busy ? null : () => _submit(link, withoutEmail: true),
          ),
          _backLink(),
        ],
      ),
    ];
  }

  /// Het codescherm na een `202`: het adres had al een account, en de mail
  /// met de code is weg. Daan zegt wat er gebeurde; de kop is de vraag.
  Widget _codeCard(AppLocalizations l10n, JoinLink link) {
    final email = _sentEmail ?? '';
    return LoginCodeCard(
      key: const ValueKey('join-step-sent'),
      initialCooldown: _initialCooldown(),
      submitLabel: l10n.joinSubmit,
      intro: [
        SignupHeading(
          title: l10n.joinCodeTitle,
          daan: '${l10n.joinCodeDaan(link.team.name)} ${l10n.joinCodeFootnote}',
        ),
        // Alleen informerend: crème zonder schaduw.
        JoinBoardPanel(
          key: const Key('join-sent-email'),
          child: Text(email, textAlign: TextAlign.center),
        ),
      ],
      onSubmit: _submitCode,
      onResend: _resendCode,
      // "Ander e-mailadres" = terug naar de adresstap, met alles erin. Achter
      // "Geen mail gekregen?": een verkeerd getypt adres is de vaakste reden.
      helpLinks: [
        DoorBoardLink(
          key: const Key('login-code-other-email'),
          label: l10n.loginCodeOtherEmail,
          onPressed: _back,
        ),
      ],
    );
  }
}
