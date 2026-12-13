import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/session/models/team_membership.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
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
      _pickedId = null;
    });
    unawaited(_save(() => _controller(teamId).place(slotCode, player.id)));
  }

  void _tapSlot(int teamId, String slotCode) {
    final picked = _pickedId;
    if (picked == null) return;
    unawaited(Haptics.success());
    setState(() => _pickedId = null);
    unawaited(_save(() => _controller(teamId).place(slotCode, picked)));
  }

  void _pick(LineupPlayer player) {
    unawaited(Haptics.light());
    setState(() {
      _selectedSlot = null;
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
    final ok = await showAppSheet<bool>(
      context: context,
      title: again
          ? l10n.lineupShareAgainConfirmTitle
          : l10n.lineupShareConfirmTitle,
      builder: (sheetContext) => _ConfirmShare(again: again),
    );
    if (!(ok ?? false) || !mounted) return;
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
        key: const ValueKey('lineup-not-shared'),
        icon: PhosphorIconsDuotone.clipboardText,
        title: l10n.lineupNotSharedTitle,
        description: l10n.lineupNotSharedBody,
      ),
      NotFoundException() => EmptyState(
        key: const ValueKey('lineup-not-found'),
        icon: PhosphorIconsDuotone.question,
        title: l10n.lineupNotFoundTitle,
        description: l10n.lineupNotFoundBody,
      ),
      _ => EmptyState(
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

  /// De regel onder de titel: hoe het met delen staat. Zonder herkenbare
  /// tegenstander (dan heet de titel alleen "Opstelling") de wedstrijd zelf.
  Widget? _headerLine(
    Lineup lineup,
    FieldChrome chrome, {
    required String? opponent,
  }) {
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
                // Licht: amber-300 valt weg op crème.
                color: AssistjeDesign.of(context).dark
                    ? StatusColors.amber300
                    : StatusColors.amber800,
              )
            : style,
      );
    }
    if (opponent != null || lineup.event.title.isEmpty) return null;
    return Text(
      lineup.event.title,
      key: const ValueKey('lineup-event-title'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: style,
    );
  }

  Widget _lineup(TeamMembership membership, Lineup lineup) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final teamId = membership.team.id;
    final design = AssistjeDesign.of(context);
    final painter = fieldPainterFor(lineup.fieldVariant, sticker: !design.dark);
    // Een lichte kop zoals elk scherm, met het veld als sticker eronder
    // (inkrand, net als de wedstrijdkaart).
    final chrome = FieldChrome(
      shell: t.sunken,
      header: t.sunken,
      track: design.dark ? t.track : t.surface,
      trackBorder: design.dark ? null : t.line,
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

    String? hint;
    if (canEdit && (bench.isNotEmpty || selectedPlayer != null)) {
      hint = _pickedId != null
          ? l10n.lineupHintPlace
          : selectedPlayer != null
          ? l10n.lineupHintCaptain
          : l10n.lineupHintPick;
    }

    final status = canEdit
        ? (_saving > 0 ? l10n.lineupSaving : l10n.lineupSaved)
        : lineup.formationLabel;

    // Titel wit in de topbar; de groene kop loopt door tot boven in beeld,
    // achter de pills langs.
    final opponent = lineupOpponent(lineup.event, membership.team.name);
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
      bench: bench,
      poolEmpty: lineup.pool.isEmpty && lineup.filled == 0,
      sport: membership.sport,
      canEdit: canEdit,
      pickedId: _pickedId,
      hint: hint,
      tip: canEdit ? lineup.benchTip() : null,
      onPick: _pick,
      onDropFromField: (player) => _removePlayer(teamId, lineup, player),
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
      title: opponent == null
          ? l10n.screenEventLineup
          : l10n.lineupTitleVs(opponent),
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
        // Licht: doorzichtig, zodat de maaibanen eronder te zien zijn.
        backgroundColor: design.dark ? chrome.shell : null,
        body: !design.dark
            ? _stickerBody(
                headerLine: _headerLine(lineup, chrome, opponent: opponent),
                picker: picker,
                field: _StickerField(
                  lifted: canEdit,
                  status: fieldStatus,
                  child: field,
                ),
                bench: benchWidget,
              )
            : Column(
                children: [
                  // Kop: de groene band onder de zwevende pills, met de naam van
                  // de wedstrijd; daaronder formatie + stand. Groeit mee met grote
                  // tekst.
                  Container(
                    width: double.infinity,
                    color: chrome.header,
                    padding: EdgeInsets.fromLTRB(
                      16,
                      ShellInsets.top(context) - 8,
                      16,
                      ShellInsets.pillTopGap,
                    ),
                    child: _headerLine(lineup, chrome, opponent: opponent),
                  ),
                  // Formatiekiezer over de volle breedte; teller en opslagstatus
                  // staan klein op het veld.
                  if (picker != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      child: picker,
                    ),
                  Expanded(
                    // Het veld is een tekening met vaste maten (tokens, namen):
                    // tekst schaalt daar niet mee; VoiceOver leest de spelers voor.
                    child: MediaQuery.withNoTextScaling(
                      child: Stack(
                        children: [
                          Positioned.fill(child: _FieldFrame(child: field)),
                          // Klein en stil rechtsboven op het gras: hoeveel er
                          // staan en of het is opgeslagen (kijkers: de formatie).
                          Positioned(
                            top: 14,
                            right: 22,
                            child: IgnorePointer(child: fieldStatus),
                          ),
                        ],
                      ),
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: t.surface,
                      border: Border(top: BorderSide(color: t.lineSoft)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0F000000),
                          blurRadius: 16,
                          offset: Offset(0, -4),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: EdgeInsets.only(
                        bottom: ShellInsets.bottom(context),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [benchWidget],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// Licht (bord Opstelling): alles 18 van de kant, 14 ertussen, op de
  /// maaibanen. Het veld heeft de verhouding van het bord (350 hoog bij 354
  /// breed) en krimpt als de bank er anders niet onder past; de ruimte die
  /// overblijft valt onder de bank. Lager dan [_minFieldHeight] wordt het
  /// niet: dan schuift de pagina (grote tekst op een klein toestel).
  Widget _stickerBody({
    required Widget? headerLine,
    required Widget? picker,
    required Widget field,
    required Widget bench,
  }) {
    return LayoutBuilder(
      builder: (context, viewport) {
        final ideal = (viewport.maxWidth - 2 * 18) * 350 / 354;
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
                  ShellInsets.top(context) - 8,
                  18,
                  ShellInsets.bottom(context),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: ShellInsets.pillTopGap,
                      ),
                      child: headerLine,
                    ),
                    if (picker != null) ...[picker, const SizedBox(height: 14)],
                    Flexible(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: math.min(_minFieldHeight, ideal),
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

  /// Onder deze hoogte staan de spelers te dicht op elkaar (licht).
  static const double _minFieldHeight = 230;
}

/// Het veld als eigen sticker (bord Opstelling, licht): inkrand, ronding 18
/// en, voor wie kan opstellen, de harde schaduw van 4. Rechtsboven, 16 van
/// boven en 14 van de kant, het statuslabel.
class _StickerField extends StatelessWidget {
  const _StickerField({
    required this.lifted,
    required this.status,
    required this.child,
  });

  /// Tikbaar (bewerken): met schaduw; kijkers zien een rand zonder schaduw.
  final bool lifted;
  final Widget status;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);
    return Container(
      key: const ValueKey('lineup-field-sticker'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
        boxShadow: lifted ? design.shadow(StickerLift.card) : const [],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          AssistjeDesign.cardRadius - AssistjeDesign.stickerBorder,
        ),
        child: Stack(
          children: [
            Positioned.fill(child: child),
            Positioned(top: 16, right: 14, child: IgnorePointer(child: status)),
          ],
        ),
      ),
    );
  }
}

/// Teller en opslagstatus, klein op het veld.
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
    final dark = AssistjeDesign.of(context).dark;
    // Licht (bord Opstelling): smalle hoofdletters van 11, rand 1,5.
    final style = dark
        ? const TextStyle(
            fontSize: 11,
            color: AssistjeDesign.ink,
            fontWeight: FontWeight.w600,
            fontFeatures: [FontFeature.tabularFigures()],
          )
        : DesignType.cond(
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
          dark ? status : status.toUpperCase(),
          key: const ValueKey('lineup-status'),
          style: busy ? style.copyWith(color: StatusColors.amber800) : style,
        ),
      ],
    );
    // Een wit labeltje op het gras, net als "AFTRAP".
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8, vertical: dark ? 3 : 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
        border: Border.all(color: AssistjeDesign.ink, width: 1.5),
      ),
      child: row,
    );
  }
}

/// Het veld in donker: marge en ronding, geknipt; geen rand.
class _FieldFrame extends StatelessWidget {
  const _FieldFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(
      AssistjeDesign.of(context).buttonCorner + 6,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: ClipRRect(borderRadius: radius, child: child),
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
    // Licht (bord Opstelling): de segmentenplank, actieve formatie in de
    // clubkleur, smalle letters van 15. Past het niet (meer dan vier), dan
    // schuift de plank.
    if (!AssistjeDesign.of(context).dark) {
      return Semantics(
        label: l10n.lineupFormations,
        container: true,
        child: AppTabPills<String>(
          key: const ValueKey('lineup-formations'),
          tabs: [
            for (final formation in formations)
              AppTabPill(
                value: formation.key,
                label: formation.label.isEmpty
                    ? formation.key
                    : formation.label,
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
    Widget chip(FormationOption formation) => _FormationChip(
      option: formation,
      active: formation.key == current,
      onTap: () => onChanged(formation.key),
    );
    return Semantics(
      label: l10n.lineupFormations,
      container: true,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: chrome.track,
          borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
        ),
        // De rand als voorgrond: een gewone rand duwt de chips naar binnen
        // en maakt ze lager dan het tikvlak van 44 pt.
        foregroundDecoration: chrome.trackBorder == null
            ? null
            : BoxDecoration(
                borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
                border: Border.all(color: chrome.trackBorder!),
              ),
        // Past het, dan gelijk verdeeld over de breedte; anders scrollen.
        child: formations.length <= 4
            ? Padding(
                key: const ValueKey('lineup-formations'),
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Row(
                  children: [
                    for (final formation in formations)
                      Expanded(child: chip(formation)),
                  ],
                ),
              )
            : ListView(
                key: const ValueKey('lineup-formations'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 3),
                children: [for (final formation in formations) chip(formation)],
              ),
      ),
    );
  }
}

class _FormationChip extends StatelessWidget {
  const _FormationChip({
    required this.option,
    required this.active,
    required this.onTap,
  });

  final FormationOption option;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // De actieve formatie zoals de actieve pil op het dashboard
    // (AppTabPills): clubkleur met contrastletter, inkrand en harde schaduw;
    // in het donker alleen de clubkleur.
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final fill = t.primary;
    final text = t.primaryContrast;
    final idle = t.inkSoft;
    final shadow = design.shadow(StickerLift.button);
    final border = !design.dark
        ? Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          )
        : null;
    return Semantics(
      button: true,
      selected: active,
      child: GestureDetector(
        key: ValueKey('lineup-formation-${option.key}'),
        behavior: HitTestBehavior.opaque,
        onTap: active ? null : onTap,
        // De baan-marge hoort bij het tikvlak: samen 44 pt hoog.
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? fill : Colors.transparent,
              borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
              border: active ? border : null,
              boxShadow: active ? shadow : null,
            ),
            child: Text(
              option.label.isEmpty ? option.key : option.label,
              style: DesignType.cond(
                fontSize: 14,
                color: active ? text : idle,
                height: 1.2,
                letterSpacing: 0.4,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Inhoud van de deel-bevestiging.
class _ConfirmShare extends StatelessWidget {
  const _ConfirmShare({required this.again});

  final bool again;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          again
              ? l10n.lineupShareAgainConfirmBody
              : l10n.lineupShareConfirmBody,
          style: TextStyle(fontSize: 15, color: t.inkSoft, height: 1.4),
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          key: const ValueKey('lineup-share-confirm'),
          label: again
              ? l10n.lineupShareAgainConfirmYes
              : l10n.lineupShareConfirmYes,
          expand: true,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        const SizedBox(height: 8),
        SecondaryButton(
          key: const ValueKey('lineup-share-cancel'),
          label: l10n.lineupShareConfirmNo,
          expand: true,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}

/// De tegenstander van [teamName] in [event], of `null` als niet duidelijk
/// is welke kant van de wedstrijd het eigen team is. De API geeft bij de
/// opstelling geen thuis/uit mee, dus op naam ("Valleivogels 3" in
/// "VRC 2 - Valleivogels 3"); clubprefixen als "VV " mogen ervoor staan.
String? lineupOpponent(LineupEvent event, String teamName) {
  String norm(String v) => v.trim().toLowerCase();
  final team = norm(teamName);
  if (team.isEmpty) return null;
  bool isUs(String? side) {
    if (side == null || side.trim().isEmpty) return false;
    final n = norm(side);
    return n == team || n.endsWith(' $team') || team.endsWith(' $n');
  }

  final home = event.homeTeam?.trim();
  final away = event.awayTeam?.trim();
  final weHome = isUs(home);
  final weAway = isUs(away);
  if (weHome == weAway) return null; // geen of beide: onduidelijk
  final other = weHome ? away : home;
  return other == null || other.isEmpty ? null : other;
}
