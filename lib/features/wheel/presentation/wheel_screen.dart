import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../event/presentation/widgets/event_sticker.dart';
import '../../settings/presentation/widgets/settings_ui.dart';
import '../application/wheel_controller.dart';
import '../data/models/wheel_models.dart';
import 'widgets/wheel_painter.dart';
import 'widgets/wheel_spinner.dart';
import 'widgets/wheel_ui.dart';

/// Het "Radje van onfortuin" (`Pages/Wheel.tsx` in de PWA): kies wie er
/// meedoet, draai, en de winnaar kan als vlagger aan de eerstvolgende
/// wedstrijd. De app kiest de winnaar zelf en legt de draai vast; het rad
/// maakt geen boetes. Verwijderen en (ont)koppelen alleen bij `can_delete`
/// (trainer of wie draaide).
class WheelScreen extends ConsumerStatefulWidget {
  const WheelScreen({super.key});

  @override
  ConsumerState<WheelScreen> createState() => _WheelScreenState();
}

class _WheelScreenState extends ConsumerState<WheelScreen> {
  final _spinner = GlobalKey<WheelSpinnerState>();
  final _confetti = GlobalKey<ConfettiBurstState>();

  bool _spinning = false;
  WheelPlayer? _winner;

  /// Een 422 (geen wedstrijd, ongeldige winnaar) staat inline in beeld.
  String? _inlineError;

  /// Draaien waar nu een verzoek voor loopt.
  final Set<int> _busy = {};

  WheelController _controller(int teamId) =>
      ref.read(wheelControllerProvider(teamId).notifier);

  Future<void> _refresh(int teamId) async {
    final error = await _controller(teamId).refresh();
    if (error != null && mounted) {
      showWheelError(
        context,
        AppLocalizations.of(context).wheelLoadError,
        error,
      );
    }
  }

  void _resetResult(int teamId) {
    _controller(teamId).forgetLastSpin();
    setState(() {
      _winner = null;
      _inlineError = null;
    });
  }

  void _toggle(int teamId, String key) {
    unawaited(Haptics.selection());
    _controller(teamId).toggle(key);
    _resetResult(teamId);
  }

  void _fill(int teamId, Iterable<String> keys) {
    unawaited(Haptics.selection());
    _controller(teamId).fill(keys);
    _resetResult(teamId);
  }

  void _clear(int teamId) {
    unawaited(Haptics.selection());
    _controller(teamId).clear();
    _resetResult(teamId);
  }

  Future<void> _spin(int teamId, WheelState state) async {
    final controller = _controller(teamId);
    final candidates = state.candidates;
    final index = controller.pickWinnerIndex();
    if (index == null || _spinning) return;
    controller.forgetLastSpin();
    setState(() {
      _spinning = true;
      _winner = null;
      _inlineError = null;
    });
    unawaited(Haptics.light());
    await _spinner.currentState?.spinTo(index);
    if (!mounted) return;
    final winner = candidates[index];
    setState(() {
      _spinning = false;
      _winner = winner;
    });
    _confetti.currentState?.fire();
    unawaited(Haptics.success());
    final line = presenterLineForWheel(
      AppLocalizations.of(context),
      winner.name,
    );
    showPresenterNote(context, line.title, body: line.body);

    final result = await controller.recordSpin(
      winner: winner,
      candidates: candidates,
    );
    if (!mounted || result.error == null) return;
    _handleError(AppLocalizations.of(context).wheelRecordFailed, result.error);
  }

  /// 422 inline (met trilling), al het andere als toast.
  void _handleError(String title, Object? error) {
    final l10n = AppLocalizations.of(context);
    final inline = wheelValidationText(l10n, error);
    if (inline != null) {
      unawaited(Haptics.error());
      setState(() => _inlineError = inline);
    } else {
      showWheelError(context, title, error);
    }
  }

  /// Voert [request] uit voor draai [spinId]; geeft de fout terug.
  Future<Object?> _spinAction(
    int spinId,
    Future<Object?> Function() request,
    String success,
  ) async {
    if (_busy.contains(spinId)) return null;
    unawaited(Haptics.light());
    setState(() {
      _busy.add(spinId);
      _inlineError = null;
    });
    final error = await request();
    if (!mounted) return error;
    setState(() => _busy.remove(spinId));
    final l10n = AppLocalizations.of(context);
    if (error == null) {
      showWheelSuccess(context, success);
    } else {
      _handleError(l10n.wheelActionFailed, error);
    }
    return error;
  }

  Future<Object?> _assign(int teamId, int spinId) => _spinAction(
    spinId,
    () => _controller(teamId).assign(spinId),
    AppLocalizations.of(context).wheelAssigned,
  );

  Future<Object?> _unassign(int teamId, int spinId) => _spinAction(
    spinId,
    () => _controller(teamId).unassign(spinId),
    AppLocalizations.of(context).wheelUnassigned,
  );

  Future<void> _delete(int teamId, int spinId, {bool undo = false}) async {
    final l10n = AppLocalizations.of(context);
    if (!await confirmWheelDelete(
      context,
      undo ? l10n.wheelUndoConfirm : l10n.wheelDeleteConfirm,
    )) {
      return;
    }
    if (!mounted) return;
    final wasLast =
        ref.read(wheelControllerProvider(teamId)).value?.lastSpinId == spinId;
    final error = await _spinAction(
      spinId,
      () => _controller(teamId).deleteSpin(spinId),
      l10n.wheelDeleted,
    );
    // De net gedraaide winnaar is weg: de winnaarskaart ook.
    if (mounted && error == null && wasLast) setState(() => _winner = null);
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(wheelControllerProvider(teamId));
    final state = async.value;

    final List<Widget> content;
    if (state != null) {
      content = [
        SliverReveal(
          sliver: SliverMainAxisGroup(slivers: _content(teamId, state)),
        ),
      ];
    } else if (async.hasError) {
      content = [
        SliverToBoxAdapter(
          child: EmptyState(
            key: const ValueKey('wheel-error'),
            icon: PhosphorIconsDuotone.warningCircle,
            title: l10n.wheelLoadError,
            description: wheelErrorText(l10n, async.error),
            action: PrimaryButton(
              key: const ValueKey('wheel-retry'),
              label: l10n.retry,
              onPressed: () => _refresh(teamId),
            ),
          ),
        ),
      ];
    } else {
      content = const [
        SliverToBoxAdapter(
          child: Column(
            key: ValueKey('wheel-loading'),
            children: [
              Skeleton(height: 320, radius: AssistjeTokens.radius2xl),
              SizedBox(height: 12),
              SkeletonList(count: 4),
            ],
          ),
        ),
      ];
    }

    // Titel in de topbar. Zelfde key als de placeholder: de shell-tests
    // lezen de schermtitel via `placeholder-title`.
    return ShellBar(
      title: l10n.navWheel,
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        key: const ValueKey('wheel-screen'),
        body: AppRefresh(
          onRefresh: () => _refresh(teamId),
          padding: EdgeInsets.fromLTRB(
            wheelSide(context),
            ShellInsets.top(context),
            wheelSide(context),
            ShellInsets.bottom(context),
          ),
          slivers: content,
        ),
      ),
    );
  }

  List<Widget> _content(int teamId, WheelState state) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final gap = wheelGap(context);
    final candidates = state.candidates;
    final winner = _winner;
    final inlineError = _inlineError;
    final tooFew = candidates.length < 2 && !_spinning;

    final spin = PrimaryButton(
      key: const ValueKey('wheel-spin'),
      label: _spinning ? l10n.wheelSpinning : l10n.wheelSpin,
      // Licht: de hoofdactie over de hele breedte, 52 hoog.
      expand: !dark,
      onPressed: candidates.length < 2 || _spinning
          ? null
          : () => _spin(teamId, state),
    );

    return [
      SliverToBoxAdapter(
        child: ConfettiBurst(
          key: _confetti,
          alignment: Alignment.center,
          numberOfParticles: 40,
          // Licht: de stickerkleuren van het rad; donker het casino-goud.
          colors: dark
              ? const [
                  wheelGold,
                  wheelGoldLight,
                  wheelGoldDark,
                  Color(0xFFFFF7D0),
                ]
              : const [
                  AssistjeDesign.grass,
                  AssistjeDesign.sun,
                  AssistjeDesign.ice,
                  AssistjeDesign.peach,
                  AssistjeDesign.lilac,
                ],
          child: AppCard(
            key: const ValueKey('wheel-card'),
            padding: const EdgeInsets.all(20),
            // Licht: alleen de knop is tikbaar; het rad heeft zijn eigen
            // harde schaduw (stickervel, regel 2).
            lifted: dark,
            child: Column(
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: WheelSpinner(
                    key: _spinner,
                    names: [for (final c in candidates) c.name],
                    semanticLabel: l10n.wheelSemantics(candidates.length),
                  ),
                ),
                const SizedBox(height: 20),
                if (dark)
                  spin
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: spin,
                  ),
                if (dark && tooFew) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.wheelMinPlayers,
                    key: const ValueKey('wheel-min-hint'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: t.muted),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      // Licht: Daan zegt dat er nog te weinig mensen meedoen (stickervel,
      // regel 6). Na een draai praat hij via zijn kaartje, dus nooit twee.
      if (!dark && tooFew)
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: gap),
            child: DaanBubble(
              key: const ValueKey('wheel-min-hint'),
              text: l10n.wheelMinPlayers,
            ),
          ),
        ),
      if (winner != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: dark ? gap : gap + 4),
            child: _WinnerCard(
              winner: winner,
              state: state,
              busy:
                  state.lastSpinId != null && _busy.contains(state.lastSpinId),
              onAssign: (spinId) => _assign(teamId, spinId),
              onUndo: (spinId) => _delete(teamId, spinId, undo: true),
            ),
          ),
        ),
      if (inlineError != null)
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(4, gap, 4, 0),
            child: Text(
              inlineError,
              key: const ValueKey('wheel-inline-error'),
              // Licht: klein in dangerText (nooit het rood van het thema).
              style: dark
                  ? const TextStyle(fontSize: 14, color: StatusColors.red600)
                  : SettingsHint.boardErrorStyle,
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.only(top: gap),
          child: _ParticipantsCard(
            state: state,
            enabled: !_spinning,
            onToggle: (key) => _toggle(teamId, key),
            onFill: (keys) => _fill(teamId, keys),
            onClear: () => _clear(teamId),
          ),
        ),
      ),
      if (state.overview.recentSpins.isNotEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: gap),
            child: _RecentSpinsCard(
              spins: state.overview.recentSpins,
              match: state.overview.upcomingMatch,
              busy: _busy,
              onAssign: (id) => _assign(teamId, id),
              onUnassign: (id) => _unassign(teamId, id),
              onDelete: (id) => _delete(teamId, id),
            ),
          ),
        ),
    ];
  }
}

/// De winnaarskaart met koppelen en "Foutje?", als gele sticker.
class _WinnerCard extends StatelessWidget {
  const _WinnerCard({
    required this.winner,
    required this.state,
    required this.busy,
    required this.onAssign,
    required this.onUndo,
  });

  final WheelPlayer winner;
  final WheelState state;
  final bool busy;
  final void Function(int spinId) onAssign;
  final void Function(int spinId) onUndo;

  @override
  Widget build(BuildContext context) {
    if (!AssistjeDesign.of(context).dark) return _board(context);
    final l10n = AppLocalizations.of(context);
    final spinId = state.lastSpinId;
    final match = state.overview.upcomingMatch;
    final assigned = state.lastSpin?.eventId != null;

    // Een gele sticker met inkrand en harde schaduw, het witte pilletje
    // erboven (zoals "Winterstop") en de naam in Archivo Black.
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    const ink = AssistjeDesign.ink;

    Widget pill(String text, {IconData? icon, double size = 12}) => Container(
      padding: EdgeInsets.fromLTRB(icon == null ? 10 : 8, 5, 12, 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: ink, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: ink),
            const SizedBox(width: 6),
          ],
          Text(
            text.toUpperCase(),
            style: DesignType.cond(
              fontSize: size,
              color: ink,
              height: 1,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );

    final card = Container(
      key: const ValueKey('wheel-winner'),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: AssistjeDesign.sun,
        borderRadius: BorderRadius.circular(design.fieldCorner),
        border: Border.all(
          color: design.dark ? t.lineSoft : ink,
          width: AssistjeDesign.stickerBorder,
        ),
        boxShadow: design.shadow(StickerLift.card),
      ),
      child: Column(
        children: [
          pill(l10n.wheelWinnerLabel),
          const SizedBox(height: 14),
          Text(
            winner.name,
            key: const ValueKey('wheel-winner-name'),
            textAlign: TextAlign.center,
            style: DesignType.wide(fontSize: 30, color: ink, height: 1.1),
          ),
          if (winner.isGuest || winner.isStaff)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: pill(
                winner.isStaff ? l10n.wheelStaffBadge : l10n.wheelGuestBadge,
                size: 11,
              ),
            ),
          if (spinId != null && match != null && !assigned)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: AppButtonBase(
                key: const ValueKey('wheel-winner-assign'),
                label: l10n.wheelAssignTo(match.label, match.date),
                background: t.primary,
                foreground: t.primaryContrast,
                size: AppButtonSize.sm,
                onPressed: busy ? null : () => onAssign(spinId),
              ),
            ),
          if (spinId != null && match != null && assigned)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(PhosphorIconsBold.check, size: 16, color: ink),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      l10n.wheelAssignedOn(match.date),
                      key: const ValueKey('wheel-winner-assigned'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (spinId != null && match == null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                l10n.wheelNoMatch,
                key: const ValueKey('wheel-winner-no-match'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.35,
                  color: ink.withValues(alpha: 0.75),
                ),
              ),
            ),
          if (spinId != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SecondaryButton(
                key: const ValueKey('wheel-winner-undo'),
                label: l10n.wheelUndo,
                icon: const Icon(PhosphorIconsBold.arrowCounterClockwise),
                size: AppButtonSize.sm,
                onPressed: busy ? null : () => onUndo(spinId),
              ),
            ),
        ],
      ),
    );
    return card;
  }

  /// Licht: een zon-gele sticker (zon = winnaar, stickervel regel 3) met
  /// inkrand en zonder schaduw, want de kaart zelf is niet tikbaar (regel 2);
  /// alleen de knoppen erin hebben er een. Het label en de gast/staf-badge
  /// als [EventStickerTag], de naam in Archivo Black. De winnaar is het ene
  /// schuine ding op het scherm (regel 5).
  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final spinId = state.lastSpinId;
    final match = state.overview.upcomingMatch;
    final assigned = state.lastSpin?.eventId != null;
    const ink = AssistjeDesign.ink;

    final card = Container(
      key: const ValueKey('wheel-winner'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        color: AssistjeDesign.sun,
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
        border: Border.all(color: ink, width: AssistjeDesign.stickerBorder),
      ),
      child: Column(
        children: [
          EventStickerTag(
            key: const ValueKey('wheel-winner-label'),
            label: l10n.wheelWinnerLabel,
          ),
          const SizedBox(height: 14),
          Text(
            winner.name,
            key: const ValueKey('wheel-winner-name'),
            textAlign: TextAlign.center,
            style: DesignType.wide(fontSize: 30, color: ink, height: 1.1),
          ),
          if (winner.isGuest || winner.isStaff)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: EventStickerTag(
                key: const ValueKey('wheel-winner-badge'),
                label: winner.isStaff
                    ? l10n.wheelStaffBadge
                    : l10n.wheelGuestBadge,
                // Staf lila, gast wit (op zon valt een gele badge weg).
                background: winner.isStaff ? AssistjeDesign.lilac : null,
                small: true,
              ),
            ),
          if (spinId != null && match != null && !assigned)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              // De hoofdactie: de clubkleur.
              child: AppButtonBase(
                key: const ValueKey('wheel-winner-assign'),
                label: l10n.wheelAssignTo(match.label, match.date),
                background: t.primary,
                foreground: t.primaryContrast,
                size: AppButtonSize.sm,
                onPressed: busy ? null : () => onAssign(spinId),
              ),
            ),
          if (spinId != null && match != null && assigned)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(PhosphorIconsBold.check, size: 16, color: ink),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      l10n.wheelAssignedOn(match.date),
                      key: const ValueKey('wheel-winner-assigned'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (spinId != null && match == null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                l10n.wheelNoMatch,
                key: const ValueKey('wheel-winner-no-match'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, height: 1.35, color: ink),
              ),
            ),
          if (spinId != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SecondaryButton(
                key: const ValueKey('wheel-winner-undo'),
                label: l10n.wheelUndo,
                icon: const Icon(PhosphorIconsBold.arrowCounterClockwise),
                size: AppButtonSize.sm,
                onPressed: busy ? null : () => onUndo(spinId),
              ),
            ),
        ],
      ),
    );
    return Transform.rotate(
      key: const ValueKey('wheel-winner-tilt'),
      angle: -2 * math.pi / 180,
      child: card,
    );
  }
}

/// "Wie doet er mee?": de vulknoppen en een vinkje per deelnemer.
class _ParticipantsCard extends StatelessWidget {
  const _ParticipantsCard({
    required this.state,
    required this.enabled,
    required this.onToggle,
    required this.onFill,
    required this.onClear,
  });

  final WheelState state;
  final bool enabled;
  final void Function(String key) onToggle;
  final void Function(List<String> keys) onFill;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final players = state.overview.players;
    final roster = [
      for (final p in players)
        if (p.isRoster) p,
    ];
    final guests = [
      for (final p in players)
        if (p.isGuest) p,
    ];
    final staff = [
      for (final p in players)
        if (p.isStaff && !p.isGuest) p,
    ];
    final present = state.presentKeys;
    final bench = state.benchKeys;
    final preset = state.overview.preset;
    final dark = AssistjeDesign.of(context).dark;

    Widget section(String title, List<WheelPlayer> list) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Licht: de delen gescheiden door een stippellijn.
        if (!dark) ...[const SizedBox(height: 10), const StickerDivider()],
        Padding(
          padding: EdgeInsets.fromLTRB(4, dark ? 16 : 12, 4, 4),
          child: WheelCardTitle(title, color: t.muted),
        ),
        for (final p in list) _tile(context, p),
      ],
    );

    // Het label staat boven de kaart (SectionLabel). Licht: plat, want er
    // staan alleen vinkjes en knoppen in (stickervel, regel 2).
    final card = AppCard(
      key: const ValueKey('wheel-participants'),
      padding: const EdgeInsets.all(12),
      lifted: dark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _fillButton(
                context,
                key: const ValueKey('wheel-fill-team'),
                label: l10n.wheelFillTeam,
                onTap: enabled ? () => onFill(state.teamKeys) : null,
              ),
              if (present.isNotEmpty)
                _fillButton(
                  context,
                  key: const ValueKey('wheel-fill-present'),
                  label: l10n.wheelFillPresent(present.length),
                  onTap: enabled ? () => onFill(present) : null,
                ),
              if (bench.isNotEmpty)
                _fillButton(
                  context,
                  key: const ValueKey('wheel-fill-bench'),
                  label: l10n.wheelFillBench(bench.length),
                  onTap: enabled ? () => onFill(bench) : null,
                ),
              _fillButton(
                context,
                key: const ValueKey('wheel-fill-clear'),
                label: l10n.wheelFillClear,
                onTap: enabled ? onClear : null,
              ),
            ],
          ),
          // Welk event de vulknoppen bedoelen.
          if (preset != null && (present.isNotEmpty || bench.isNotEmpty))
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
              child: Text(
                '${preset.date} · ${preset.label}',
                key: const ValueKey('wheel-preset'),
                style: TextStyle(fontSize: dark ? 12 : 13, color: t.muted),
              ),
            ),
          const SizedBox(height: 8),
          if (players.isEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                l10n.wheelNoPlayers,
                style: TextStyle(fontSize: 14, color: t.muted),
              ),
            ),
          for (final p in roster) _tile(context, p),
          if (guests.isNotEmpty) section(l10n.wheelGuests, guests),
          if (staff.isNotEmpty) section(l10n.wheelStaff, staff),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [SectionLabel(l10n.wheelParticipantsTitle), card],
    );
  }

  /// Een vulknop: een witte stickerknop (het is een actie, geen keuze).
  Widget _fillButton(
    BuildContext context, {
    required Key key,
    required String label,
    required VoidCallback? onTap,
  }) {
    return SecondaryButton(
      key: key,
      label: label,
      size: AppButtonSize.sm,
      onPressed: onTap,
    );
  }

  Widget _tile(BuildContext context, WheelPlayer player) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return StickerCheckTile(
      key: ValueKey('wheel-player-${player.key}'),
      value: state.selected.contains(player.key),
      onChanged: enabled ? (_) => onToggle(player.key) : null,
      titleText: player.name,
      badge: player.isGuest ? l10n.wheelGuestBadge : null,
      title: Text(
        player.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 15, color: t.ink),
      ),
    );
  }
}

/// "Laatste 10 draaien" met koppelen/ontkoppelen en verwijderen.
class _RecentSpinsCard extends StatelessWidget {
  const _RecentSpinsCard({
    required this.spins,
    required this.match,
    required this.busy,
    required this.onAssign,
    required this.onUnassign,
    required this.onDelete,
  });

  final List<WheelSpin> spins;
  final WheelMatch? match;
  final Set<int> busy;
  final void Function(int id) onAssign;
  final void Function(int id) onUnassign;
  final void Function(int id) onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final match = this.match;

    // Licht: plat, alleen de knoppen in de rijen zijn tikbaar.
    final card = AppCard(
      key: const ValueKey('wheel-recent'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      lifted: AssistjeDesign.of(context).dark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, spin) in spins.indexed) ...[
            if (index > 0) const StickerDivider(indent: 16, endIndent: 16),
            _row(context, spin, match),
          ],
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [SectionLabel(l10n.wheelRecentTitle), card],
    );
  }

  /// Licht: de vlaggersbeurt als perzik label (dienst, stickervel regel 3);
  /// met ontkoppelen een sticker met schaduw, anders plat. Elders gekoppeld
  /// een wit label; koppelen een witte stickerknop; verwijderen een
  /// icoonknop van 44.
  Widget _boardRow(BuildContext context, WheelSpin spin, WheelMatch? match) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final isBusy = busy.contains(spin.id);
    final assignedHere =
        spin.eventId != null && match != null && spin.eventId == match.id;
    final assignedElsewhere = spin.eventId != null && !assignedHere;
    final unassign = spin.canDelete && !isBusy
        ? () => onUnassign(spin.id)
        : null;

    return Padding(
      key: ValueKey('wheel-spin-${spin.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 140),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: spin.winnerName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AssistjeDesign.ink,
                    ),
                  ),
                  if (spin.drawnBy case final by?)
                    TextSpan(
                      text: ' · ${l10n.wheelDrawnBy(by)}',
                      style: TextStyle(color: t.muted),
                    ),
                ],
              ),
              style: const TextStyle(fontSize: 15, height: 1.3),
            ),
          ),
          if (spin.drawnAt case final at?)
            Text(
              wheelSpinDate(at),
              style: TextStyle(fontSize: 13, color: t.muted),
            ),
          if (assignedHere)
            if (unassign != null)
              Semantics(
                button: true,
                child: EventChoiceSticker(
                  key: ValueKey('wheel-spin-${spin.id}-unassign'),
                  onTap: unassign,
                  fill: AssistjeDesign.peach,
                  radius: 999,
                  padding: const EdgeInsets.fromLTRB(10, 14, 12, 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        PhosphorIconsBold.check,
                        size: 14,
                        color: AssistjeDesign.ink,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          l10n.wheelFlaggerOn(match.date).toUpperCase(),
                          style: DesignType.cond(
                            fontSize: 12,
                            color: AssistjeDesign.ink,
                            height: 1.15,
                            letterSpacing: 12 * 0.06,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              EventStickerTag(
                key: ValueKey('wheel-spin-${spin.id}-unassign'),
                label: l10n.wheelFlaggerOn(match.date),
                background: AssistjeDesign.peach,
                leading: const Icon(
                  PhosphorIconsBold.check,
                  size: 14,
                  color: AssistjeDesign.ink,
                ),
              ),
          if (assignedElsewhere)
            EventStickerTag(
              key: ValueKey('wheel-spin-${spin.id}-elsewhere'),
              label: l10n.wheelAssignedElsewhere,
            ),
          if (spin.eventId == null && match != null && spin.canDelete)
            AppButtonBase(
              key: ValueKey('wheel-spin-${spin.id}-assign'),
              label: l10n.wheelAssignShort,
              background: t.surface,
              foreground: t.ink,
              variant: AppButtonVariant.secondary,
              size: AppButtonSize.sm,
              onPressed: isBusy ? null : () => onAssign(spin.id),
            ),
          if (spin.canDelete)
            StickerIconButton(
              key: ValueKey('wheel-spin-${spin.id}-delete'),
              label: l10n.wheelDeleteSpin,
              icon: const Icon(PhosphorIconsBold.x, size: 16),
              onTap: isBusy ? null : () => onDelete(spin.id),
            ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, WheelSpin spin, WheelMatch? match) {
    if (!AssistjeDesign.of(context).dark) {
      return _boardRow(context, spin, match);
    }
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final isBusy = busy.contains(spin.id);
    final assignedHere =
        spin.eventId != null && match != null && spin.eventId == match.id;
    final assignedElsewhere = spin.eventId != null && !assignedHere;

    return Padding(
      key: ValueKey('wheel-spin-${spin.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 140),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: spin.winnerName,
                    style: TextStyle(fontWeight: FontWeight.w700, color: t.ink),
                  ),
                  if (spin.drawnBy case final by?)
                    TextSpan(
                      text: ' · ${l10n.wheelDrawnBy(by)}',
                      style: TextStyle(color: t.muted),
                    ),
                ],
              ),
              style: const TextStyle(fontSize: 14),
            ),
          ),
          if (spin.drawnAt case final at?)
            Text(
              wheelSpinDate(at),
              style: TextStyle(fontSize: 12, color: t.muted),
            ),
          if (assignedHere)
            AppPill(
              key: ValueKey('wheel-spin-${spin.id}-unassign'),
              icon: PhosphorIconsBold.check,
              label: l10n.wheelFlaggerOn(match.date),
              selected: true,
              selectedColor: AssistjeDesign.chosenPresent,
              selectedForeground: AssistjeDesign.gainInk,
              onTap: spin.canDelete && !isBusy
                  ? () => onUnassign(spin.id)
                  : null,
            ),
          if (assignedElsewhere)
            AppPill(
              key: ValueKey('wheel-spin-${spin.id}-elsewhere'),
              label: l10n.wheelAssignedElsewhere,
            ),
          if (spin.eventId == null && match != null && spin.canDelete)
            // `btn('secondary', 'sm')`.
            AppButtonBase(
              key: ValueKey('wheel-spin-${spin.id}-assign'),
              label: l10n.wheelAssignShort,
              background: t.surface,
              foreground: t.ink,
              border: t.line,
              size: AppButtonSize.sm,
              onPressed: isBusy ? null : () => onAssign(spin.id),
            ),
          if (spin.canDelete)
            IconButton(
              key: ValueKey('wheel-spin-${spin.id}-delete'),
              tooltip: l10n.wheelDeleteSpin,
              color: t.muted,
              icon: const Icon(PhosphorIconsBold.x, size: 16),
              onPressed: isBusy ? null : () => onDelete(spin.id),
            ),
        ],
      ),
    );
  }
}
