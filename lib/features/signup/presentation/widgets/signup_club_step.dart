import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/widgets/app_spinner.dart';
import '../../../../core/widgets/large_text.dart';
import '../../../../core/widgets/sticker_icon_button.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../auth/presentation/widgets/door_board.dart';
import '../../../join/presentation/widgets/join_board.dart';
import '../../application/signup_controller.dart';
import '../../data/models/signup_models.dart';
import '../../data/signup_logo_picker.dart';
import 'signup_board.dart';
import 'signup_widgets.dart';

/// De club in stap 1: zoeken in de lijst van deze sport (`GET
/// /signup/clubs`, 250 ms na de laatste aanslag). Een tik op een treffer is
/// de keuze; daarna staat de club als vlak in de kaart, en een tik daarop
/// kiest een andere. Staat hij er niet tussen, dan opent het scherm het
/// subscherm [SignupClubManual]; een ingetikte club staat daarna net zo als
/// vlak in de kaart.
class SignupClubStep extends ConsumerStatefulWidget {
  const SignupClubStep({
    required this.sport,
    required this.club,
    required this.manualName,
    required this.manualLogo,
    required this.minChars,
    required this.searchFocus,
    required this.onPick,
    required this.onManual,
    required this.onEditManual,
    this.error,
    super.key,
  });

  final String sport;

  /// De gekozen club uit de lijst, of `null`.
  final SignupClub? club;

  /// De ingetikte club (klaar met het subscherm), of `null`.
  final String? manualName;
  final PickedSignupLogo? manualLogo;
  final int minChars;

  /// Het zoekveld; het scherm zet hier de focus.
  final FocusNode searchFocus;

  /// Een club uit de lijst, of `null` (een andere kiezen).
  final ValueChanged<SignupClub?> onPick;

  /// "Staat er niet tussen", met wat er al getypt was.
  final ValueChanged<String> onManual;

  /// De ingetikte club aanpassen.
  final VoidCallback onEditManual;
  final String? error;

  @override
  ConsumerState<SignupClubStep> createState() => _SignupClubStepState();
}

class _SignupClubStepState extends ConsumerState<SignupClubStep> {
  static const Duration debounce = Duration(milliseconds: 250);

  final _term = TextEditingController();
  Timer? _timer;
  int _seq = 0;
  List<SignupClub> _results = const [];
  int _more = 0;
  bool _searching = false;

  /// Is er voor déze term al een antwoord? Anders flitst "niets gevonden"
  /// al tijdens het typen op.
  bool _searched = false;

  /// Why the last search failed, or `null`. Not the same as "nothing found":
  /// then you would add a club that already exists.
  Object? _failure;

  @override
  void dispose() {
    _timer?.cancel();
    _term.dispose();
    super.dispose();
  }

  void _onTerm(String value) {
    _timer?.cancel();
    final seq = ++_seq;
    setState(() {
      _searched = false;
      _failure = null;
    });
    if (value.trim().length < widget.minChars) {
      setState(() {
        _results = const [];
        _more = 0;
        _searching = false;
      });
      return;
    }
    _timer = Timer(debounce, () => _search(value, seq));
  }

  Future<void> _search(String term, int seq) async {
    setState(() => _searching = true);
    var found = const SignupClubResults();
    Object? failure;
    try {
      found = await ref
          .read(signupFlowProvider)
          .searchClubs(term, widget.sport);
    } on Object catch (error) {
      failure = error;
    }
    // Een nieuwere aanslag heeft het overgenomen.
    if (!mounted || seq != _seq) return;
    setState(() {
      _results = found.clubs;
      _more = found.more;
      _searching = false;
      _searched = true;
      _failure = failure;
    });
    // The answer appears below the field, so behind the keyboard: put the
    // field at the top, with as much of the answer as fits below it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.searchFocus.hasFocus) return;
      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 150),
      );
    });
  }

  void _retry() => unawaited(_search(_term.text, ++_seq));

  void _restart() {
    _timer?.cancel();
    _seq++;
    _term.clear();
    setState(() {
      _results = const [];
      _more = 0;
      _searching = false;
      _searched = false;
      _failure = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final club = widget.club;
    if (club != null) {
      return _chosen(
        l10n,
        key: const Key('signup-club-chosen-panel'),
        mark: SignupClubMark(name: club.name, logoUrl: club.logoUrl),
        name: club.name,
        detail: [
          club.place ?? '',
          l10n.signupClubChange,
        ].where((part) => part.isNotEmpty).join(' · '),
        onTap: () {
          _restart();
          widget.onPick(null);
        },
      );
    }
    final manual = widget.manualName;
    if (manual != null) {
      final logo = widget.manualLogo;
      return _chosen(
        l10n,
        key: const Key('signup-club-manual-panel'),
        mark: logo == null
            ? SignupClubMark(name: manual)
            : ExcludeSemantics(
                child: SizedBox.square(
                  dimension: 40,
                  child: Image.memory(logo.bytes, fit: BoxFit.contain),
                ),
              ),
        name: manual,
        detail: '${l10n.signupClubNew} · ${l10n.signupClubEdit}',
        onTap: widget.onEditManual,
      );
    }
    return _searchView(l10n);
  }

  /// De gekozen club als tikbaar vlak met het label "Je club" erboven. Geen
  /// [DoorBoardField]: dat voegt het label samen met de knop, en dan leest
  /// VoiceOver de clubnaam niet meer voor.
  Widget _chosen(
    AppLocalizations l10n, {
    required Key key,
    required Widget mark,
    required String name,
    required String detail,
    required VoidCallback onTap,
  }) {
    final error = widget.error;
    return SignupCardColumn(
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.signupClubChosenTitle.toUpperCase(),
              semanticsLabel: l10n.signupClubChosenTitle,
              style: DesignType.cond(
                fontSize: 13,
                color: AssistjeDesign.ink,
                letterSpacing: 13 * 0.06,
              ),
            ),
            const SizedBox(height: 6),
            JoinBoardPanel(
              key: key,
              onTap: onTap,
              child: Row(
                children: [
                  mark,
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name),
                        Text(
                          detail,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.35,
                            fontWeight: FontWeight.w500,
                            color: DoorBoardColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (error != null) DoorBoardNote(text: error, error: true),
      ],
    );
  }

  Widget _searchView(AppLocalizations l10n) {
    final term = _term.text.trim();
    final failure = _failure;
    return SignupCardColumn(
      key: const ValueKey('signup-club-search-view'),
      children: [
        SignupField(
          fieldKey: const Key('signup-club-search'),
          controller: _term,
          focusNode: widget.searchFocus,
          label: l10n.signupClubSearchLabel,
          hint: l10n.signupClubSearchHint,
          autocorrect: false,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.search,
          error: widget.error,
          onChanged: _onTerm,
          onSubmitted: (_) {
            if (_results.length == 1) widget.onPick(_results.single);
            if (failure != null && !_searching) _retry();
          },
          suffix: _searching
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: AppSpinner(
                    strokeWidth: 2.5,
                    color: AssistjeDesign.ink,
                  ),
                )
              : null,
        ),
        // Daan zoekt mee: niets gevonden zegt hij zelf (regel 6).
        if (failure != null) ...[
          DoorBoardNote(
            key: const Key('signup-club-failed'),
            text: failure is NetworkException
                ? l10n.signupClubSearchFailed
                : signupErrorText(l10n, failure),
            error: true,
          ),
          DoorBoardLink(
            key: const Key('signup-club-retry'),
            label: l10n.signupRetry,
            onPressed: _searching ? null : _retry,
          ),
        ] else if (!_searching && _searched && _results.isEmpty)
          DoorBoardNote(
            key: const Key('signup-club-none'),
            text: l10n.signupClubNone(term),
          ),
        if (_results.isNotEmpty)
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, club) in _results.indexed) ...[
                if (index > 0) const SizedBox(height: 10),
                JoinBoardPanel(
                  key: ValueKey('signup-club-${club.id}'),
                  onTap: () => widget.onPick(club),
                  trailing: true,
                  child: Row(
                    children: [
                      SignupClubMark(name: club.name, logoUrl: club.logoUrl),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              club.name,
                              maxLines: fitLines(context),
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (club.place case final place?
                                when place.isNotEmpty)
                              Text(
                                place,
                                maxLines: fitLines(context),
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.35,
                                  fontWeight: FontWeight.w500,
                                  color: DoorBoardColors.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        if (_results.isNotEmpty && _more > 0)
          DoorBoardNote(
            key: const Key('signup-club-more'),
            text: l10n.signupClubMore(_more),
          ),
        if (failure == null)
          DoorBoardLink(
            key: const Key('signup-club-not-listed'),
            label: l10n.signupClubNotListed,
            onPressed: () {
              _timer?.cancel();
              _seq++;
              widget.onManual(_term.text.trim());
            },
          ),
      ],
    );
  }
}

/// Het subscherm "Hoe heet je club?" binnen stap 1: de naam intikken en
/// eventueel een logo. Verder (of Gereed op het toetsenbord) brengt je
/// terug naar de kaart van stap 1.
class SignupClubManual extends StatelessWidget {
  const SignupClubManual({
    required this.clubName,
    required this.focusNode,
    required this.logo,
    required this.onPickLogo,
    required this.onRemoveLogo,
    required this.onDone,
    required this.onSearchList,
    this.error,
    this.logoError,
    super.key,
  });

  final TextEditingController clubName;
  final FocusNode focusNode;
  final PickedSignupLogo? logo;
  final VoidCallback onPickLogo;
  final VoidCallback onRemoveLogo;
  final VoidCallback onDone;
  final VoidCallback onSearchList;
  final String? error;
  final String? logoError;

  /// Een clubnaam van minstens twee tekens.
  static bool ready(String name) => name.trim().length > 1;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final logoError = this.logoError;
    return ListenableBuilder(
      listenable: clubName,
      builder: (context, _) {
        final canGo = ready(clubName.text);
        return SignupCardColumn(
          key: const ValueKey('signup-club-manual'),
          children: [
            SignupHeading(
              title: l10n.signupClubManualTitle,
              text: l10n.signupFootnoteAddress,
              daan: l10n.signupDaanClubManual,
            ),
            SignupField(
              fieldKey: const Key('signup-club-name'),
              controller: clubName,
              focusNode: focusNode,
              label: l10n.signupClubNameLabel,
              autocorrect: false,
              maxLength: 120,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              error: error,
              onEditingComplete: () {},
              onSubmitted: (_) => canGo ? onDone() : focusNode.unfocus(),
            ),
            _logoTile(l10n),
            if (logoError != null) DoorBoardNote(text: logoError, error: true),
            DoorBoardButton(
              key: const Key('signup-club-done'),
              label: l10n.signupNext,
              onPressed: canGo ? onDone : null,
            ),
            DoorBoardLink(
              key: const Key('signup-club-search-list'),
              label: l10n.signupClubSearchList,
              onPressed: onSearchList,
            ),
          ],
        );
      },
    );
  }

  /// Het clublogo kiezen: een tikbare sticker; met een logo staat het
  /// weghalen er als eigen knop naast.
  Widget _logoTile(AppLocalizations l10n) {
    final logo = this.logo;
    final tile = JoinBoardPanel(
      key: const Key('signup-logo'),
      onTap: onPickLogo,
      trailing: logo == null,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: DoorBoardColors.input,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AssistjeDesign.ink,
                width: AssistjeDesign.stickerBorder,
              ),
            ),
            child: logo == null
                ? const Icon(
                    PhosphorIconsBold.plus,
                    size: 20,
                    color: AssistjeDesign.ink,
                  )
                : Image.memory(
                    logo.bytes,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => const Icon(
                      PhosphorIconsBold.image,
                      size: 20,
                      color: AssistjeDesign.ink,
                    ),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(logo == null ? l10n.signupLogoAdd : l10n.signupLogoChosen),
                Text(
                  logo == null ? l10n.signupLogoLater : l10n.signupLogoChange,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                    color: DoorBoardColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (logo == null) return tile;
    return Row(
      children: [
        Expanded(child: tile),
        const SizedBox(width: 12),
        StickerIconButton(
          tapKey: const Key('signup-logo-remove'),
          label: l10n.signupLogoRemove,
          haptic: false,
          onTap: onRemoveLogo,
          icon: const PhosphorIcon(
            PhosphorIconsBold.x,
            size: 18,
            color: AssistjeDesign.ink,
          ),
        ),
      ],
    );
  }
}
