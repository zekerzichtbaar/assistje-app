import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../auth/presentation/widgets/door_board.dart';
import '../../application/signup_controller.dart';
import '../../data/models/signup_models.dart';
import 'signup_widgets.dart';

/// Wat er in "Andere sport" is ingevuld. Het aanmeldscherm houdt dit vast,
/// zodat terug (en weer "Andere sport") de invoer laat staan.
class SignupOtherSportDraft {
  final sport = TextEditingController();
  final club = TextEditingController();
  final name = TextEditingController();
  final email = TextEditingController();

  void dispose() {
    for (final controller in [sport, club, name, email]) {
      controller.dispose();
    }
  }
}

/// Een sport die de app niet kent: geen omgeving maar een aanvraag
/// (`POST /signup/other-sport`).
///
/// De velden werken zoals de andere invulstappen: het eerste veld krijgt
/// focus, Volgende gaat naar het volgende veld, Gereed verstuurt, en een
/// fout van de server geeft het foute veld focus.
class SignupOtherSport extends ConsumerStatefulWidget {
  const SignupOtherSport({
    required this.sportLabels,
    required this.onRequested,
    this.draft,
    super.key,
  });

  /// De sporten die de app wél doet, voor de uitleg.
  final List<String> sportLabels;
  final ValueChanged<SignupRequested> onRequested;

  /// De invoer, van het scherm erboven; zonder draft houdt de kaart hem
  /// zelf vast (en is hij weg als de kaart sluit).
  final SignupOtherSportDraft? draft;

  @override
  ConsumerState<SignupOtherSport> createState() => _SignupOtherSportState();
}

/// De velden van de aanvraag, in volgorde, met hun naam bij de server.
const List<String> _fieldOrder = ['sport', 'club_name', 'name', 'email'];

class _SignupOtherSportState extends ConsumerState<SignupOtherSport> {
  SignupOtherSportDraft? _ownDraft;

  final _sportFocus = FocusNode(debugLabel: 'signup-other-sport');
  final _clubFocus = FocusNode(debugLabel: 'signup-other-club');
  final _nameFocus = FocusNode(debugLabel: 'signup-other-name');
  final _emailFocus = FocusNode(debugLabel: 'signup-other-email');

  bool _busy = false;
  String? _error;

  /// De laatste fout was de verbinding: de knop zegt "Opnieuw".
  bool _offline = false;
  Map<String, List<String>> _errors = const {};

  SignupOtherSportDraft get _draft =>
      widget.draft ?? (_ownDraft ??= SignupOtherSportDraft());

  @override
  void initState() {
    super.initState();
    // Niet `autofocus`: zo werkt het ook als de kaart tijdens een
    // route-overgang verschijnt (zie [focusWhenSettled]).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      focusWhenSettled(
        context,
        _firstEmpty ?? _sportFocus,
        mounted: () => mounted,
      );
    });
  }

  /// Het eerste veld dat nog leeg is (terug met invoer: daar verder), of
  /// `null` als alles is ingevuld.
  FocusNode? get _firstEmpty {
    final draft = _draft;
    for (final (controller, node) in [
      (draft.sport, _sportFocus),
      (draft.club, _clubFocus),
      (draft.name, _nameFocus),
      (draft.email, _emailFocus),
    ]) {
      if (controller.text.trim().isEmpty) return node;
    }
    return null;
  }

  @override
  void dispose() {
    _ownDraft?.dispose();
    for (final node in [_sportFocus, _clubFocus, _nameFocus, _emailFocus]) {
      node.dispose();
    }
    super.dispose();
  }

  bool get _ready {
    final draft = _draft;
    return draft.sport.text.trim().length > 1 &&
        draft.club.text.trim().length > 1 &&
        draft.name.text.trim().length > 1 &&
        signupEmailPattern.hasMatch(draft.email.text.trim());
  }

  String? _field(String name) {
    final messages = _errors[name];
    return messages == null || messages.isEmpty ? null : messages.first;
  }

  FocusNode _focusFor(String field) => switch (field) {
    'sport' => _sportFocus,
    'club_name' => _clubFocus,
    'name' => _nameFocus,
    _ => _emailFocus,
  };

  void _changed(String field) {
    if (!_errors.containsKey(field) && _error == null) {
      setState(() {});
      return;
    }
    setState(() {
      _errors = {..._errors}..remove(field);
      _error = null;
      _offline = false;
    });
  }

  Future<void> _submit() async {
    if (_busy || !_ready) return;
    final l10n = AppLocalizations.of(context);
    final draft = _draft;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _offline = false;
      _errors = const {};
    });
    try {
      final requested = await ref
          .read(signupFlowProvider)
          .requestOtherSport(
            sport: draft.sport.text,
            clubName: draft.club.text,
            name: draft.name.text,
            email: draft.email.text,
          );
      if (mounted) widget.onRequested(requested);
    } on ValidationException catch (error) {
      if (!mounted) return;
      final field = _fieldOrder
          .where((f) => error.errors[f]?.isNotEmpty ?? false)
          .firstOrNull;
      setState(() {
        _errors = error.errors;
        if (field == null) _error = signupErrorText(l10n, error);
      });
      // Het foute veld krijgt focus, zodat je meteen kunt verbeteren.
      if (field != null) {
        final node = _focusFor(field);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && node.context != null) node.requestFocus();
        });
      }
    } on Object catch (error) {
      // Geen verbinding (of iets anders): alles blijft staan, Daan zegt
      // wat er is en de knop probeert het opnieuw.
      if (mounted) {
        setState(() {
          _error = signupErrorText(l10n, error);
          _offline = error is NetworkException;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _sportsList(AppLocalizations l10n) {
    final labels = [for (final l in widget.sportLabels) l.toLowerCase()];
    if (labels.length < 2) return labels.join();
    return '${labels.sublist(0, labels.length - 1).join(', ')} '
        '${l10n.signupAnd} ${labels.last}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final draft = _draft;
    final error = _error;
    final emailText = draft.email.text.trim();
    return AutofillGroup(
      child: DoorBoardCard(
        key: const ValueKey('signup-other'),
        children: [
          DoorBoardHeading(
            title: l10n.signupOtherTitle,
            text: widget.sportLabels.isEmpty
                ? l10n.signupOtherSubtitleGeneric
                : l10n.signupOtherSubtitle(_sportsList(l10n)),
          ),
          SignupField(
            fieldKey: const Key('signup-other-sport'),
            controller: draft.sport,
            focusNode: _sportFocus,
            label: l10n.signupOtherSportLabel,
            maxLength: 60,
            keyboardType: TextInputType.text,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            error: _field('sport'),
            onChanged: (_) => _changed('sport'),
            onSubmitted: (_) => _clubFocus.requestFocus(),
          ),
          SignupField(
            fieldKey: const Key('signup-other-club'),
            controller: draft.club,
            focusNode: _clubFocus,
            label: l10n.signupClubNameLabel,
            maxLength: 120,
            keyboardType: TextInputType.text,
            autocorrect: false,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            error: _field('club_name'),
            onChanged: (_) => _changed('club_name'),
            onSubmitted: (_) => _nameFocus.requestFocus(),
          ),
          SignupField(
            fieldKey: const Key('signup-other-name'),
            controller: draft.name,
            focusNode: _nameFocus,
            label: l10n.signupNameLabel,
            maxLength: 120,
            keyboardType: TextInputType.name,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            textInputAction: TextInputAction.next,
            error: _field('name'),
            onChanged: (_) => _changed('name'),
            onSubmitted: (_) => _emailFocus.requestFocus(),
          ),
          SignupField(
            fieldKey: const Key('signup-other-email'),
            controller: draft.email,
            focusNode: _emailFocus,
            label: l10n.signupEmailLabel,
            hint: l10n.signupEmailPlaceholder,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            maxLength: 255,
            error:
                _field('email') ??
                (emailText.contains('@') &&
                        emailText.length > 5 &&
                        !signupEmailPattern.hasMatch(emailText)
                    ? l10n.signupEmailInvalid
                    : null),
            onChanged: (_) => _changed('email'),
            onSubmitted: (_) {
              if (_ready) {
                _submit();
              } else {
                // Gereed met een gat erin: naar het eerste lege veld (of
                // blijf hier als het adres nog niet klopt).
                (_firstEmpty ?? _emailFocus).requestFocus();
              }
            },
          ),
          if (error != null) DoorBoardNote(text: error, error: true),
          DoorBoardButton(
            key: const Key('signup-other-submit'),
            label: _offline ? l10n.signupRetry : l10n.signupOtherSubmit,
            busy: _busy,
            onPressed: _ready ? _submit : null,
          ),
          DoorBoardNote(text: l10n.signupOtherFootnote),
        ],
      ),
    );
  }
}
