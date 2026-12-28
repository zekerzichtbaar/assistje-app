import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../application/live_controller.dart';
import '../../data/models/live_models.dart';
import 'live_board.dart';
import 'live_ui.dart';

/// Een soort gebeurtenis: elk een eigen knop op het live-scherm.
enum LiveAddType { goal, opponent, sub, other }

/// Wat er is toegevoegd (voor de trilling bij een doelpunt).
enum LiveAdded { goal, other }

/// De soorten die [rules] kent, in de volgorde van de knoppen: geen
/// doelpunten bij een sport zonder doelpuntenmakers, "Overige" alleen met
/// kaarten of momenten (strafcorners, lat, enz.).
List<LiveAddType> liveAddTypes(LiveRules rules) => [
  if (rules.tracksScorers) ...[LiveAddType.goal, LiveAddType.opponent],
  LiveAddType.sub,
  if (rules.cardTypes.isNotEmpty || rules.momentTypes.isNotEmpty)
    LiveAddType.other,
];

/// Het woord voor een doelpunt uit het sportprofiel (`terms.goal`), anders
/// "Goal".
String liveGoalTerm(AppLocalizations l10n, Map<String, dynamic> sportProfile) {
  final terms = sportProfile['terms'];
  if (terms is Map) {
    final goal = terms['goal'];
    if (goal is String && goal.trim().isNotEmpty) return goal;
  }
  return l10n.liveTabGoal;
}

/// Hoe de knop voor [type] heet.
String liveAddLabel(
  AppLocalizations l10n,
  LiveAddType type,
  Map<String, dynamic> sportProfile,
) => switch (type) {
  LiveAddType.goal => liveGoalTerm(l10n, sportProfile),
  LiveAddType.opponent => l10n.liveTabOpponent,
  LiveAddType.sub => l10n.liveTabSub,
  LiveAddType.other => l10n.liveTabOther,
};

/// Opent de sheet voor één soort gebeurtenis (`AddLiveEventSheet.tsx`, zonder
/// tabbladen: de soort kies je op het scherm); geeft terug wat er is
/// vastgelegd, of `null` als de sheet zonder toevoegen sloot.
Future<LiveAdded?> showLiveAddEventSheet(
  BuildContext context, {
  required LiveAddType type,
  required LiveMatch match,
  required int minute,
  required LiveController controller,
  required Map<String, dynamic> sportProfile,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppSheet<LiveAdded>(
    context: context,
    title: type == LiveAddType.opponent
        ? l10n.liveAddTitleOpponent
        : liveAddLabel(l10n, type, sportProfile),
    builder: (_) => LiveAddEventForm(
      type: type,
      match: match,
      minute: minute,
      controller: controller,
      sportProfile: sportProfile,
    ),
  );
}

/// De vier soorten als knoppen op het scherm, twee naast elkaar (wedstrijddag
/// §3). Alleen [primary] maakt de eerste (Goal) groen; de rest is wit. Past
/// een woord niet meer naast een ander (grote tekst), dan onder elkaar.
class LiveAddButtons extends StatelessWidget {
  const LiveAddButtons({
    super.key,
    required this.types,
    required this.sportProfile,
    required this.onAdd,
    this.primary = true,
  });

  final List<LiveAddType> types;
  final Map<String, dynamic> sportProfile;

  /// `null` = uitgeschakeld (een klok- of tijdlijnactie loopt).
  final ValueChanged<LiveAddType>? onAdd;
  final bool primary;

  static const double _gap = 10;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    Widget button(LiveAddType type) => LiveButton(
      key: ValueKey('live-add-${type.name}'),
      label: liveAddLabel(l10n, type, sportProfile),
      background: AssistjeTokens.of(context).primary,
      foreground: AssistjeTokens.of(context).primaryContrast,
      tone: primary && type == LiveAddType.goal
          ? LiveTone.primary
          : LiveTone.secondary,
      expand: true,
      onPressed: onAdd == null ? null : () => onAdd!(type),
    );

    return LayoutBuilder(
      key: const ValueKey('live-add'),
      builder: (context, constraints) {
        // Breedste woord plus de binnenmarge (2 × 20) en de rand.
        var widest = 0.0;
        for (final type in types) {
          final painter = TextPainter(
            text: TextSpan(
              text: liveAddLabel(l10n, type, sportProfile),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            textScaler: scaler,
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout();
          if (painter.width > widest) widest = painter.width;
          painter.dispose();
        }
        final half = (constraints.maxWidth - _gap) / 2;
        final perRow = widest + 46 <= half ? 2 : 1;
        final rows = <List<LiveAddType>>[
          for (var i = 0; i < types.length; i += perRow)
            types.sublist(i, (i + perRow).clamp(0, types.length)),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, row) in rows.indexed) ...[
              if (i > 0) const SizedBox(height: _gap),
              Row(
                children: [
                  for (final (j, type) in row.indexed) ...[
                    if (j > 0) const SizedBox(width: _gap),
                    Expanded(child: button(type)),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Het formulier in de sheet voor [type]: de spelerskeuze uit `pickers` (veld
/// en bank apart zodra er een opstelling is) en onderaan de minuut, die al
/// goed staat.
///
/// Wat je moet kiezen opent meteen: bij een doelpunt de spelerslijst (met
/// "Eigen doelpunt van de tegenstander" als regel), bij een wissel "Eruit" en
/// daarna "Erin". Daan legt uit wat een tegengoal, eigen doelpunt of moment
/// doet, of zegt wat er mis is (hooguit één ballon); labels in smalle
/// hoofdletters, keuzes als stickers en de hoofdactie 52 hoog.
class LiveAddEventForm extends StatefulWidget {
  const LiveAddEventForm({
    super.key,
    required this.type,
    required this.match,
    required this.minute,
    required this.controller,
    required this.sportProfile,
  });

  final LiveAddType type;
  final LiveMatch match;
  final int minute;
  final LiveController controller;

  /// Het sportprofiel van het team (`/me`): de term voor een doelpunt en of
  /// de sport strafschoppen bijhoudt.
  final Map<String, dynamic> sportProfile;

  @override
  State<LiveAddEventForm> createState() => _LiveAddEventFormState();
}

class _LiveAddEventFormState extends State<LiveAddEventForm> {
  LiveAddType get _type => widget.type;
  late int _minute = widget.minute.clamp(0, 120);
  int? _player;
  int? _assist;
  int? _off;
  int? _on;
  late String _cardType = _rules.cardTypes.isEmpty
      ? ''
      : _rules.cardTypes.first.type;

  /// `card` of het type van een moment.
  late String _otherKind = _rules.cardTypes.isNotEmpty
      ? _cardKind
      : (_rules.momentTypes.isEmpty
            ? _cardKind
            : _rules.momentTypes.first.type);
  bool _penalty = false;

  /// Een eigen doelpunt van de tegenstander: voor ons, zonder maker.
  bool _opponentOwnGoal = false;

  /// Een moment van de tegenstander: hún bal op de lat, hún grote kans.
  bool _theirs = false;
  bool _busy = false;

  /// De 422-melding (Daan zegt hem).
  String? _error;
  final _daanKey = GlobalKey();

  static const String _cardKind = 'card';

  LiveRules get _rules => widget.match.rules;
  LivePickers get _pickers => widget.match.pickers ?? const LivePickers();

  bool get _ownGoal => _type == LiveAddType.opponent && _player != null;

  bool get _tracksPenalties => widget.sportProfile['tracks_penalties'] == true;

  @override
  void initState() {
    super.initState();
    // Wat je moet kiezen opent meteen (wedstrijddag §3): een goal kost zo
    // drie tikken, een wissel vier.
    WidgetsBinding.instance.addPostFrameCallback((_) => _openFirst());
  }

  bool get _hasPlayers =>
      _pickers.players.isNotEmpty ||
      _pickers.onField.isNotEmpty ||
      _pickers.bench.isNotEmpty;

  Future<void> _openFirst() async {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    switch (_type) {
      case LiveAddType.goal:
        await _pickScorer(l10n);
      case LiveAddType.sub when _hasPlayers:
        final off = await _pick(
          title: l10n.liveSubOff,
          current: _off,
          exclude: _on,
          benchFirst: false,
          onPicked: (id) => _off = id,
        );
        if (!off || !mounted || _off == null) return;
        await _pick(
          title: l10n.liveSubOn,
          current: _on,
          exclude: _off,
          benchFirst: true,
          onPicked: (id) => _on = id,
        );
      case _:
        break;
    }
  }

  /// De spelerslijst voor de maker, met het eigen doelpunt van de
  /// tegenstander als eigen regel bovenaan.
  Future<bool> _pickScorer(AppLocalizations l10n) => _pick(
    title: l10n.liveScorer,
    current: _opponentOwnGoal ? null : _player,
    exclude: _assist,
    benchFirst: false,
    extraLabel: l10n.liveOpponentOwnGoalToggle,
    extraSelected: _opponentOwnGoal,
    onExtra: () {
      _opponentOwnGoal = true;
      _player = null;
      _assist = null;
      _penalty = false;
      _error = null;
    },
    onPicked: (id) {
      _opponentOwnGoal = false;
      _player = id;
      if (id != null && id == _assist) _assist = null;
    },
  );

  bool get _canSubmit => switch (_type) {
    LiveAddType.opponent => true,
    LiveAddType.goal => _opponentOwnGoal || _player != null,
    LiveAddType.other => _otherKind != _cardKind || _player != null,
    LiveAddType.sub => _off != null && _on != null && _off != _on,
  };

  /// Is this goal on the timeline already? Two people often keep the same
  /// match, and then a goal is easily entered twice.
  bool get _sameGoal {
    final goals = (widget.controller.current ?? widget.match).goals.where(
      (g) => g.minute == _minute,
    );
    final player = _player;
    return switch (_type) {
      LiveAddType.goal when _opponentOwnGoal => goals.any(
        (g) => g.isOurs && g.opponentOwnGoal,
      ),
      LiveAddType.goal => goals.any(
        (g) => g.isOurs && g.scorer == _plainName(player),
      ),
      LiveAddType.opponent when player == null => goals.any(
        (g) => !g.isOurs && !g.isOwnGoal,
      ),
      LiveAddType.opponent => goals.any(
        (g) => g.isOwnGoal && g.scorer == _plainName(player),
      ),
      _ => false,
    };
  }

  String? _plainName(int? id) => [
    ..._pickers.present,
    ..._pickers.allPlayers,
  ].where((p) => p.id == id).firstOrNull?.name;

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final c = widget.controller;
    if (_sameGoal) {
      final ok = await confirmLive(
        context,
        title: l10n.liveSameGoalTitle,
        message: l10n.liveSameGoalBody,
        confirmLabel: l10n.liveSameGoalConfirm,
      );
      if (!ok || !mounted) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final minute = _minute;
    final player = _player;
    final Object? error;
    final LiveAdded added;
    switch (_type) {
      case LiveAddType.goal:
        added = LiveAdded.goal;
        error = _opponentOwnGoal
            ? await c.addOpponentOwnGoal(minute: minute)
            : await c.addGoal(
                minute: minute,
                playerId: player!,
                assistPlayerId: _assist,
                penalty: _penalty,
              );
      case LiveAddType.opponent:
        added = LiveAdded.other;
        error = player != null
            ? await c.addGoal(minute: minute, playerId: player, ownGoal: true)
            : await c.addOpponentGoal(minute: minute);
      case LiveAddType.sub:
        added = LiveAdded.other;
        error = await c.addSub(
          minute: minute,
          offPlayerId: _off!,
          onPlayerId: _on!,
        );
      case LiveAddType.other:
        added = LiveAdded.other;
        error = _otherKind == _cardKind
            ? await c.addCard(
                minute: minute,
                type: _cardType,
                playerId: player!,
              )
            // Van de tegenstander gaat zonder speler: hun namen kennen we
            // niet.
            : await c.addMoment(
                minute: minute,
                type: _otherKind,
                playerId: _theirs ? null : player,
                opponent: _theirs,
              );
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (error is ValidationException) {
      unawaited(Haptics.error());
      setState(() => _error = liveErrorText(l10n, error));
      // De knop staat onderaan, Daan bovenin: breng hem in beeld.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final daan = _daanKey.currentContext;
        if (daan != null) unawaited(Scrollable.ensureVisible(daan));
      });
      return;
    }
    if (error != null) {
      showLiveError(context, l10n.liveAddError, error);
      return;
    }
    Navigator.of(context).pop(added);
  }

  /// Opent de spelerslijst; `true` als er iets gekozen is.
  Future<bool> _pick({
    required String title,
    required int? current,
    required void Function(int?) onPicked,
    required bool benchFirst,
    int? exclude,
    String? noneLabel,
    String? extraLabel,
    bool extraSelected = false,
    VoidCallback? onExtra,
  }) async {
    final l10n = AppLocalizations.of(context);
    // Otherwise the keyboard of the minute comes back after picking.
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showAppSheet<_Picked>(
      context: context,
      title: title,
      scrollable: true,
      builder: (_) => _PlayerList(
        pickers: _pickers,
        current: current,
        exclude: exclude,
        benchFirst: benchFirst,
        noneLabel: noneLabel,
        extraLabel: extraLabel,
        extraSelected: extraSelected,
        l10n: l10n,
      ),
    );
    if (picked == null || !mounted) return false;
    setState(() {
      if (picked.extra) {
        onExtra?.call();
      } else {
        onPicked(picked.id);
      }
    });
    return true;
  }

  String _nameOf(int? id) {
    if (id == null) return '';
    for (final p in [..._pickers.present, ..._pickers.allPlayers]) {
      if (p.id == id) return _label(p);
    }
    return '';
  }

  /// Wat Daan zegt: de fout, of wat deze gebeurtenis doet.
  String? _daanText(AppLocalizations l10n) =>
      _error ??
      switch (_type) {
        LiveAddType.opponent =>
          _ownGoal ? l10n.liveOwnGoalExplain : l10n.liveOpponentExplain,
        LiveAddType.goal when _opponentOwnGoal =>
          l10n.liveOpponentOwnGoalExplain,
        LiveAddType.other when _otherKind != _cardKind =>
          l10n.liveMomentExplain,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    Widget choice({
      required Key key,
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) => LiveChoiceChip(
      key: key,
      label: label,
      selected: selected,
      onTap: onTap,
    );

    Widget field(
      String label,
      String fieldKey, {
      required int? value,
      required void Function(int?) onPicked,
      String? placeholder,
      int? exclude,
      bool benchFirst = false,
      String? noneLabel,
    }) => _Field(
      label: label,
      child: _PickerButton(
        key: ValueKey('live-pick-$fieldKey'),
        text: value == null
            ? (placeholder ?? l10n.liveChoosePlayer)
            : _nameOf(value),
        empty: value == null,
        onTap: () => _pick(
          title: label,
          current: value,
          onPicked: onPicked,
          benchFirst: benchFirst,
          exclude: exclude,
          noneLabel: noneLabel,
        ),
      ),
    );

    final body = <Widget>[];
    switch (_type) {
      case LiveAddType.goal:
        // Een eigen doelpunt van de tegenstander is een regel in de
        // spelerslijst: telt voor ons, maar niemand van ons scoorde. Dan geen
        // assist of strafschop.
        body.addAll([
          _Field(
            label: l10n.liveScorer,
            child: _PickerButton(
              key: const ValueKey('live-pick-scorer'),
              text: _opponentOwnGoal
                  ? l10n.liveOpponentOwnGoalToggle
                  : _player == null
                  ? l10n.liveChoosePlayer
                  : _nameOf(_player),
              empty: !_opponentOwnGoal && _player == null,
              onTap: () => _pickScorer(l10n),
            ),
          ),
          if (!_opponentOwnGoal) ...[
            field(
              // "Assistje" in plaats van "Voorzet".
              l10n.liveAssistjeLabel,
              'assist',
              value: _assist,
              exclude: _player,
              placeholder: l10n.liveNone,
              noneLabel: l10n.liveNone,
              onPicked: (id) => _assist = id,
            ),
            if (_tracksPenalties)
              StickerCheckTile(
                key: const ValueKey('live-penalty'),
                value: _penalty,
                onChanged: (v) => setState(() => _penalty = v),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  l10n.livePenaltyToggle(widget.match.sport),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                  ),
                ),
              ),
          ],
        ]);
      case LiveAddType.opponent:
        body.addAll([
          field(
            l10n.liveOwnGoalOf,
            'own-goal',
            value: _player,
            placeholder: l10n.liveOwnGoalNone,
            noneLabel: l10n.liveOwnGoalNone,
            onPicked: (id) => _player = id,
          ),
        ]);
      case LiveAddType.sub:
        body.addAll([
          field(
            l10n.liveSubOff,
            'off',
            value: _off,
            exclude: _on,
            onPicked: (id) => _off = id,
          ),
          field(
            l10n.liveSubOn,
            'on',
            value: _on,
            exclude: _off,
            benchFirst: true,
            onPicked: (id) => _on = id,
          ),
        ]);
      case LiveAddType.other:
        final kinds = [
          if (_rules.cardTypes.isNotEmpty)
            LiveTypeOption(type: _cardKind, label: l10n.liveCard),
          ..._rules.momentTypes,
        ];
        body.addAll([
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final kind in kinds)
                choice(
                  key: ValueKey('live-kind-${kind.type}'),
                  label: liveMomentText(
                    l10n,
                    widget.match.sport,
                    kind.type,
                    kind.label,
                  ),
                  selected: _otherKind == kind.type,
                  onTap: () => setState(() {
                    _otherKind = kind.type;
                    _player = null;
                    if (kind.type == _cardKind) _theirs = false;
                  }),
                ),
            ],
          ),
          if (_otherKind == _cardKind)
            _Field(
              label: l10n.liveCardColor,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final card in _rules.cardTypes)
                    choice(
                      key: ValueKey('live-card-type-${card.type}'),
                      label: card.label.isEmpty ? card.type : card.label,
                      selected: _cardType == card.type,
                      onTap: () => setState(() => _cardType = card.type),
                    ),
                ],
              ),
            ),
          // Van wie was het? Een kaart geven we alleen onszelf (daar hangt
          // de kaartentelling aan), een moment kan ook van de tegenstander.
          if (_otherKind != _cardKind)
            AppTabPills<bool>(
              key: const ValueKey('live-moment-side'),
              fullWidth: true,
              tabs: [
                AppTabPill(value: false, label: l10n.liveMomentUs),
                AppTabPill(
                  value: true,
                  label: widget.match.opponentName ?? l10n.liveOpponent,
                ),
              ],
              selected: _theirs,
              onChanged: (theirs) => setState(() {
                _theirs = theirs;
                _player = null;
              }),
            ),
          if (_otherKind == _cardKind || !_theirs)
            field(
              _otherKind == _cardKind
                  ? l10n.livePlayer
                  : l10n.livePlayerOptional,
              'player',
              value: _player,
              noneLabel: _otherKind == _cardKind ? null : l10n.liveNoName,
              placeholder: _otherKind == _cardKind ? null : l10n.liveNoName,
              onPicked: (id) => _player = id,
            ),
        ]);
    }

    final daan = _daanText(l10n);

    return Column(
      key: const ValueKey('live-add-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (daan != null)
                  Padding(
                    key: _daanKey,
                    padding: const EdgeInsets.only(bottom: 14),
                    child: SettingsDaan(
                      key: const ValueKey('live-add-daan'),
                      text: daan,
                      inSheet: true,
                    ),
                  ),
                for (final (i, w) in body.indexed) ...[
                  if (i > 0) const SizedBox(height: 12),
                  w,
                ],
                // De minuut staat al goed: onderaan.
                const Padding(
                  padding: EdgeInsets.only(top: 14, bottom: 12),
                  child: StickerDivider(),
                ),
                _Field(
                  label: l10n.liveMinute,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: LiveMinuteField(
                      key: const ValueKey('live-add-minute'),
                      value: _minute,
                      onChanged: (v) => _minute = v,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        SettingsSaveButton(
          key: const ValueKey('live-add-submit'),
          label: l10n.liveAddSubmit,
          loading: _busy,
          onPressed: _busy || !_canSubmit ? null : () => unawaited(_submit()),
        ),
      ],
    );
  }
}

String _label(LivePickerPlayer p) =>
    p.shirtNumber == null ? p.name : '${p.shirtNumber} · ${p.name}';

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [SettingsFieldLabel(label, field: child)],
    );
  }
}

class _PickerButton extends StatelessWidget {
  const _PickerButton({
    super.key,
    required this.text,
    required this.empty,
    required this.onTap,
  });

  final String text;
  final bool empty;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LivePickerSticker(text: text, empty: empty, onTap: onTap);
  }
}

/// Keuze uit de spelerslijst; [id] `null` = "niemand", [extra] = de extra
/// regel (het eigen doelpunt van de tegenstander).
class _Picked {
  const _Picked(this.id, {this.extra = false});

  final int? id;
  final bool extra;
}

/// De spelerslijst in een sheet: met een opstelling veld en bank apart
/// (de relevante groep bovenaan), anders alle aanwezigen.
class _PlayerList extends StatelessWidget {
  const _PlayerList({
    required this.pickers,
    required this.current,
    required this.exclude,
    required this.benchFirst,
    required this.noneLabel,
    required this.l10n,
    this.extraLabel,
    this.extraSelected = false,
  });

  final LivePickers pickers;
  final int? current;
  final int? exclude;
  final bool benchFirst;
  final String? noneLabel;
  final AppLocalizations l10n;

  /// Een regel boven de spelers die geen speler is.
  final String? extraLabel;
  final bool extraSelected;

  @override
  Widget build(BuildContext context) {
    List<LivePickerPlayer> without(List<LivePickerPlayer> list) => [
      for (final p in list)
        if (p.id != exclude) p,
    ];
    final groups = <(String, List<LivePickerPlayer>)>[
      if (pickers.hasLineup) ...[
        if (benchFirst) (l10n.liveBench, without(pickers.bench)),
        (l10n.liveOnField, without(pickers.onField)),
        if (!benchFirst) (l10n.liveBench, without(pickers.bench)),
      ] else
        (l10n.livePlayers, without(pickers.players)),
    ];

    OptionRow option(String label, int? id, Key key) => OptionRow(
      key: key,
      label: label,
      selected: !extraSelected && id == current,
      onTap: () => Navigator.of(context).pop(_Picked(id)),
    );
    final boards = [
      if (extraLabel case final extra?)
        OptionCard(
          options: [
            OptionRow(
              key: const ValueKey('live-player-opponent-own-goal'),
              label: extra,
              selected: extraSelected,
              onTap: () =>
                  Navigator.of(context).pop(const _Picked(null, extra: true)),
            ),
          ],
        ),
      if (noneLabel case final none?)
        OptionCard(
          options: [option(none, null, const ValueKey('live-player-none'))],
        ),
      for (final (label, players) in groups)
        if (players.isNotEmpty)
          OptionCard(
            title: label,
            options: [
              for (final p in players)
                option(_label(p), p.id, ValueKey('live-player-${p.id}')),
            ],
          ),
    ];
    return Column(
      key: const ValueKey('live-player-list'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, board) in boards.indexed) ...[
          if (i > 0) const SizedBox(height: 18),
          board,
        ],
        const SizedBox(height: 8),
      ],
    );
  }
}
