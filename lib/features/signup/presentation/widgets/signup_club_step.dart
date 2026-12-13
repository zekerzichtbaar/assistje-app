import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/widgets/app_spinner.dart';
import '../../../../core/widgets/sticker_icon_button.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../auth/presentation/widgets/door_board.dart';
import '../../../join/presentation/widgets/join_board.dart';
import '../../application/signup_controller.dart';
import '../../data/models/signup_models.dart';
import '../../data/signup_logo_picker.dart';
import 'signup_board.dart';
import 'signup_widgets.dart';

/// De club kiezen: zoeken in de lijst van deze sport (`GET /signup/clubs`,
/// 250 ms na de laatste aanslag), of intikken als hij er niet tussen staat.
/// Een tik op een treffer is de keuze en gaat meteen verder; wie terugkomt
/// ziet "Je club" met "Andere club kiezen".
class SignupClubStep extends ConsumerStatefulWidget {
  const SignupClubStep({
    required this.sport,
    required this.club,
    required this.manual,
    required this.clubName,
    required this.minChars,
    required this.onPick,
    required this.onManual,
    required this.onNext,
    required this.logo,
    required this.onPickLogo,
    required this.onRemoveLogo,
    this.error,
    this.logoError,
    super.key,
  });

  final String sport;

  /// De gekozen club uit de lijst, of `null`.
  final SignupClub? club;

  /// Club zelf intikken in plaats van zoeken.
  final bool manual;

  /// Het naamveld bij [manual].
  final TextEditingController clubName;
  final int minChars;
  final ValueChanged<SignupClub?> onPick;

  /// Naar (true, met de zoekterm) of uit (false) het intikken.
  final void Function(bool manual, String term) onManual;
  final VoidCallback onNext;
  final PickedSignupLogo? logo;
  final VoidCallback onPickLogo;
  final VoidCallback onRemoveLogo;
  final String? error;
  final String? logoError;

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

  @override
  void dispose() {
    _timer?.cancel();
    _term.dispose();
    super.dispose();
  }

  void _onTerm(String value) {
    _timer?.cancel();
    final seq = ++_seq;
    setState(() => _searched = false);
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
    SignupClubResults found;
    try {
      found = await ref
          .read(signupFlowProvider)
          .searchClubs(term, widget.sport);
    } on Object {
      // Een fout leest als "niets gevonden"; daaronder staat de weg naar
      // zelf intikken.
      found = const SignupClubResults();
    }
    // Een nieuwere aanslag heeft het overgenomen.
    if (!mounted || seq != _seq) return;
    setState(() {
      _results = found.clubs;
      _more = found.more;
      _searching = false;
      _searched = true;
    });
  }

  void _choose(SignupClub club) {
    widget.onPick(club);
    widget.onNext();
  }

  void _restart() {
    _timer?.cancel();
    _seq++;
    _term.clear();
    setState(() {
      _results = const [];
      _more = 0;
      _searching = false;
      _searched = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (widget.manual) return _manual(l10n);
    final club = widget.club;
    if (club != null) return _chosen(l10n, club);
    return _searchView(l10n);
  }

  Widget _manual(AppLocalizations l10n) {
    final ready = widget.clubName.text.trim().length > 1;
    final logoError = widget.logoError;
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
          controller: widget.clubName,
          label: l10n.signupClubNameLabel,
          autofocus: true,
          autocorrect: false,
          maxLength: 120,
          textCapitalization: TextCapitalization.words,
          error: widget.error,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) {
            if (ready) widget.onNext();
          },
        ),
        _logoTile(l10n),
        if (logoError != null) DoorBoardNote(text: logoError, error: true),
        DoorBoardButton(
          key: const Key('signup-next'),
          label: l10n.signupNext,
          onPressed: ready ? widget.onNext : null,
        ),
        DoorBoardLink(
          key: const Key('signup-club-search-list'),
          label: l10n.signupClubSearchList,
          onPressed: () {
            _restart();
            widget.onManual(false, '');
          },
        ),
      ],
    );
  }

  /// Het clublogo kiezen: een tikbare sticker; met een logo staat het
  /// weghalen er als eigen knop naast.
  Widget _logoTile(AppLocalizations l10n) {
    final logo = widget.logo;
    final tile = JoinBoardPanel(
      key: const Key('signup-logo'),
      onTap: widget.onPickLogo,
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
          onTap: widget.onRemoveLogo,
          icon: const PhosphorIcon(
            PhosphorIconsBold.x,
            size: 18,
            color: AssistjeDesign.ink,
          ),
        ),
      ],
    );
  }

  Widget _chosen(AppLocalizations l10n, SignupClub club) {
    final error = widget.error;
    return SignupCardColumn(
      key: const ValueKey('signup-club-chosen'),
      children: [
        SignupHeading(
          title: l10n.signupClubChosenTitle,
          text: l10n.signupFootnoteAddress,
        ),
        // Alleen informerend: crème zonder schaduw.
        JoinBoardPanel(
          key: const Key('signup-club-chosen-panel'),
          child: Column(
            children: [
              const SizedBox(height: 6),
              SignupClubMark(name: club.name, logoUrl: club.logoUrl, size: 96),
              const SizedBox(height: 12),
              Text(
                club.name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
        if (error != null) DoorBoardNote(text: error, error: true),
        DoorBoardButton(
          key: const Key('signup-next'),
          label: l10n.signupNext,
          onPressed: widget.onNext,
        ),
        DoorBoardLink(
          key: const Key('signup-club-other'),
          label: l10n.signupClubOther,
          onPressed: () {
            _restart();
            widget.onPick(null);
          },
        ),
      ],
    );
  }

  Widget _searchView(AppLocalizations l10n) {
    final term = _term.text.trim();
    return SignupCardColumn(
      key: const ValueKey('signup-club-search-view'),
      children: [
        SignupHeading(
          title: l10n.signupClubTitle,
          text: l10n.signupFootnoteAddress,
          daan: l10n.signupDaanClub,
        ),
        SignupField(
          fieldKey: const Key('signup-club-search'),
          controller: _term,
          label: l10n.signupClubSearchLabel,
          hint: l10n.signupClubSearchHint,
          autofocus: true,
          autocorrect: false,
          error: widget.error,
          onChanged: _onTerm,
          onSubmitted: (_) {
            if (_results.length == 1) _choose(_results.single);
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
        if (!_searching && _searched && _results.isEmpty)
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
                  onTap: () => _choose(club),
                  trailing: true,
                  child: Row(
                    children: [
                      SignupClubMark(name: club.name, logoUrl: club.logoUrl),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(club.name, overflow: TextOverflow.ellipsis),
                            if (club.place case final place?
                                when place.isNotEmpty)
                              Text(
                                place,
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
        DoorBoardLink(
          key: const Key('signup-club-not-listed'),
          label: l10n.signupClubNotListed,
          onPressed: () {
            _timer?.cancel();
            _seq++;
            widget.onManual(true, _term.text.trim());
          },
        ),
      ],
    );
  }
}
