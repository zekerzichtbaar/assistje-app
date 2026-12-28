import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/attribution/install_referrer.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/config/legal_links.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/telemetry/flow_steps.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/widgets/door_board.dart';
import '../../auth/presentation/widgets/edge_swipe_back.dart';
import '../../join/presentation/widgets/join_board.dart';
import '../../join/presentation/widgets/join_door.dart';
import '../application/pending_signup.dart';
import '../application/signup_controller.dart';
import '../data/models/signup_models.dart';
import '../data/signup_logo_picker.dart';
import '../data/signup_repository.dart';
import 'widgets/signup_board.dart';
import 'widgets/signup_club_step.dart';
import 'widgets/signup_other_sport.dart';
import 'widgets/signup_results.dart';
import 'widgets/signup_training_step.dart';
import 'widgets/signup_widgets.dart';

/// Zelf een team aanmelden (`/aanmelden[?sport=]`) in drie stappen:
/// (1) sport, club en team op één kaart (de sportchips vallen weg als de
/// sport uit de link kwam; een nieuwe club is een subscherm), (2) wie je
/// bent en (3) de trainingen. Daarna uitgelogd het codescherm
/// ([AppRoutes.signupCode]); ingelogd opent het nieuwe team, of "staat klaar"
/// ([SignupSentView]) als het bij een ander account hoort. Een sport die we niet
/// doen wordt een aanvraag ([SignupRequestedView]).
///
/// Invullen werkt zoals in een native app: het eerste veld van een stap
/// krijgt focus, Volgende gaat naar het volgende veld en Gereed op het
/// laatste veld is de knop. Naast een veld tikken sluit het toetsenbord.
/// Terug (Android-terug, swipe vanaf de rand op iOS, de knop linksboven) is
/// de vorige stap; wat je invulde blijft staan. Een 422 brengt je naar de
/// stap van het foute veld en geeft dat veld focus.
///
/// Publiek: uitgelogd én ingelogd. Er komt nooit een token terug; uitgelogd
/// log je in met de code uit de welkomstmail.
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({this.sport, super.key});

  /// De sport uit de link (`?sport=hockey`), of `null`.
  final String? sport;

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

/// De veldfouten van de server in de volgorde van de flow: de eerste
/// bepaalt naar welke stap (en welk veld) je gaat.
const List<String> _fieldOrder = [
  'sport',
  'club_id',
  'club_name',
  'logo',
  'designation',
  'duplicate',
  'name',
  'email',
];

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _clubName = TextEditingController();
  final _designation = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();

  /// "Andere sport": terug en weer open laat de invoer staan.
  final _otherDraft = SignupOtherSportDraft();

  final _clubSearchFocus = FocusNode(debugLabel: 'signup-club-search');
  final _clubNameFocus = FocusNode(debugLabel: 'signup-club-name');
  final _designationFocus = FocusNode(debugLabel: 'signup-designation');
  final _nameFocus = FocusNode(debugLabel: 'signup-name');
  final _emailFocus = FocusNode(debugLabel: 'signup-email');

  SignupStep _step = SignupStep.team;

  /// For the progress bar: the card on screen, its step, and the step of the
  /// card before it. The bar grows from there instead of from zero.
  String? _card;
  int _cardStep = 0;
  int _fromStep = 0;

  String _cardFor(int step) {
    final card = _askingOther
        ? 'signup-other'
        : 'signup-step-${_step.name}${_editingClub ? '-club' : ''}';
    if (card != _card) {
      _card = card;
      _fromStep = _cardStep;
      _cardStep = step;
    }
    return card;
  }

  String? _sport;
  bool _sportFromLink = false;
  bool _sportApplied = false;
  SignupClub? _club;

  /// De club is ingetikt (staat niet in de lijst).
  bool _manualClub = false;

  /// Het subscherm "Hoe heet je club?" staat open.
  bool _editingClub = false;
  PickedSignupLogo? _logo;
  String? _logoError;

  /// Geen dag vooraf: anders staat er zo een verkeerde trainingsdag. Een
  /// gekozen dag krijgt 19:30–21:00 (de standaard van [SignupTraining]).
  List<SignupTraining> _trainings = const [];
  bool _duplicateOk = false;

  // De twee vinkjes in de stap "jij": zonder allebei geen Volgende.
  bool _termsAccepted = false;
  bool _playersConsent = false;

  /// Het elftal dat er al staat (`GET /signup/existing`).
  SignupTeam? _taken;
  bool _checking = false;
  bool _askingOther = false;
  bool _busy = false;
  String? _error;

  /// De laatste fout was de verbinding: de knop zegt "Opnieuw".
  bool _offline = false;
  Map<String, List<String>> _errors = const {};

  /// Name and address came from the logged-in account.
  bool _prefilled = false;

  SignupSent? _sent;
  SignupRequested? _requested;

  /// Dit bezoek, voor de telling van de aanmeldflow (alleen aantallen).
  late final FunnelVisit<SignupFunnelStep> _funnel;

  /// De herkomst uit de winkellink, kort gewacht: de eerste melding bepaalt
  /// het kanaal, dus die wacht erop (nooit de gebruiker).
  late final Future<Map<String, String>> _funnelAttribution;

  @override
  void initState() {
    super.initState();
    _funnel = ref.read(flowStepsProvider).openSignup();
    _funnelAttribution = _attribution().catchError(
      (Object _) => const <String, String>{},
    );
    _track(SignupFunnelStep.visit, sport: _effectiveSport);
  }

  /// Meldt [step] (fire-and-forget), met de sport als die bekend is. In
  /// volgorde: elke melding wacht op dezelfde herkomst.
  void _track(SignupFunnelStep step, {String? sport}) {
    final funnel = _funnel;
    final known = sport ?? _sport;
    unawaited(
      _funnelAttribution.then(
        (attribution) =>
            funnel.report(step, sport: known, attribution: attribution),
      ),
    );
  }

  @override
  void dispose() {
    for (final controller in [_clubName, _designation, _name, _email]) {
      controller.dispose();
    }
    _otherDraft.dispose();
    for (final node in [
      _clubSearchFocus,
      _clubNameFocus,
      _designationFocus,
      _nameFocus,
      _emailFocus,
    ]) {
      node.dispose();
    }
    super.dispose();
  }

  String get _effectiveSport => widget.sport?.trim() ?? '';

  String? _fieldError(String field) {
    final messages = _errors[field];
    return messages == null || messages.isEmpty ? null : messages.first;
  }

  /// Wie het veld aanpast, ziet de fout van de server niet meer.
  void _clearError(String field) {
    if (!_errors.containsKey(field)) return;
    _errors = {
      for (final e in _errors.entries)
        if (e.key != field) e.key: e.value,
    };
  }

  String? get _trainingsError {
    final direct = _fieldError('trainings');
    if (direct != null) return direct;
    for (final entry in _errors.entries) {
      if (entry.key.startsWith('trainings.') && entry.value.isNotEmpty) {
        return entry.value.first;
      }
    }
    return null;
  }

  /// Is er een club: gekozen uit de lijst, of ingetikt en het subscherm
  /// weer dicht.
  bool get _hasClub => _club != null || (_manualClub && !_editingClub);

  String get _clubLabel => _club?.name ?? _clubName.text.trim();

  /// "Valleivogels 3": de club met het team erachter.
  String get _teamLabel => '$_clubLabel ${_designation.text.trim()}'.trim();

  // ── Focus ──────────────────────────────────────────────────────────────

  /// Het eerste veld van wat er nu in beeld staat, of `null` (dan gaat het
  /// toetsenbord dicht): de sportchips en de trainingsdagen zijn geen veld.
  FocusNode? get _entryFocus => switch (_step) {
    SignupStep.team when _editingClub => _clubNameFocus,
    SignupStep.team when _sport == null => null,
    SignupStep.team => _hasClub ? _designationFocus : _clubSearchFocus,
    // Prefilled: no keyboard covering the checkboxes.
    SignupStep.you => _prefilled ? null : _nameFocus,
    SignupStep.trainings => null,
  };

  /// Focus op [node]; `null` sluit het toetsenbord. Meteen, ook als het veld
  /// pas in het volgende frame komt (het krijgt de focus dan bij het bouwen):
  /// wachten liet het toetsenbord eerst zakken en dan weer opkomen.
  void _focus(FocusNode? node) {
    if (node == null) {
      FocusManager.instance.primaryFocus?.unfocus();
      return;
    }
    node.requestFocus();
  }

  void _unfocus() => FocusManager.instance.primaryFocus?.unfocus();

  // ── Navigatie ──────────────────────────────────────────────────────────

  /// Logged in: your own name and (confirmed) address are prefilled.
  void _prefillAccount() {
    if (_name.text.isNotEmpty || _email.text.isNotEmpty) return;
    final user = ref.read(meProvider).value?.user;
    if (user == null) return;
    _name.text = user.name;
    _email.text = user.email ?? '';
    _prefilled = _name.text.isNotEmpty && _email.text.isNotEmpty;
  }

  void _show(SignupStep step) {
    if (step == SignupStep.you) _prefillAccount();
    // Een stap verder = de stap ervoor is gedaan.
    switch (step) {
      case SignupStep.you:
        _track(SignupFunnelStep.team);
      case SignupStep.trainings:
        _track(SignupFunnelStep.you);
      case SignupStep.team:
        break;
    }
    setState(() {
      _step = step;
      _error = null;
      _offline = false;
    });
    _focus(_entryFocus);
  }

  void _go(int delta) {
    final next = signupSteps.indexOf(_step) + delta;
    if (next >= 0 && next < signupSteps.length) _show(signupSteps[next]);
  }

  void _close() => context.go(AppRoutes.home);

  /// De vorige stap (of het subscherm dicht); op de eerste stap sluiten.
  void _back() {
    if (_sent != null || _requested != null || !_sportApplied) {
      _close();
      return;
    }
    if (_askingOther) {
      setState(() => _askingOther = false);
      return;
    }
    if (_editingClub) {
      _leaveManual();
      return;
    }
    if (signupSteps.indexOf(_step) > 0) {
      _go(-1);
    } else {
      _close();
    }
  }

  // ── Stap 1: sport, club en team ────────────────────────────────────────

  void _chooseSport(SignupSport sport) {
    setState(() {
      if (_sport != sport.value) {
        // Een club hoort bij de vorige sport.
        _club = null;
        _clubName.clear();
        _manualClub = false;
        _logo = null;
        _logoError = null;
        _duplicateOk = false;
        _clearDuplicate();
      }
      _sport = sport.value;
      _clearError('sport');
      _error = null;
    });
    _track(SignupFunnelStep.sport);
    _focus(_entryFocus);
  }

  void _pickClub(SignupClub? club) {
    setState(() {
      _club = club;
      _clubName.text = club?.name ?? '';
      // Een club uit de lijst neemt zijn eigen wapen mee.
      _logo = null;
      _logoError = null;
      _duplicateOk = false;
      _clearDuplicate();
      _clearError('club_id');
    });
    if (club != null) _track(SignupFunnelStep.club);
    _focus(club == null ? _clubSearchFocus : _designationFocus);
  }

  /// Naar het subscherm "Hoe heet je club?", met de zoekterm als begin.
  void _openManual(String term) {
    setState(() {
      _club = null;
      if (!_manualClub || term.isNotEmpty) _clubName.text = term;
      _manualClub = true;
      _editingClub = true;
      _duplicateOk = false;
    });
    _focus(_clubNameFocus);
  }

  void _editManual() {
    setState(() => _editingClub = true);
    _focus(_clubNameFocus);
  }

  void _manualDone() {
    setState(() {
      _editingClub = false;
      _clearError('club_name');
    });
    _track(SignupFunnelStep.club);
    _focus(_designationFocus);
  }

  /// Terug uit het subscherm: zonder naam is er ook geen ingetikte club.
  void _leaveManual() {
    if (!SignupClubManual.ready(_clubName.text)) {
      _searchList();
      return;
    }
    _manualDone();
  }

  void _searchList() {
    setState(() {
      _manualClub = false;
      _editingClub = false;
      _clubName.clear();
      _logo = null;
      _logoError = null;
    });
    _focus(_clubSearchFocus);
  }

  Future<void> _pickLogo(SignupLimits limits) async {
    final l10n = AppLocalizations.of(context);
    final picked = await ref.read(signupLogoPickerProvider).pick();
    if (picked == null || !mounted) return;
    final fits = picked.fits(
      mimetypes: limits.logoMimetypes,
      maxKb: limits.logoMaxKb,
    );
    setState(() {
      if (fits) {
        _logo = picked;
        _logoError = null;
        _clearError('logo');
      } else {
        _logoError = l10n.signupLogoInvalid((limits.logoMaxKb / 1024).ceil());
      }
    });
  }

  bool get _teamReady =>
      _sport != null && _hasClub && _designation.text.trim().isNotEmpty;

  Future<void> _afterTeam() async {
    if (!_teamReady || _checking) return;
    final club = _club;
    if (club == null || _duplicateOk) {
      _go(1);
      return;
    }
    setState(() => _checking = true);
    final found = await ref
        .read(signupFlowProvider)
        .findExisting(
          clubId: club.id,
          sport: _sport ?? '',
          designation: _designation.text,
        );
    if (!mounted) return;
    setState(() {
      _checking = false;
      _taken = found;
    });
    if (found == null) {
      _go(1);
    } else {
      _unfocus();
    }
  }

  void _clearDuplicate() {
    _taken = null;
    _clearError('duplicate');
  }

  // ── Versturen ──────────────────────────────────────────────────────────

  /// De eerste veldfout in de volgorde van de flow, of `null`.
  static String? _firstError(Map<String, List<String>> errors) {
    for (final field in _fieldOrder) {
      if (errors[field]?.isNotEmpty ?? false) return field;
    }
    for (final entry in errors.entries) {
      if (signupStepOf(entry.key) != null && entry.value.isNotEmpty) {
        return entry.key;
      }
    }
    return null;
  }

  /// Het veld dat bij een veldfout focus krijgt, of `null`.
  FocusNode? _focusFor(String field) => switch (field) {
    'club_name' || 'logo' when _manualClub => _clubNameFocus,
    'designation' => _designationFocus,
    'name' => _nameFocus,
    'email' => _emailFocus,
    _ => null,
  };

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    _unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _offline = false;
    });
    try {
      final sent = await ref
          .read(signupFlowProvider)
          .submit(
            SignupDraft(
              sport: _sport ?? '',
              clubId: _club?.id,
              clubName: _manualClub ? _clubName.text : null,
              designation: _designation.text,
              name: _name.text,
              email: _email.text,
              trainings: _trainings,
              logo: _manualClub ? _logo : null,
              duplicateOk: _duplicateOk,
              attribution: await _attribution(),
              termsAccepted: _termsAccepted,
              playersConsent: _playersConsent,
            ),
          );
      _track(SignupFunnelStep.done);
      if (!mounted) return;
      if (ref.read(authControllerProvider) != AuthStatus.signedIn) {
        // Uitgelogd: meteen de code invullen, in de app. De aanmelding wordt
        // onthouden, zodat het codescherm terugkomt na een uitstapje naar
        // Mail of een herstart.
        await ref.read(pendingSignupProvider.notifier).save(sent);
        if (mounted) context.goNamed(AppRoutes.signupCodeName);
        // Still busy: the button spins until the next screen covers it.
        return;
      }
      if (await ref.read(signupFlowProvider).openTeam(sent.team)) {
        // Same place as after the code; an existing team opens on the agenda.
        if (mounted) {
          context.go(sent.already ? AppRoutes.home : AppRoutes.onboarding);
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errors = const {};
        _sent = sent;
      });
    } on ValidationException catch (error) {
      if (!mounted) return;
      final field = _firstError(error.errors);
      final step = field == null ? null : signupStepOf(field);
      setState(() {
        _busy = false;
        _errors = error.errors;
        if (field == null || step == null) {
          // Geen veld om naartoe te gaan: Daan zegt het op deze stap.
          _error = signupErrorText(l10n, error);
          return;
        }
        // Naar de stap met het foute veld; anders gebeurt er zichtbaar
        // niets onder de knop.
        _step = step;
        if ((field == 'club_name' || field == 'logo') && _manualClub) {
          _editingClub = true;
        }
      });
      if (field != null && step != null) _focus(_focusFor(field));
    } on Object catch (error) {
      // Geen verbinding (of iets anders): alles blijft staan, Daan zegt
      // wat er is en de knop probeert het opnieuw.
      if (mounted) {
        setState(() {
          _busy = false;
          _error = signupErrorText(l10n, error);
          _offline = error is NetworkException;
        });
      }
    }
  }

  // ── Opbouw ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final options = ref.watch(signupOptionsProvider(_effectiveSport));
    return PopScope(
      // Terug is altijd de vorige stap (of sluiten); er ligt geen scherm
      // onder om naar terug te gaan.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: KeyedSubtree(
        key: const ValueKey('signup-screen'),
        child: switch (options) {
          AsyncData(:final value) => _loaded(l10n, value),
          AsyncError(:final error) => _closable(
            l10n,
            JoinBoardMessage(
              key: const ValueKey('signup-load-error'),
              title: l10n.signupLoadTitle,
              message: signupErrorText(l10n, error),
              actionLabel: l10n.signupRetry,
              onAction: () =>
                  ref.invalidate(signupOptionsProvider(_effectiveSport)),
              secondaryLabel: leaveLabel(l10n, ref),
              onSecondary: _close,
            ),
          ),
          _ => _closable(l10n, const JoinBoardLoading()),
        },
      ),
    );
  }

  /// Laden, laadfout en de eindschermen: de deur met een sluitknop.
  Widget _closable(AppLocalizations l10n, Widget card) => SignupBoard(
    leading: SignupBoardButton(
      tapKey: const Key('join-close'),
      label: l10n.signupClose,
      onTap: _close,
    ),
    card: card,
  );

  Widget _loaded(AppLocalizations l10n, SignupOptions options) {
    if (!_sportApplied) {
      _sportApplied = true;
      _sport = options.sport;
      _sportFromLink = options.sport != null;
      // Uit de link: de sportstap is al gedaan (zoals op het web).
      if (_sportFromLink) _track(SignupFunnelStep.sport);
      // Het eerste veld (bij een sport uit de link het zoekveld) krijgt
      // focus zodra de overgang naar dit scherm klaar is.
      if (_entryFocus case final node?) {
        focusWhenSettled(context, node, mounted: () => mounted);
      }
    }
    final sent = _sent;
    if (sent != null) return _closable(l10n, SignupSentView(sent: sent));
    final requested = _requested;
    if (requested != null) {
      return _closable(
        l10n,
        SignupRequestedView(
          requested: requested,
          closeLabel: leaveLabel(l10n, ref),
          onClose: _close,
        ),
      );
    }

    final index = signupSteps.indexOf(_step);
    final card = _cardFor(index + 1);
    final first = index == 0 && !_askingOther && !_editingClub;

    return EdgeSwipeBack(
      swipeKey: const Key('signup-edge-swipe'),
      enabled: !first,
      onBack: _back,
      child: SignupBoard(
        leading: SignupBoardButton(
          tapKey: Key(first ? 'signup-close' : 'signup-back'),
          label: first ? l10n.signupClose : l10n.signupBack,
          back: !first,
          onTap: _back,
        ),
        // De stapkey staat op de kaart: bij een stapwissel herbouwt alleen
        // de kaart, de grond en Daan blijven liggen.
        card: _askingOther
            ? SignupOtherSport(
                sportLabels: [for (final s in options.sports) s.label],
                draft: _otherDraft,
                onRequested: (requested) {
                  // Geen sport: de aanvraag is vrije tekst.
                  _track(SignupFunnelStep.otherSport, sport: '');
                  setState(() => _requested = requested);
                },
              )
            : DoorBoardCard(
                key: ValueKey(card),
                children: [
                  SignupProgress(
                    step: index + 1,
                    from: _fromStep,
                    total: signupSteps.length,
                  ),
                  ..._stepBody(l10n, options),
                ],
              ),
      ),
    );
  }

  /// Een fout van de server: Daan zegt het, zonder rood vlak (regel 6).
  List<Widget> _errorNote() => [
    if (_error case final error?) DoorBoardNote(text: error, error: true),
  ];

  List<Widget> _stepBody(AppLocalizations l10n, SignupOptions options) {
    return switch (_step) {
      SignupStep.team when _editingClub => [
        SignupClubManual(
          clubName: _clubName,
          focusNode: _clubNameFocus,
          logo: _logo,
          error: _fieldError('club_name'),
          logoError: _logoError ?? _fieldError('logo'),
          onPickLogo: () => _pickLogo(options.limits),
          onRemoveLogo: () => setState(() => _logo = null),
          onDone: _manualDone,
          onSearchList: _searchList,
        ),
      ],
      SignupStep.team => _teamStep(l10n, options),
      SignupStep.you => [_youStep(l10n)],
      SignupStep.trainings => [
        SignupTrainingStep(
          trainings: _trainings,
          maxTrainings: options.limits.trainingsMax,
          onChanged: (slots) => setState(() => _trainings = slots),
          error: _trainingsError ?? _error,
          busy: _busy,
          buttonLabel: _offline ? l10n.signupRetry : l10n.signupSubmit,
          onContinue: _submit,
        ),
      ],
    };
  }

  /// Sport, club en team op één kaart. Staat het team er al, dan neemt
  /// die vraag de kaart over.
  List<Widget> _teamStep(AppLocalizations l10n, SignupOptions options) {
    final duplicate = _fieldError('duplicate');
    final taken = _taken;
    if ((taken != null || duplicate != null) && !_duplicateOk) {
      // Not found up front (a typed club, or the check failed): the same
      // message, with the name the trainer entered. The server's own text
      // points to a web address you cannot tap.
      return _takenView(l10n, taken?.name ?? _teamLabel);
    }
    final designation = options.sportFor(_sport)?.designation;
    final word = designation == null || designation.word.isEmpty
        ? l10n.signupDesignationFallback
        : designation.word;
    final hint = designation?.hint ?? '';
    final String daan;
    if (!_hasClub) {
      daan = _sportFromLink
          ? l10n.signupDaanTeamStartLink
          : l10n.signupDaanTeamStart;
    } else {
      daan = hint.isEmpty
          ? l10n.signupDaanClubPicked(_clubLabel, word)
          : l10n.signupDaanClubPickedHint(_clubLabel, word, hint);
    }
    final clubError = _fieldError('club_id') ?? _fieldError('club_name');
    return [
      SignupHeading(
        title: l10n.signupTeamTitle,
        text: l10n.signupFootnoteAddress,
        daan: _hasClub ? null : daan,
      ),
      if (!_sportFromLink) _sportChips(l10n, options),
      if (_sport != null)
        SignupClubStep(
          key: ValueKey('signup-club-$_sport'),
          sport: _sport ?? '',
          club: _club,
          manualName: _manualClub && !_editingClub ? _clubLabel : null,
          manualLogo: _logo,
          minChars: options.limits.clubSearchMinChars,
          searchFocus: _clubSearchFocus,
          error: clubError,
          onPick: _pickClub,
          onManual: _openManual,
          onEditManual: _editManual,
        ),
      // Daan vraagt nu om het team: vlak boven dat veld, zodat de vraag op een
      // klein scherm samen met het veld boven het toetsenbord past.
      if (_hasClub) ...[
        DoorBoardNote(key: const ValueKey('signup-daan'), text: daan),
        SignupField(
          fieldKey: const Key('signup-designation'),
          controller: _designation,
          focusNode: _designationFocus,
          label: word,
          hint: designation?.example,
          maxLength: 40,
          autocorrect: false,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          error: _fieldError('designation'),
          onChanged: (_) => setState(() {
            _duplicateOk = false;
            _clearError('designation');
          }),
          onEditingComplete: () {},
          onSubmitted: (_) => _teamReady ? _afterTeam() : _unfocus(),
        ),
      ],
      ..._errorNote(),
      DoorBoardButton(
        key: const Key('signup-next'),
        label: l10n.signupNext,
        busy: _checking,
        onPressed: _teamReady ? _afterTeam : null,
      ),
    ];
  }

  /// De sportchips: witte stickers, gekozen zon-geel; "Andere sport" opent
  /// de aanvraag. Geen [DoorBoardField]: dat voegt alle chips samen tot één
  /// knop voor VoiceOver.
  Widget _sportChips(AppLocalizations l10n, SignupOptions options) {
    final error = _fieldError('sport');
    final label = l10n.signupSportLabel;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label.toUpperCase(),
          semanticsLabel: label,
          style: DesignType.cond(
            fontSize: 13,
            color: AssistjeDesign.ink,
            letterSpacing: 13 * 0.06,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final sport in options.sports)
              _chip(
                key: ValueKey('signup-sport-${sport.value}'),
                label: sport.label,
                selected: _sport == sport.value,
                onTap: () => _chooseSport(sport),
              ),
            _chip(
              key: const ValueKey('signup-sport-other'),
              label: l10n.signupSportOther,
              selected: false,
              onTap: () {
                _unfocus();
                setState(() => _askingOther = true);
              },
            ),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: DoorBoardCard.gap),
          DoorBoardNote(text: error, error: true),
        ],
      ],
    );
  }

  Widget _chip({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) => SignupSticker(
    key: key,
    label: label,
    selected: selected,
    color: selected ? AssistjeDesign.sun : Colors.white,
    lift: StickerLift.dot,
    radius: 999,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    onTap: onTap,
    child: Text(
      label.toUpperCase(),
      textAlign: TextAlign.center,
      style: DesignType.cond(
        fontSize: 14,
        color: AssistjeDesign.ink,
        letterSpacing: 14 * 0.04,
      ),
    ),
  );

  List<Widget> _takenView(AppLocalizations l10n, String team) => [
    SignupHeading(
      key: const ValueKey('signup-taken'),
      eyebrow: _clubLabel,
      title: l10n.signupTakenTitle(team),
      daan: l10n.signupTakenSubtitle,
    ),
    DoorBoardButton(
      key: const Key('signup-taken-login'),
      label: l10n.signupTakenLogin(team),
      onPressed: () => context.go(AppRoutes.login),
    ),
    JoinBoardLinks(
      links: [
        DoorBoardLink(
          key: const Key('signup-taken-create'),
          label: l10n.signupTakenCreate,
          onPressed: () {
            setState(() {
              _clearDuplicate();
              _duplicateOk = true;
            });
            _go(1);
          },
        ),
        DoorBoardLink(
          key: const Key('signup-taken-other'),
          label: l10n.signupTakenOther,
          onPressed: () {
            setState(_clearDuplicate);
            _focus(_designationFocus);
          },
        ),
      ],
    ),
  ];

  /// De herkomst uit de winkellink (alleen Android). "Hoe ken je
  /// Assistje?" vraagt Daan later op "Aan de slag".
  /// Gewacht op het lezen (kort): wie `/aanmelden` direct opent, zonder het
  /// inlogscherm, heeft hem anders nog niet.
  Future<Map<String, String>> _attribution() async {
    final referrer = await ref
        .read(installReferrerProvider.future)
        .timeout(
          const Duration(seconds: 2),
          onTimeout: () => InstallReferrer.empty,
        );
    return referrer.hasSource ? referrer.attribution : const {};
  }

  bool get _youReady =>
      _name.text.trim().length > 1 &&
      signupEmailPattern.hasMatch(_email.text.trim()) &&
      _termsAccepted &&
      _playersConsent;

  Widget _youStep(AppLocalizations l10n) {
    final emailText = _email.text.trim();
    final ready = _youReady;
    return AutofillGroup(
      child: SignupCardColumn(
        children: [
          SignupHeading(
            title: l10n.signupYouTitle,
            daan: l10n.signupDaanYouTeam(_teamLabel),
          ),
          SignupField(
            fieldKey: const Key('signup-name'),
            controller: _name,
            focusNode: _nameFocus,
            label: l10n.signupNameLabel,
            maxLength: 120,
            keyboardType: TextInputType.name,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            textInputAction: TextInputAction.next,
            error: _fieldError('name'),
            onChanged: (_) => setState(() => _clearError('name')),
            onSubmitted: (_) => _emailFocus.requestFocus(),
          ),
          SignupField(
            fieldKey: const Key('signup-email'),
            controller: _email,
            focusNode: _emailFocus,
            label: l10n.signupEmailLabel,
            hint: l10n.signupEmailPlaceholder,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            maxLength: 255,
            error: _fieldError('email'),
            invalid: emailText.isEmpty || signupEmailPattern.hasMatch(emailText)
                ? null
                : l10n.signupEmailInvalid,
            onChanged: (_) => setState(() => _clearError('email')),
            onSubmitted: (_) {
              if (_youReady) _go(1);
            },
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SignupCheck(
                key: const Key('signup-consent'),
                value: _playersConsent,
                label: l10n.signupPlayersConsent,
                onChanged: _busy
                    ? null
                    : (v) => setState(() => _playersConsent = v),
              ),
              SignupCheck(
                key: const Key('signup-terms'),
                value: _termsAccepted,
                label: l10n.signupTermsAccept,
                onChanged: _busy
                    ? null
                    : (v) => setState(() => _termsAccepted = v),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: DoorBoardLink(
                  key: const Key('signup-terms-link'),
                  label: l10n.signupTermsLink,
                  onPressed: () => unawaited(
                    launchUrl(
                      LegalLinks.terms,
                      mode: LaunchMode.inAppBrowserView,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: DoorBoardLink(
                  key: const Key('signup-privacy-link'),
                  label: l10n.signupPrivacyLink,
                  onPressed: () => unawaited(
                    launchUrl(
                      LegalLinks.privacy,
                      mode: LaunchMode.inAppBrowserView,
                    ),
                  ),
                ),
              ),
            ],
          ),
          DoorBoardButton(
            key: const Key('signup-next'),
            label: l10n.signupNext,
            onPressed: ready ? () => _go(1) : null,
          ),
        ],
      ),
    );
  }
}
