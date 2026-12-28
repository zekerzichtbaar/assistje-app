import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/telemetry/flow_steps.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/widgets/app_dialog.dart';
import '../../../core/widgets/app_toast.dart';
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

enum _Step { pick, confirm, name, email, sent, member }

/// Meedoen via de teamlink (`/meedoen/{token}`): eerst één scherm met de
/// namenlijst ("Tik je naam aan"), met erboven "Geen speler of ouder van een
/// speler? Kijk alleen mee." en eronder "Mijn naam staat er niet bij". Wie een
/// naam aantikt (voor zichzelf of voor een kind) bevestigt eerst "… klopt
/// dat?" (de server laat een claim zonder bevestiging niet
/// door). Daarna het e-mailadres. Daan praat in elke stap; de kop is alleen
/// de vraag.
///
/// Wie al is ingelogd krijgt eerst de vraag "Met dit account meedoen?". Ja: na
/// het aantikken van je naam sta je in het team, zonder naam, adres en code. Nee
/// (of een server die dit niet kent): de route hierboven.
///
/// Native velden zoals bij het aanmelden: het veld van de stap krijgt focus,
/// Volgende/Gereed gaat verder, naast een veld tikken sluit het toetsenbord,
/// en terug (Android-terug, iOS-randveeg, de pijl linksboven) is de vorige
/// stap met de invoer erin. Op de eerste stap staat daar een kruis.
///
/// Afloop: nieuw account → meteen ingelogd in dit team; bestaand adres →
/// het codescherm (stap `sent`, gedeelde [LoginCodeCard]): de code uit de
/// mail zet je in het team, de knop in de mail blijft de reserve; al lid →
/// naar dit team. Zat het adres van de code al in dit team, dan eerst "…,
/// klopt dat?" (stap `member`): zo wordt niemand ongemerkt zijn broer.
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

  /// Join with the logged-in account; `null` = not asked yet.
  bool? _withAccount;

  /// Who is already in the team with the address of the code.
  JoinTokenResult? _member;

  /// De aangetikte naam, zolang hij nog bevestigd moet worden.
  JoinPlayer? _picked;

  /// De bevestigde claim.
  int? _playerId;

  /// Waar de bevestiging vandaan kwam: de lijst of het naamveld.
  _Step _claimFrom = _Step.pick;

  bool _busy = false;

  /// On the way to the app: stay busy, or the question slides away again.
  bool _leaving = false;
  bool _entering = false;
  String? _error;
  String? _nameError;
  String? _emailError;
  String? _sentEmail;

  /// The server said you are already in this team, and why that is all one
  /// account can do.
  String? _alreadyMember;

  /// Een ongeldige link die pas bij het verzenden bleek (`404`/`410`).
  String? _invalid;

  /// Dit bezoek, voor de telling van meedoen (alleen aantallen).
  late final FunnelVisit<JoinFunnelStep> _funnel;

  /// Terug op het codescherm van een eerder bezoek: dat telde al tot en met
  /// "gelukt", dus dit bezoek meldt niets.
  bool _resumed = false;

  /// Meldt [step] (fire-and-forget) met de sport van het team.
  void _track(JoinFunnelStep step, JoinLink link) {
    if (!_resumed) _funnel.report(step, sport: link.team.sport);
  }

  @override
  void initState() {
    super.initState();
    _funnel = ref.read(flowStepsProvider).openJoin();
    // Terug van Mail na een herstart: het codescherm, met de keuze van toen
    // (dan is "Ander e-mailadres" ook weer de adresstap met alles erin).
    final pending = ref.read(pendingJoinProvider);
    if (pending != null && pending.token == widget.token) {
      _resumed = true;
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

  void _goHome() {
    _leaving = true;
    context.go(AppRoutes.home);
  }

  /// Sluiten: een lopende join vervalt, dan de app in.
  void _close() {
    _dropMember();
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

  /// Focus op [node]; `null` sluit het toetsenbord. Meteen, ook als het veld
  /// pas in het volgende frame komt (het krijgt de focus dan bij het bouwen):
  /// wachten liet het toetsenbord eerst zakken en dan weer opkomen.
  void _focus(FocusNode? node) {
    if (node == null) {
      _unfocus();
      return;
    }
    node.requestFocus();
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
  /// terug sluiten (of de vraag over je account); vanaf het codescherm is het de adresstap (ander adres),
  /// en de lopende join vervalt.
  void _back() {
    if (_busy) return;
    switch (_step) {
      case _Step.pick when _withAccount != null:
        _withAccount = null;
        _show(_Step.pick);
      case _Step.pick:
        _close();
      case _Step.member:
        _rejectMember();
      case _Step.sent:
        unawaited(ref.read(joinFlowProvider).cancelPending());
        _show(_Step.email);
      case _Step.confirm:
        _picked = null;
        _show(
          _claimFrom == _Step.name && (_withAccount != true || _ownNamePerTeam)
              ? _Step.name
              : _Step.pick,
        );
      case _Step.name:
        _show(_Step.pick);
      case _Step.email:
        _backFromEmail();
    }
  }

  void _chooseAccount({required bool own}) {
    _withAccount = own;
    _show(_Step.pick);
  }

  /// Whether joining with your account asks for the name in this team.
  bool get _ownNamePerTeam =>
      ref.read(joinLinkProvider(widget.token)).value?.ownNamePerTeam ?? false;

  /// Naar het naamveld, als speler die niet in de lijst staat of als
  /// toeschouwer. Een toeschouwer met een account heeft al een naam; een speler
  /// kan hier een andere naam hebben (een ouder met kinderen in twee teams).
  void _chooseRole(JoinRole role, JoinLink link) {
    _role = role;
    _picked = null;
    _playerId = null;
    if (_withAccount == true &&
        (role == JoinRole.spectator || !link.ownNamePerTeam)) {
      _afterName(link, link.accountName ?? '');
    } else {
      if (_withAccount == true && _name.text.isEmpty) {
        _name.text = link.accountName ?? '';
      }
      _show(_Step.name);
    }
  }

  void _pick(JoinPlayer player) {
    _role = JoinRole.player;
    _claimFrom = _Step.pick;
    _picked = player;
    _show(_Step.confirm);
  }

  void _confirmClaim(JoinLink link) {
    final picked = _picked;
    if (picked == null) return;
    _playerId = picked.id;
    _afterWho(link);
  }

  void _rejectClaim(JoinLink link) {
    _playerId = null;
    // Tikte hij zijn naam in, dan betekent "nee": een tweede speler met
    // dezelfde naam. Terug naar de lijst zou een kringetje zijn.
    if (_claimFrom == _Step.name) {
      _afterWho(link);
    } else {
      _show(_Step.pick);
    }
  }

  static String _normalized(String value) =>
      value.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  bool get _nameReady => _name.text.trim().length > 1;

  /// Verder vanaf het naamveld (of met de naam van je account): staat [name]
  /// onbezet in de selectie, dan dezelfde vraag als bij aantikken.
  void _afterName(JoinLink link, String name) {
    if (_role == JoinRole.player) {
      // De lijst toont voornaam + initiaal; een ingetypte volledige naam
      // telt als dezelfde als hij zo verkort gelijk is.
      final typed = _normalized(name);
      final typedShort = _normalized(shortName(name));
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
    _afterWho(link);
  }

  /// The app knows who you are: the logged-in account joins right away,
  /// otherwise ask for the address first.
  void _afterWho(JoinLink link) {
    _track(JoinFunnelStep.name, link);
    if (_withAccount == true) {
      unawaited(_submit(link));
    } else {
      _toEmail();
    }
  }

  void _toEmail() {
    // Ingelogd: het eigen adres alvast invullen — dan komt dit team via de
    // bevestigingsmail bij het bestaande account. Niet na "Nee, iemand
    // anders": dan is het juist het verkeerde adres.
    if (_email.text.isEmpty && _withAccount == null) {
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

  /// [nameConfirmed]: yes, someone with this name is in the team already.
  Future<void> _submit(
    JoinLink link, {
    bool withoutEmail = false,
    bool nameConfirmed = false,
  }) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final account = _withAccount == true;
    final email = withoutEmail || account ? '' : _email.text.trim();
    // An empty field is no silent "Sla over": without an address you only get
    // back in on this device.
    if (!withoutEmail && !account && !_emailPattern.hasMatch(email)) {
      setState(
        () => _emailError = email.isEmpty
            ? l10n.joinEmailEmpty
            : l10n.joinEmailInvalid,
      );
      _focus(_emailFocus);
      return;
    }
    if (!account) {
      _track(
        withoutEmail ? JoinFunnelStep.emailSkipped : JoinFunnelStep.email,
        link,
      );
    }
    setState(() {
      _busy = true;
      _error = null;
      _nameError = null;
      _emailError = null;
    });
    var sameName = false;
    try {
      if (account) {
        await ref
            .read(joinFlowProvider)
            .joinWithAccount(
              widget.token,
              link,
              role: _role,
              playerId: _playerId,
              name: _role == JoinRole.player && link.ownNamePerTeam
                  ? _name.text
                  : null,
              nameConfirmed: link.ownNamePerTeam ? nameConfirmed : null,
            );
        _track(JoinFunnelStep.done, link);
        if (mounted) _goHome();
        return;
      }
      final outcome = await ref
          .read(joinFlowProvider)
          .join(
            widget.token,
            link,
            role: _role,
            playerId: _playerId,
            name: _playerId == null ? _name.text : null,
            email: email,
            nameConfirmed: link.ownNamePerTeam ? nameConfirmed : null,
          );
      // Gelukt: hij doet mee, of de bevestigingsmail is onderweg.
      _track(JoinFunnelStep.done, link);
      if (!mounted) return;
      switch (outcome) {
        case JoinSignedIn():
          _goHome();
          if (email.isNotEmpty) {
            // At the top: the terms come next, with their button below.
            showAppToast(
              context,
              title: l10n.joinMailSentTitle,
              message: l10n.joinMailSentBody,
            );
          }
        case JoinConfirmationSent(:final email):
          _unfocus();
          setState(() {
            _sentEmail = email;
            _step = _Step.sent;
          });
      }
    } on ConflictException catch (error) {
      // An older server only says that you are in; then you go in.
      if (link.ownNamePerTeam && mounted) {
        _unfocus();
        setState(
          () => _alreadyMember = error.message ?? l10n.joinAlreadyMemberBody,
        );
      } else {
        await _enter(link);
      }
    } on ValidationException catch (error) {
      if (!mounted) return;
      sameName = error.fieldError('name_confirmed') != null;
      if (sameName) return;
      if (error.fieldError('player_id') != null) {
        await _nameTaken(l10n);
        return;
      }
      final nameError = _playerId == null ? error.fieldError('name') : null;
      final emailError = error.fieldError('email');
      setState(() {
        _nameError = nameError;
        _emailError = nameError == null ? emailError : null;
        _error =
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
      if (mounted && !_leaving) setState(() => _busy = false);
      if (sameName && mounted) {
        unawaited(_askSameName(link, withoutEmail: withoutEmail));
      }
    }
  }

  /// Two people can have the same name, but more often it is the other parent
  /// or a second try.
  Future<void> _askSameName(JoinLink link, {required bool withoutEmail}) async {
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    final goOn = await showConfirmDialog(
      context,
      title: l10n.joinSameNameTitle(name),
      message: l10n.joinSameNameBody,
      confirmLabel: l10n.joinSameNameGoOn,
      cancelLabel: l10n.joinSameNameBack,
      confirmKey: const Key('join-same-name-yes'),
      cancelKey: const Key('join-same-name-no'),
    );
    if (!mounted) return;
    if (goOn) {
      await _submit(link, withoutEmail: withoutEmail, nameConfirmed: true);
    } else {
      _show(_Step.name);
    }
  }

  /// The picked name is no longer free: back to a fresh list, without it. What
  /// was typed stays.
  Future<void> _nameTaken(AppLocalizations l10n) async {
    try {
      ref.invalidate(joinLinkProvider(widget.token));
      await ref.read(joinLinkProvider(widget.token).future);
    } on Object {
      // The screen shows the load error with a retry, and then the list.
    }
    if (!mounted) return;
    _picked = null;
    _playerId = null;
    _show(_Step.pick);
    setState(() => _error = l10n.joinNameTaken);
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
    final l10n = AppLocalizations.of(context);
    final flow = ref.read(joinFlowProvider);
    try {
      if (!await flow.resendCode()) return;
      if (mounted) _goHome();
    } on ValidationException catch (error) {
      if (error.fieldError('player_id') == null || !mounted) rethrow;
      unawaited(flow.cancelPending());
      await _nameTaken(l10n);
    }
    await Completer<void>().future;
  }

  /// De code uit de mail: in het team, en dan de agenda in. Zat dit adres al
  /// in het team, dan eerst vragen of jij dat bent.
  Future<void> _submitCode(String code) async {
    final flow = ref.read(joinFlowProvider);
    final member = await flow.joinWithCode(code);
    if (!mounted) {
      if (member != null) unawaited(flow.declineMember(member));
      return;
    }
    if (member == null) {
      _goHome();
      return;
    }
    _member = member;
    _show(_Step.member);
  }

  Future<void> _confirmMember(JoinLink link) async {
    final member = _member;
    if (member == null || _busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(joinFlowProvider).enterAsMember(member, link.team.id);
      _member = null;
    } on Object {
      // Logged in, but `/me` fails: the start screen offers a retry.
    }
    if (mounted) _goHome();
  }

  /// "Nee, iemand anders": back to the address, now empty. Nothing has changed;
  /// the name you picked is kept.
  void _rejectMember() {
    _dropMember();
    _email.clear();
    _show(_Step.email);
  }

  void _dropMember() {
    final member = _member;
    // Busy = "Ja" was already tapped: that token is the login now.
    if (member == null || _busy) return;
    _member = null;
    unawaited(ref.read(joinFlowProvider).declineMember(member));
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
        _alreadyMember == null &&
        (_step != _Step.pick || _withAccount != null);
    return PopScope(
      // Terug is altijd de vorige stap (of sluiten): de stappen wisselen
      // binnen deze ene route.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) stepping ? _back() : _close();
      },
      child: KeyedSubtree(
        key: const ValueKey('join-screen'),
        child: EdgeSwipeBack(
          swipeKey: const Key('join-edge-swipe'),
          enabled: stepping,
          onBack: _back,
          // Op de eerste stap een kruis (sluiten), daarna een pijl terug naar
          // de vorige stap, zoals bij aanmelden.
          child: JoinBoard(
            onClose: _close,
            onBack: stepping ? _back : null,
            card: switch (link) {
              AsyncData(:final value) => _content(l10n, value),
              AsyncError(:final error) => _loadError(l10n, error),
              _ => const JoinBoardLoading(),
            },
          ),
        ),
      ),
    );
  }

  Widget _loadError(AppLocalizations l10n, Object error) {
    if (isInvalidLinkError(error)) {
      return _invalidLink(l10n, joinErrorText(l10n, error));
    }
    return JoinBoardMessage(
      key: const ValueKey('join-load-error'),
      title: l10n.joinLoadErrorTitle,
      message: joinLoadErrorText(l10n, error),
      actionLabel: l10n.joinRetry,
      onAction: () => ref.invalidate(joinLinkProvider(widget.token)),
      secondaryLabel: leaveLabel(l10n, ref),
      onSecondary: _close,
    );
  }

  Widget _invalidLink(AppLocalizations l10n, String message) {
    return JoinBoardMessage(
      key: const ValueKey('join-invalid'),
      title: l10n.joinInvalidTitle,
      message: message,
      actionLabel: leaveLabel(l10n, ref),
      // Ook een lopende join vervalt: anders stuurt de router je hierheen
      // terug.
      onAction: _close,
    );
  }

  Widget _content(AppLocalizations l10n, JoinLink link) {
    if (_alreadyMember case final message?) {
      return JoinAlreadyMember(
        name: link.memberName,
        message: message,
        onEnter: () => _enter(link),
      );
    }
    final memberName = link.memberName;
    // A trainer or spectator has no place as a player to explain.
    final isPlayer =
        ref
            .watch(meProvider)
            .value
            ?.teams
            .where((m) => m.team.id == link.team.id)
            .every((m) => m.playerName != null) ??
        true;
    // Not when a code or link just got you in.
    if (link.alreadyMember &&
        memberName != null &&
        isPlayer &&
        !_entering &&
        ref.read(pendingJoinProvider)?.token != widget.token) {
      return JoinAlreadyMember(name: memberName, onEnter: () => _enter(link));
    }
    if (link.alreadyMember) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _enter(link));
      return const JoinBoardLoading();
    }
    if (_invalid case final invalid?) return _invalidLink(l10n, invalid);
    // Een geldige link, en geen lid: het bezoek telt (één keer).
    _track(JoinFunnelStep.visit, link);
    if (_step == _Step.sent) return _codeCard(l10n, link);
    // Joining with your account has no button of its own that can spin.
    if (_busy && _withAccount == true) {
      return const JoinBoardLoading(late: false);
    }
    final accountName = link.accountName;
    final asking =
        accountName != null && _withAccount == null && _step == _Step.pick;
    final children = switch (_step) {
      _Step.pick when asking => _accountStep(l10n, link, accountName),
      _Step.pick => _pickStep(l10n, link),
      _Step.confirm => _confirmStep(l10n, link),
      _Step.member => _memberStep(l10n, link),
      _Step.name => _nameStep(l10n, link),
      _Step.email => _emailStep(l10n, link),
      _Step.sent => const <Widget>[],
    };
    return DoorBoardCard(
      key: ValueKey('join-step-${asking ? 'account' : _step.name}'),
      children: children,
    );
  }

  /// Een fout van de server: Daan zegt het, zonder rood vlak (regel 6).
  List<Widget> _errorNote() => [
    if (_error case final error?)
      DoorBoardNote(key: const Key('join-error'), text: error, error: true),
  ];

  /// Already logged in: with this account, or is someone else on this device?
  List<Widget> _accountStep(AppLocalizations l10n, JoinLink link, String name) {
    return [
      SignupHeading(
        title: l10n.joinAccountTitle,
        daan: l10n.joinAccountDaan(
          ref.read(meProvider).value?.teams.length ?? 0,
          link.team.name,
          name,
        ),
      ),
      DoorBoardButton(
        key: const Key('join-account-yes'),
        label: l10n.joinAccountYes,
        onPressed: () => _chooseAccount(own: true),
      ),
      DoorBoardLink(
        key: const Key('join-account-no'),
        label: l10n.joinClaimNo,
        onPressed: () => _chooseAccount(own: false),
      ),
    ];
  }

  /// After the code: the address belongs to someone already in this team.
  List<Widget> _memberStep(AppLocalizations l10n, JoinLink link) {
    final name = _member?.memberName ?? '';
    return [
      SignupHeading(
        title: l10n.joinClaimTitle(name),
        daan: l10n.joinMemberDaan(name),
      ),
      DoorBoardButton(
        key: const Key('join-member-yes'),
        label: l10n.joinClaimYes,
        busy: _busy,
        onPressed: () => _confirmMember(link),
      ),
      DoorBoardLink(
        key: const Key('join-member-no'),
        label: l10n.joinClaimNo,
        onPressed: _busy ? null : _rejectMember,
      ),
    ];
  }

  /// Het eerste scherm: de namenlijst, met erboven "Kijk alleen mee" en
  /// eronder "Mijn naam staat er niet bij". Zonder selectie (nog geen spelers)
  /// de keuze meedoen of meekijken.
  List<Widget> _pickStep(AppLocalizations l10n, JoinLink link) {
    final welcome = l10n.joinDaanWelcome(link.team.name);
    DoorBoardLink spectator(String label) => DoorBoardLink(
      key: const Key('join-role-spectator'),
      label: label,
      onPressed: () => _chooseRole(JoinRole.spectator, link),
    );
    if (link.players.isEmpty) {
      return [
        SignupHeading(title: l10n.joinRoleQuestion, daan: welcome),
        _forChild(l10n.joinRoleParent),
        ..._errorNote(),
        DoorBoardButton(
          key: const Key('join-role-player'),
          label: l10n.joinRolePlayer,
          onPressed: () => _chooseRole(JoinRole.player, link),
        ),
        spectator(l10n.joinRoleSpectator),
      ];
    }
    // Heeft iemand een rugnummer, dan staan alle namen even ver in.
    final numbered = link.players.any((player) => player.shirtNumber != null);
    return [
      SignupHeading(title: l10n.joinPickTitle, daan: welcome),
      _forChild(l10n.joinPickParent),
      ..._errorNote(),
      // Boven de lijst: wie niet speelt hoeft niet langs alle namen.
      spectator(l10n.joinPickSpectator),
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
      DoorBoardLink(
        key: const Key('join-not-listed'),
        label: l10n.joinPickNotListed,
        onPressed: () => _chooseRole(JoinRole.player, link),
      ),
    ];
  }

  /// What to do if you are a parent. Below the heading, not in it: this has to
  /// be read on a small phone too.
  Widget _forChild(String text) => Text(
    text,
    key: const Key('join-for-child'),
    style: const TextStyle(
      fontSize: 15,
      height: 1.45,
      color: DoorBoardColors.inkSoft,
    ),
  );

  List<Widget> _confirmStep(AppLocalizations l10n, JoinLink link) {
    final picked = _picked!;
    final number = picked.shirtNumber;
    return [
      SignupHeading(
        title: l10n.joinClaimTitle(picked.name),
        daan: number == null
            ? l10n.joinClaimNoShirt
            : l10n.joinClaimShirt(number),
      ),
      ..._errorNote(),
      DoorBoardButton(
        key: const Key('join-claim-yes'),
        label: l10n.joinClaimYes,
        onPressed: () => _confirmClaim(link),
      ),
      DoorBoardLink(
        key: const Key('join-claim-no'),
        label: l10n.joinClaimNo,
        onPressed: () => _rejectClaim(link),
      ),
    ];
  }

  List<Widget> _nameStep(AppLocalizations l10n, JoinLink link) => [
    AutofillGroup(
      child: SignupCardColumn(
        children: [
          SignupHeading(
            title: _role == JoinRole.player
                ? l10n.joinNameTitlePlayer
                : l10n.joinNameTitle,
            daan: _role == JoinRole.spectator
                ? l10n.joinNameDaanSpectator
                : _withAccount == true
                ? l10n.joinNameDaanAccount
                : l10n.joinNameDaanPlayer,
          ),
          SignupField(
            fieldKey: const Key('join-name'),
            controller: _name,
            focusNode: _nameFocus,
            label: _role == JoinRole.player
                ? l10n.joinNameLabelPlayer
                : l10n.joinNameLabel,
            maxLength: 120,
            keyboardType: TextInputType.name,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            textInputAction: TextInputAction.next,
            error: _nameError,
            onChanged: (_) => setState(() => _nameError = null),
            onEditingComplete: () {},
            onSubmitted: (_) =>
                _nameReady ? _afterName(link, _name.text) : _unfocus(),
          ),
        ],
      ),
    ),
    ..._errorNote(),
    DoorBoardButton(
      key: const Key('join-next'),
      label: l10n.joinNext,
      onPressed: _nameReady ? () => _afterName(link, _name.text) : null,
    ),
  ];

  List<Widget> _emailStep(AppLocalizations l10n, JoinLink link) {
    final firstName = _firstName(link);
    return [
      AutofillGroup(
        child: SignupCardColumn(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SignupHeading(
                  title: l10n.joinEmailTitle,
                  daan: firstName.isEmpty
                      ? l10n.joinEmailDaanNoName
                      : l10n.joinEmailDaan(firstName),
                ),
                const SizedBox(height: 4),
                // Vlak boven het veld: wat overslaan betekent moet je zien,
                // ook als een klein toestel de kop niet meer kwijt kan.
                Text(
                  l10n.joinEmailSkipNote,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.45,
                    color: DoorBoardColors.inkSoft,
                  ),
                ),
              ],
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
      DoorBoardLink(
        key: const Key('join-skip'),
        label: l10n.joinSkip,
        onPressed: _busy ? null : () => _submit(link, withoutEmail: true),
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
