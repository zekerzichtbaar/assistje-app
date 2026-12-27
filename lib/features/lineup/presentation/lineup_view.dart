import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/models/team_membership.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../onboarding/application/screen_tips.dart';
import '../application/lineup_controller.dart';
import '../data/models/lineup_models.dart';
import 'widgets/field_painters.dart';
import 'widgets/lineup_bench.dart';
import 'widgets/lineup_field.dart';
import 'widgets/lineup_ui.dart';

/// De opstelling van wedstrijd [eventId] (`Pages/Trainer/Events/Lineup` in de
/// PWA): het veld van de sport met de posities van de formatie, de bank
/// eronder en — voor wie mag bewerken — slepen, tikken, formatie, C en delen.
/// Wie niet mag bewerken ziet de gedeelde opstelling, of "nog niet gedeeld".
class LineupView extends ConsumerStatefulWidget {
  const LineupView({super.key, required this.eventId});

  final int eventId;

  @override
  ConsumerState<LineupView> createState() => _LineupViewState();
}

class _LineupViewState extends ConsumerState<LineupView> {
  /// Aangetikte positie op het veld (C- en verwijderknop).
  String? _selectedSlot;

  /// Opgepakte bankspeler (tikken in plaats van slepen).
  int? _pickedId;

  /// Someone tapped an empty position without having a player.
  bool _playerFirst = false;
  final _benchKey = GlobalKey();

  /// Lopende opslagverzoeken.
  int _saving = 0;
  bool _publishing = false;

  LineupKey _key(int teamId) => (teamId: teamId, eventId: widget.eventId);

  LineupController _controller(int teamId) =>
      ref.read(lineupControllerProvider(_key(teamId)).notifier);

  void _clearSelection() {
    if (_selectedSlot == null && _pickedId == null) return;
    setState(() {
      _selectedSlot = null;
      _pickedId = null;
    });
  }

  /// Voert een opslag-actie uit met "opslaan…" in de kop en een toast bij
  /// een fout (het veld springt dan al terug).
  Future<void> _save(Future<Object?> Function() action) async {
    final l10n = AppLocalizations.of(context);
    setState(() => _saving++);
    final error = await action();
    if (!mounted) return;
    setState(() => _saving--);
    if (error != null) showLineupError(context, l10n.lineupSaveError, error);
  }

  void _drop(int teamId, String slotCode, LineupPlayer player) {
    unawaited(Haptics.success());
    setState(() {
      _selectedSlot = null;
      _playerFirst = false;
      _pickedId = null;
    });
    unawaited(_save(() => _controller(teamId).place(slotCode, player.id)));
  }

  void _tapSlot(int teamId, String slotCode) {
    final picked = _pickedId;
    if (picked == null) {
      // An empty position is the obvious first tap, but it starts below.
      setState(() {
        _selectedSlot = null;
        _playerFirst = true;
      });
      showFirstFormError(_benchKey);
      return;
    }
    unawaited(Haptics.success());
    setState(() => _pickedId = null);
    unawaited(_save(() => _controller(teamId).place(slotCode, picked)));
  }

  void _pick(LineupPlayer player) {
    unawaited(Haptics.light());
    setState(() {
      _selectedSlot = null;
      _playerFirst = false;
      _pickedId = _pickedId == player.id ? null : player.id;
    });
  }

  void _select(String slotCode) {
    unawaited(Haptics.selection());
    setState(() {
      _pickedId = null;
      _selectedSlot = _selectedSlot == slotCode ? null : slotCode;
    });
  }

  void _remove(int teamId, String slotCode) {
    setState(() => _selectedSlot = null);
    unawaited(_save(() => _controller(teamId).remove(slotCode)));
  }

  void _removePlayer(int teamId, Lineup lineup, LineupPlayer player) {
    final slot = lineup.slotOf(player.id);
    if (slot == null) return;
    unawaited(Haptics.success());
    _remove(teamId, slot);
  }

  void _toggleCaptain(int teamId, int playerId) {
    unawaited(_save(() => _controller(teamId).toggleCaptain(playerId)));
  }

  Future<void> _changeFormation(int teamId, String formation) async {
    unawaited(Haptics.selection());
    final l10n = AppLocalizations.of(context);
    setState(() {
      _selectedSlot = null;
      _pickedId = null;
      _saving++;
    });
    final error = await _controller(teamId).changeFormation(formation);
    if (!mounted) return;
    setState(() => _saving--);
    if (error != null) {
      showLineupError(context, l10n.lineupFormationError, error);
    }
  }

  Future<void> _share(int teamId, Lineup lineup) async {
    final l10n = AppLocalizations.of(context);
    final again = lineup.isShared;
    unawaited(Haptics.light());
    final ok = await showConfirmDialog(
      context,
      title: again
          ? l10n.lineupShareAgainConfirmTitle
          : l10n.lineupShareConfirmTitle,
      message: again
          ? l10n.lineupShareAgainConfirmBody
          : l10n.lineupShareConfirmBody,
      confirmLabel: again
          ? l10n.lineupShareAgainConfirmYes
          : l10n.lineupShareConfirmYes,
      cancelLabel: l10n.lineupShareConfirmNo,
      cancelKey: const ValueKey('lineup-share-cancel'),
      confirmKey: const ValueKey('lineup-share-confirm'),
    );
    if (!ok || !mounted) return;
    setState(() {
      _publishing = true;
      _selectedSlot = null;
      _pickedId = null;
    });
    final error = await _controller(teamId).publish();
    if (!mounted) return;
    setState(() => _publishing = false);
    if (error == null) {
      showLineupSuccess(context, l10n.lineupSharedToast);
    } else {
      showLineupError(context, l10n.lineupShareError, error);
    }
  }

  /// Daans eenmalige uitleg wegdoen ([ScreenTip.lineup]).
  void _dismissTip() {
    unawaited(Haptics.light());
    unawaited(markScreenTipSeen(ref, ScreenTip.lineup));
    setState(() {});
  }

  Future<void> _retry(int teamId) async {
    final error = await _controller(teamId).refresh();
    if (error != null && mounted) {
      showLineupError(
        context,
        AppLocalizations.of(context).lineupLoadError,
        error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    final async = ref.watch(lineupControllerProvider(_key(teamId)));
    final lineup = async.value;
    if (lineup != null) return Reveal(child: _lineup(membership, lineup));
    if (async.hasError) return _status(_errorState(teamId, async.error));
    return _status(
      const Column(
        key: ValueKey('lineup-loading'),
        children: [
          Skeleton(height: 44, radius: AssistjeTokens.radiusFull),
          SizedBox(height: 12),
          Skeleton(height: 420, radius: AssistjeTokens.radius2xl),
          SizedBox(height: 12),
          SkeletonList(count: 2),
        ],
      ),
    );
  }

  /// Laden en fouten: gewoon scherm, titel in de topbar.
  Widget _status(Widget child) {
    return ShellBar(
      title: AppLocalizations.of(context).screenEventLineup,
      // Zelfde key als de placeholder (de shell-tests lezen hem).
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        key: const ValueKey('lineup-screen'),
        body: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            ShellInsets.top(context),
            16,
            ShellInsets.bottom(context),
          ),
          children: [child],
        ),
      ),
    );
  }

  Widget _errorState(int teamId, Object? error) {
    final l10n = AppLocalizations.of(context);
    return switch (error) {
      ForbiddenException() => EmptyState(
        presenter: Presenter.daanTrainer,
        key: const ValueKey('lineup-not-shared'),
        icon: PhosphorIconsDuotone.clipboardText,
        title: l10n.lineupNotSharedTitle,
        description: l10n.lineupNotSharedBody,
      ),
      NotFoundException() => EmptyState(
        presenter: Presenter.daanTrainer,
        key: const ValueKey('lineup-not-found'),
        icon: PhosphorIconsDuotone.question,
        title: l10n.lineupNotFoundTitle,
        description: l10n.lineupNotFoundBody,
      ),
      _ => EmptyState(
        presenter: Presenter.daanTrainer,
        key: const ValueKey('lineup-error'),
        icon: PhosphorIconsDuotone.warningCircle,
        title: l10n.lineupLoadError,
        description: lineupErrorText(l10n, error),
        action: PrimaryButton(
          key: const ValueKey('lineup-retry'),
          label: l10n.retry,
          onPressed: () => _retry(teamId),
        ),
      ),
    };
  }

  /// De wedstrijd onder de titel, zoals op elk scherm van een wedstrijd, en
  /// als hij gedeeld is hoe het daarmee staat.
  Widget _header(Lineup lineup, FieldChrome chrome) {
    final event = lineup.event;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EventCaption(
          matchLabel(event.title, event.homeTeam, event.awayTeam),
          key: const ValueKey('lineup-event-title'),
        ),
        ?_sharedLine(lineup, chrome),
      ],
    );
  }

  Widget? _sharedLine(Lineup lineup, FieldChrome chrome) {
    final l10n = AppLocalizations.of(context);
    final style = TextStyle(fontSize: 12, color: chrome.subtle);
    if (lineup.isShared) {
      final changed = lineup.canEdit && lineup.changedSincePublish;
      final sharedAt = lineup.publishedAtTime;
      return Text(
        changed
            ? l10n.lineupChangedSinceShare
            : sharedAt == null
            ? l10n.lineupSharedState
            : l10n.lineupSharedAt(formatLineupShared(sharedAt)),
        key: const ValueKey('lineup-share-status'),
        maxLines: 2,
        textAlign: TextAlign.center,
        style: changed
            ? style.copyWith(
                // Amber-300 valt weg op crème.
                color: AssistjeDesign.of(context).dark
                    ? StatusColors.amber300
                    : StatusColors.amber800,
              )
            : style,
      );
    }
    return null;
  }

  Widget _lineup(TeamMembership membership, Lineup lineup) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final teamId = membership.team.id;

    final painter = fieldPainterFor(
      lineup.fieldVariant,
      sticker: true,
      design: AssistjeDesign.of(context),
    );
    // Een lichte kop zoals elk scherm, met het veld als sticker eronder
    // (inkrand, net als de wedstrijdkaart).
    final chrome = FieldChrome(
      shell: t.sunken,
      header: t.sunken,
      track: t.surface,
      trackBorder: t.line,
      subtle: t.muted,
      foreground: t.ink,
    );
    final assignments = lineup.assignments;
    final bench = lineup.bench;
    final canEdit = lineup.canEdit;
    final picking = canEdit && _pickedId != null;
    final selectedPlayer = _selectedSlot == null
        ? null
        : assignments[_selectedSlot];

    // Alleen uitleg als je iets vasthebt; tikken en slepen wijst zich vanzelf.
    String? hint;
    if (canEdit) {
      hint = _pickedId != null
          ? l10n.lineupHintPlace
          : selectedPlayer != null
          ? l10n.lineupHintCaptain
          : _playerFirst && bench.isNotEmpty
          ? l10n.lineupHintPlayerFirst
          : null;
    }
    final names = lineupFirstNames([
      ...assignments.values.whereType<LineupPlayer>(),
      ...bench,
    ]);

    final status = canEdit
        ? (_saving > 0 ? l10n.lineupSaving : l10n.lineupSaved)
        : lineup.formationLabel;

    // Titel wit in de topbar; de groene kop loopt door tot boven in beeld,
    // achter de pills langs.
    final shared = lineup.isShared;
    final changed = lineup.changedSincePublish;
    final canShare =
        lineup.filled > 0 &&
        _saving == 0 &&
        !_publishing &&
        (!shared || changed);

    final field = LineupField(
      painter: painter,
      slots: lineup.formationSlots,
      assignments: assignments,
      names: names,
      captainId: lineup.captainPlayerId,
      canEdit: canEdit,
      selectedSlot: _selectedSlot,
      picking: picking,
      onDrop: (code, player) => _drop(teamId, code, player),
      onTapSlot: (code) => _tapSlot(teamId, code),
      onSelect: _select,
      onRemove: (code) => _remove(teamId, code),
      onToggleCaptain: (id) => _toggleCaptain(teamId, id),
      onBackgroundTap: _clearSelection,
    );
    final fieldStatus = _FieldStatus(
      filled: l10n.lineupFilled(lineup.filled, lineup.formationSlots.length),
      status: status,
      busy: canEdit && _saving > 0,
    );
    final benchWidget = LineupBench(
      key: _benchKey,
      bench: bench,
      poolEmpty: lineup.pool.isEmpty && lineup.filled == 0,
      sport: membership.sport,
      canEdit: canEdit,
      pickedId: _pickedId,
      hint: hint,
      onFillAttendance: canEdit && membership.isTrainer
          ? () => unawaited(
              context.push('${AppRoutes.event(widget.eventId)}/attendance'),
            )
          : null,
      tip: canEdit ? lineup.benchTip() : null,
      onPick: _pick,
      onDropFromField: (player) => _removePlayer(teamId, lineup, player),
      names: names,
    );
    final picker = canEdit && lineup.formations.isNotEmpty
        ? _FormationPicker(
            formations: lineup.formations,
            current: lineup.formation,
            chrome: chrome,
            onChanged: (key) => _changeFormation(teamId, key),
          )
        : null;

    return ShellBar(
      title: l10n.screenEventLineup,
      // Zelfde key als de placeholder (de shell-tests lezen hem).
      titleKey: const Key('placeholder-title'),
      // Delen staat als deelicoon naast de bel (alleen voor wie mag
      // bewerken); uitgeschakeld zolang er niets (nieuws) te delen is.
      actions: [
        if (canEdit)
          ShellAction(
            key: const ValueKey('lineup-share'),
            icon: PhosphorIconsRegular.export,
            label: _publishing
                ? l10n.lineupSharing
                : !shared
                ? l10n.lineupShare
                : changed
                ? l10n.lineupShareAgain
                : l10n.lineupSharedState,
            onTap: canShare ? () => _share(teamId, lineup) : null,
          ),
      ],
      background: chrome.header,
      foreground: chrome.foreground,
      child: Scaffold(
        key: const ValueKey('lineup-screen'),
        body: _stickerBody(
          headerLine: _header(lineup, chrome),
          // Een nieuwe trainer: eenmalig Daans uitleg boven het veld.
          tip: canEdit && shouldShowScreenTip(ref, ScreenTip.lineup)
              ? DaanTip(
                  key: const ValueKey('lineup-tip'),
                  title: l10n.lineupTipTitle,
                  text: switch (ref.watch(currentMembershipProvider)) {
                    final m? when m.sport['supports_live_clock'] == false =>
                      l10n.lineupTipBodySets,
                    final m? when m.hasFeature('live') => l10n.lineupTipBody,
                    _ => l10n.lineupTipBodyNoLive,
                  },
                  dismissLabel: l10n.screenTipDismiss,
                  onDismiss: _dismissTip,
                  bubbleKey: const ValueKey('lineup-tip-daan'),
                  dismissKey: const ValueKey('lineup-tip-dismiss'),
                )
              : null,
          picker: picker,
          status: fieldStatus,
          field: _StickerField(child: field),
          bench: benchWidget,
        ),
      ),
    );
  }

  /// Bord opstelling: alles 18 van de kant, 14 ertussen, op de grond. Het
  /// veld heeft de verhouding van het bord (350 hoog bij 354 breed) en krimpt
  /// als de bank er anders niet onder past; de ruimte die overblijft valt onder
  /// de bank. Lager dan [_minFieldHeight] wordt het niet: op een telefoon is
  /// het veld dus hoger dan op het bord, en schuift de pagina als de bank er
  /// niet onder past.
  Widget _stickerBody({
    required Widget headerLine,
    required Widget? tip,
    required Widget? picker,
    required Widget status,
    required Widget field,
    required Widget bench,
  }) {
    return LayoutBuilder(
      builder: (context, viewport) {
        final ideal = math.max(
          _minFieldHeight,
          (viewport.maxWidth - 2 * 18) * 350 / 354,
        );
        return CustomScrollView(
          // Past alles, dan schuift er niets (geen stuiteren onder de
          // vinger die een speler wil slepen).
          physics: const ClampingScrollPhysics(),
          slivers: [
            // Vult het scherm; is de inhoud hoger (het veld telt dan mee
            // als [_minFieldHeight]), dan wordt hij zo hoog als nodig.
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  18,
                  ShellInsets.top(context),
                  18,
                  ShellInsets.bottom(context),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: headerLine,
                    ),
                    if (tip != null) ...[tip, const SizedBox(height: 14)],
                    if (picker != null) ...[picker, const SizedBox(height: 14)],
                    // Above the field, not on it: there it covered a player.
                    Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(fit: BoxFit.scaleDown, child: status),
                    ),
                    const SizedBox(height: 6),
                    Flexible(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: _minFieldHeight,
                          maxHeight: ideal,
                        ),
                        // Het veld is een tekening met vaste maten: tekst
                        // schaalt daar niet mee; VoiceOver leest de spelers.
                        child: MediaQuery.withNoTextScaling(child: field),
                      ),
                    ),
                    const SizedBox(height: 14),
                    bench,
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Five players in a row, each 77 high (dot plus name), without covering
  /// each other. The formations in vogels3 keep a fifth between them.
  static const double _minFieldHeight = 390;
}

/// Het veld als eigen sticker (bord Opstelling, licht): inkrand en ronding
/// 18, zonder schaduw.
class _StickerField extends StatelessWidget {
  const _StickerField({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('lineup-field-sticker'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          AssistjeDesign.cardRadius - AssistjeDesign.stickerBorder,
        ),
        // Positioned: the page asks for the intrinsic height of the field, which
        // the LayoutBuilder inside cannot give.
        child: Stack(children: [Positioned.fill(child: child)]),
      ),
    );
  }
}

/// Teller en opslagstatus, klein boven het veld.
class _FieldStatus extends StatelessWidget {
  const _FieldStatus({
    required this.filled,
    required this.status,
    required this.busy,
  });

  final String filled;
  final String status;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    // Bord opstelling: smalle hoofdletters van 11, rand 1,5.
    final style = DesignType.cond(
      fontSize: 11,
      color: AssistjeDesign.ink,
      height: 1.2,
      letterSpacing: 11 * 0.06,
    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(filled, key: const ValueKey('lineup-filled'), style: style),
        Text(' · ', style: style),
        Text(
          status.toUpperCase(),
          key: const ValueKey('lineup-status'),
          style: busy ? style.copyWith(color: StatusColors.amber800) : style,
        ),
      ],
    );
    // Een wit labeltje op het gras, net als "AFTRAP".
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
        border: Border.all(color: AssistjeDesign.ink, width: 1.5),
      ),
      child: row,
    );
  }
}

class _FormationPicker extends StatelessWidget {
  const _FormationPicker({
    required this.formations,
    required this.current,
    required this.chrome,
    required this.onChanged,
  });

  final List<FormationOption> formations;
  final String current;
  final FieldChrome chrome;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Bord opstelling: de segmentenplank, actieve formatie in de clubkleur,
    // smalle letters van 15. Past het niet (meer dan vier), dan schuift de
    // plank.
    return Semantics(
      label: l10n.lineupFormations,
      container: true,
      child: AppTabPills<String>(
        key: const ValueKey('lineup-formations'),
        tabs: [
          for (final formation in formations)
            AppTabPill(
              value: formation.key,
              label: formation.label.isEmpty ? formation.key : formation.label,
            ),
        ],
        selected: current,
        fullWidth: formations.length <= 4,
        labelSize: 15,
        onChanged: (key) {
          if (key != current) onChanged(key);
        },
      ),
    );
  }
}
