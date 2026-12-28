import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../data/models/live_models.dart';
import 'live_board.dart';
import 'live_ui.dart';

/// Eén schot vastleggen: [side] `us`/`opp`, raak of mis, en bij ons
/// eventueel de nemer.
typedef LiveShootoutKickCallback =
    Future<void> Function(String side, bool scored, int? playerId);

/// De strafschoppenserie (`ShootoutBoard.tsx`): per kant een rij bolletjes
/// (thuis boven, uit onder) met het aantal raak, de winnaar zodra die er is,
/// en voor wie bijhoudt per kant Raak/Mis, de laatste terug en wissen.
///
/// Zonder [onKick] is het alleen kijken (meekijkers, spelers zonder
/// `lineup`). Snel tikken gaat voor alles: één tik is één schot; de nemer
/// kiezen mag maar hoeft niet, en is na elk schot van ons weer leeg.
/// Na vijf per kant loopt de rij door (sudden death); de server zegt wanneer
/// het beslist is.
///
/// Stickervel: raak gras en gemist roze, allebei met inkrand; het aantal in een
/// tegeltje, dat van ons zon-geel zoals op het scorebord; wie bijhoudt tikt per
/// kant in een crème paneel. Niets staat scheef: dat is het scorebord al.
class LiveShootoutBoard extends StatefulWidget {
  const LiveShootoutBoard({
    super.key,
    required this.match,
    this.busy = false,
    this.onKick,
    this.onUndo,
    this.onClear,
  });

  final LiveMatch match;
  final bool busy;
  final LiveShootoutKickCallback? onKick;
  final Future<void> Function()? onUndo;
  final Future<void> Function()? onClear;

  @override
  State<LiveShootoutBoard> createState() => _LiveShootoutBoardState();
}

class _LiveShootoutBoardState extends State<LiveShootoutBoard> {
  /// De gekozen nemer voor het volgende schot van ons.
  int? _shooter;

  LiveShootout get _shootout => widget.match.clock.shootout!;
  bool get _canEdit => widget.onKick != null;

  Future<void> _kick(String side, bool scored) async {
    if (widget.busy || !_canEdit) return;
    unawaited(scored ? Haptics.success() : Haptics.light());
    final shooter = side == 'us' ? _shooter : null;
    if (side == 'us') setState(() => _shooter = null);
    await widget.onKick!(side, scored, shooter);
  }

  Future<void> _clear() async {
    final l10n = AppLocalizations.of(context);
    if (widget.busy || widget.onClear == null) return;
    final ok = await confirmLive(
      context,
      title: l10n.liveShootoutClear(widget.match.sport),
      message: l10n.liveShootoutClearBody,
      confirmLabel: l10n.liveShootoutClearLabel,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await widget.onClear!();
  }

  Future<void> _pickShooter() async {
    final l10n = AppLocalizations.of(context);
    final players = widget.match.pickers?.players ?? const [];
    final picked = await showAppSheet<({int? id})>(
      context: context,
      title: l10n.liveShootoutShooter,
      scrollable: true,
      builder: (sheetContext) {
        OptionRow option(String label, int? id, Key key) => OptionRow(
          key: key,
          label: label,
          selected: id == _shooter,
          onTap: () => Navigator.of(sheetContext).pop((id: id)),
        );
        return OptionCard(
          key: const ValueKey('live-shooter-list'),
          options: [
            option(l10n.liveNone, null, const ValueKey('live-shooter-none')),
            for (final p in players)
              option(_playerLabel(p), p.id, ValueKey('live-shooter-${p.id}')),
          ],
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() => _shooter = picked.id);
  }

  String? get _shooterName {
    for (final p
        in widget.match.pickers?.players ?? const <LivePickerPlayer>[]) {
      if (p.id == _shooter) return _playerLabel(p);
    }
    return null;
  }

  /// Zie de klasse.
  Widget _board(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final event = widget.match.event;
    final shootout = _shootout;
    final weAreHome = event.weAreHome;
    final homeName = event.homeTeam ?? l10n.liveHome;
    final awayName = event.awayTeam ?? l10n.liveAway;
    final ourName = weAreHome ? homeName : awayName;
    final theirName = weAreHome ? awayName : homeName;
    final won = shootout.winner == 'us';
    final busy = widget.busy;
    final players = widget.match.pickers?.players ?? const [];
    final shooterName = _shooterName;

    Widget row(String side, String name, List<LiveShootoutKick> kicks) =>
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: _KickRow(
            key: ValueKey('live-shootout-row-$side'),
            name: name,
            kicks: kicks,
            slots: shootout.slots,
            ours: side == 'us',
          ),
        );
    final us = row('us', ourName, shootout.us);
    final opp = row('opp', theirName, shootout.opp);

    // De kleuren van de bolletjes, zodat een tik leest als wat hij zet.
    Widget kick(String side, {required bool scored}) => LiveButton(
      key: ValueKey('live-kick-$side-${scored ? 'scored' : 'missed'}'),
      label: scored ? l10n.liveShootoutScored : l10n.liveShootoutMissed,
      icon: Icon(
        scored ? PhosphorIconsBold.check : PhosphorIconsBold.x,
        size: 14,
      ),
      background: scored ? AssistjeDesign.grass : AssistjeDesign.chosenAbsent,
      foreground: AssistjeDesign.ink,
      expand: true,
      onPressed: busy ? null : () => _kick(side, scored),
    );

    // Eerst de nemer, dan raak of mis: een tik op Raak of Mis legt het schot
    // meteen vast, dus wie schiet staat erboven.
    Widget panel(String side, String name, {Widget? shooter}) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: LivePanel(
        key: ValueKey('live-kick-panel-$side'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsFieldLabel(name),
            if (shooter != null) ...[shooter, const SizedBox(height: 12)],
            Row(
              children: [
                Expanded(child: kick(side, scored: true)),
                const SizedBox(width: 10),
                Expanded(child: kick(side, scored: false)),
              ],
            ),
          ],
        ),
      ),
    );

    return Padding(
      key: const ValueKey('live-shootout'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            header: true,
            child: Text(
              l10n.liveShootout(widget.match.sport).toUpperCase(),
              style: SectionLabel.style(t.ink),
            ),
          ),
          if (weAreHome) ...[us, opp] else ...[opp, us],
          if (shootout.winner != null) ...[
            const SizedBox(height: 12),
            LivePanel(
              key: const ValueKey('live-shootout-winner'),
              fill: won ? AssistjeDesign.grass : AssistjeDesign.chosenAbsent,
              child: Text(
                won
                    ? l10n.liveShootoutWinUs(widget.match.sport, ourName)
                    : l10n.liveShootoutWinThem(widget.match.sport, theirName),
                textAlign: TextAlign.center,
                style: DesignType.wide(
                  fontSize: 15,
                  height: 1.25,
                  color: AssistjeDesign.ink,
                ),
              ),
            ),
          ],
          if (_canEdit && shootout.winner == null) ...[
            panel(
              'us',
              ourName,
              shooter: players.isEmpty
                  ? null
                  : LivePickerSticker(
                      key: const ValueKey('live-shooter'),
                      text: shooterName ?? l10n.liveShootoutShooter,
                      empty: shooterName == null,
                      onTap: busy ? null : _pickShooter,
                    ),
            ),
            panel('opp', theirName),
          ],
          if (_canEdit) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (shootout.hasKicks && widget.onUndo != null)
                  LiveQuietSticker(
                    key: const ValueKey('live-shootout-undo'),
                    label: l10n.liveShootoutUndo,
                    onTap: busy ? null : widget.onUndo,
                  ),
                if (widget.onClear != null)
                  LiveQuietSticker(
                    key: const ValueKey('live-shootout-clear'),
                    label: l10n.liveShootoutClear(widget.match.sport),
                    danger: true,
                    onTap: busy ? null : _clear,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _board(context);
  }
}

String _playerLabel(LivePickerPlayer p) =>
    p.shirtNumber == null ? p.name : '${p.shirtNumber} · ${p.name}';

/// Eén kant: naam, de bolletjes (raak, mis, nog te nemen) en het aantal raak.
/// VoiceOver leest het als één regel: "Team: 3 raak". Het aantal in een
/// tegeltje, zon-geel als het van [ours] is.
class _KickRow extends StatelessWidget {
  const _KickRow({
    super.key,
    required this.name,
    required this.kicks,
    required this.slots,
    required this.ours,
  });

  final String name;
  final List<LiveShootoutKick> kicks;
  final int slots;
  final bool ours;

  /// Who took which kick, as far as noted: "1 Sem · 3 Tim".
  String get _takers => [
    for (final (i, k) in kicks.indexed)
      if (k.player case final name? when name.isNotEmpty) '${i + 1} $name',
  ].join(' · ');

  /// Naam, bolletjes van 24 en het tegeltje. Bij grote tekst de bolletjes op
  /// een eigen regel.
  Widget _board(BuildContext context, int score) {
    final t = AssistjeTokens.of(context);
    Widget dot(int i) {
      final kick = i < kicks.length ? kicks[i] : null;
      return Container(
        key: kick == null
            ? null
            : ValueKey(
                'live-kick-${i + 1}-${kick.scored ? 'scored' : 'missed'}',
              ),
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: switch (kick?.scored) {
            true => AssistjeDesign.grass,
            false => AssistjeDesign.chosenAbsent,
            null => Colors.white,
          },
          border: Border.all(
            // Nog te nemen: dezelfde zachte inkt als de stippellijn.
            color: kick == null
                ? AssistjeDesign.dashedLine
                : AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
        ),
        child: kick == null
            ? null
            : Icon(
                kick.scored ? PhosphorIconsBold.check : PhosphorIconsBold.x,
                size: 13,
                color: AssistjeDesign.ink,
              ),
      );
    }

    final label = Text(
      name,
      maxLines: fitLines(context, 2),
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 15,
        height: 1.2,
        fontWeight: FontWeight.w700,
        color: t.ink,
      ),
    );
    final takers = _takers;
    final dots = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 5,
          runSpacing: 5,
          children: [for (var i = 0; i < slots; i++) dot(i)],
        ),
        if (takers.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              takers,
              key: const ValueKey('live-shootout-takers'),
              style: TextStyle(fontSize: 12, height: 1.3, color: t.inkSoft),
            ),
          ),
      ],
    );
    // Informeert alleen: rand zonder schaduw. Het cijfer breekt nooit.
    final tile = Container(
      key: ValueKey('live-shootout-score-${ours ? 'us' : 'opp'}'),
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: ours ? AssistjeDesign.sun : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          '$score',
          maxLines: 1,
          style: DesignType.wide(
            fontSize: 18,
            height: 1.1,
            color: AssistjeDesign.ink,
          ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ),
    );
    if (liveStacked(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: label),
              const SizedBox(width: 10),
              tile,
            ],
          ),
          const SizedBox(height: 6),
          dots,
        ],
      );
    }
    return Row(
      children: [
        SizedBox(width: 96, child: label),
        const SizedBox(width: 10),
        Expanded(child: dots),
        const SizedBox(width: 10),
        tile,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final score = kicks.where((k) => k.scored).length;
    final kickLabels = [
      for (var i = 0; i < kicks.length; i++)
        kicks[i].scored
            ? l10n.liveShootoutKickScored(i + 1)
            : l10n.liveShootoutKickMissed(i + 1),
      if (_takers.isNotEmpty) _takers,
    ];
    return Semantics(
      label: [l10n.liveShootoutRow(name, score), ...kickLabels].join(', '),
      excludeSemantics: true,
      child: _board(context, score),
    );
  }
}
