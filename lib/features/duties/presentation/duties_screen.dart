import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../agenda/presentation/widgets/duty_icons.dart';
import '../application/duties_controller.dart';
import '../data/models/duties_models.dart';
import 'widgets/duties_ui.dart';
import 'widgets/duty_assignment_sheet.dart';
import 'widgets/duty_group_sheet.dart';

/// Diensten (`Pages/Trainer/Duties/Index.tsx`), alleen voor de trainer:
/// typewisselaar, bij een groepsdienst de groepen (aanmaken, wijzigen,
/// volgorde) en de geplande beurten, bij een individuele of één-of-meer-
/// dienst de beurten per persoon, en de tellers van dit seizoen. Diensttypes zelf beheren
/// hoort bij de instellingen en zit niet in de API.
class DutiesScreen extends ConsumerStatefulWidget {
  const DutiesScreen({super.key});

  @override
  ConsumerState<DutiesScreen> createState() => _DutiesScreenState();
}

class _DutiesScreenState extends ConsumerState<DutiesScreen> {
  bool _switching = false;

  DutiesController _controller(int teamId) =>
      ref.read(dutiesControllerProvider(teamId).notifier);

  AppLocalizations get _l10n => AppLocalizations.of(context);

  Future<void> _refresh(int teamId) async {
    final error = await _controller(teamId).refresh();
    if (error != null && mounted) {
      showDutiesError(context, _l10n.dutiesLoadError, error);
    }
  }

  Future<void> _switchType(int teamId, String slug) async {
    unawaited(Haptics.selection());
    setState(() => _switching = true);
    final error = await _controller(teamId).selectType(slug);
    if (!mounted) return;
    setState(() => _switching = false);
    if (error != null) showDutiesError(context, _l10n.dutiesLoadError, error);
  }

  /// Een losse actie (verplaatsen, afvinken, verwijderen, verdelen): bij een
  /// fout een toast met trilling.
  Future<bool> _act(Future<Object?> Function() action) async {
    final error = await action();
    if (!mounted) return false;
    if (error != null) {
      showDutiesError(context, _l10n.dutiesActionFailed, error);
      return false;
    }
    return true;
  }

  Future<void> _openGroup(
    int teamId,
    DutiesOverview overview, {
    DutyGroup? group,
  }) async {
    unawaited(Haptics.light());
    final l10n = _l10n;
    final controller = _controller(teamId);
    var deleted = false;
    final done = await showDutyGroupSheet(
      context,
      group: group,
      people: overview.allPeople,
      onSave: (name, keys) => group == null
          ? controller.createGroup(name, keys)
          : controller.updateGroup(group.id, name, keys),
      onDelete: group == null
          ? null
          : () async {
              final error = await controller.deleteGroup(group.id);
              deleted = error == null;
              return error;
            },
    );
    if ((done ?? false) && mounted) {
      showDutiesSuccess(
        context,
        deleted ? l10n.dutiesDeleted : l10n.dutiesSaved,
      );
    }
  }

  Future<void> _plan(int teamId, DutiesOverview overview) async {
    unawaited(Haptics.light());
    final l10n = _l10n;
    // De melding van de server, bv. "3 mensen ingedeeld." bij één-of-meer.
    String? message;
    final done = await showDutyPlanSheet(
      context,
      overview: overview,
      onSave: (draft) async {
        final (error, text) = await _controller(teamId).storeAssignments(draft);
        message = text;
        return error;
      },
    );
    if ((done ?? false) && mounted) {
      showDutiesSuccess(context, message ?? l10n.dutiesPlanned);
    }
  }

  Future<void> _edit(
    int teamId,
    DutiesOverview overview,
    DutyAssignment assignment,
  ) async {
    unawaited(Haptics.light());
    final l10n = _l10n;
    final done = await showDutyEditSheet(
      context,
      overview: overview,
      assignment: assignment,
      onSave: (changes) =>
          _controller(teamId).updateAssignment(assignment.id, changes),
    );
    if ((done ?? false) && mounted) {
      showDutiesSuccess(context, l10n.dutiesSaved);
    }
  }

  Future<void> _delete(int teamId, DutyAssignment assignment) async {
    final l10n = _l10n;
    if (!await confirmDuties(
      context,
      l10n.dutiesAssignmentDeleteConfirm(
        dutiesDateLabel(assignment.scheduledFor),
      ),
    )) {
      return;
    }
    if (await _act(() => _controller(teamId).deleteAssignment(assignment.id)) &&
        mounted) {
      showDutiesSuccess(context, l10n.dutiesDeleted);
    }
  }

  Future<void> _toggleDone(int teamId, DutyAssignment assignment) async {
    unawaited(Haptics.selection());
    await _act(() => _controller(teamId).toggleDone(assignment.id));
  }

  Future<void> _move(int teamId, DutyGroup group, int delta) async {
    unawaited(Haptics.selection());
    await _act(() => _controller(teamId).moveGroup(group.id, delta));
  }

  Future<void> _autoAssign(int teamId, DutiesOverview overview) async {
    final l10n = _l10n;
    if (!await confirmDuties(
      context,
      overview.isIndividual
          ? l10n.dutiesAutoAssignConfirmIndividual
          : l10n.dutiesAutoAssignConfirmGroups,
      confirmLabel: l10n.dutiesAutoAssignConfirm,
      destructive: false,
    )) {
      return;
    }
    final (error, message) = await _controller(teamId).autoAssign();
    if (!mounted) return;
    if (error != null) {
      showDutiesError(context, l10n.dutiesActionFailed, error);
    } else {
      showDutiesSuccess(context, message ?? l10n.dutiesPlanned);
    }
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    final l10n = _l10n;
    final async = ref.watch(dutiesControllerProvider(teamId));
    final overview = async.value;

    final List<Widget> content;
    if (overview != null) {
      content = [
        SliverReveal(
          sliver: SliverMainAxisGroup(slivers: _content(teamId, overview)),
        ),
      ];
    } else if (async.hasError) {
      content = [SliverToBoxAdapter(child: _errorState(teamId, async.error))];
    } else {
      content = const [
        SliverToBoxAdapter(
          child: Column(
            key: ValueKey('duties-loading'),
            children: [
              Skeleton(height: 36, radius: AssistjeTokens.radiusFull),
              SizedBox(height: 12),
              SkeletonList(count: 4),
            ],
          ),
        ),
      ];
    }

    // Titel in de topbar. Zelfde key als de placeholder: de shell-tests
    // lezen de schermtitel via `placeholder-title`. Licht (bord Diensten):
    // 18 van de kant.
    final side = AssistjeDesign.of(context).dark ? 12.0 : 18.0;
    return ShellBar(
      title: l10n.navDuties,
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        key: const ValueKey('duties-screen'),
        body: AppRefresh(
          onRefresh: () => _refresh(teamId),
          padding: EdgeInsets.fromLTRB(
            side,
            ShellInsets.top(context),
            side,
            ShellInsets.bottom(context),
          ),
          slivers: content,
        ),
      ),
    );
  }

  Widget _errorState(int teamId, Object? error) {
    final l10n = _l10n;
    return switch (error) {
      ForbiddenException() => EmptyState(
        key: const ValueKey('duties-forbidden'),
        icon: PhosphorIconsDuotone.lockSimple,
        title: l10n.dutiesForbiddenTitle,
        description: l10n.dutiesForbidden,
      ),
      NotFoundException() => EmptyState(
        key: const ValueKey('duties-not-found'),
        icon: PhosphorIconsDuotone.clipboardText,
        title: l10n.dutiesNotFoundTitle,
        description: l10n.dutiesNotFound,
        action: SecondaryButton(
          key: const ValueKey('duties-retry'),
          label: l10n.retry,
          onPressed: () => _refresh(teamId),
        ),
      ),
      _ => EmptyState(
        key: const ValueKey('duties-error'),
        icon: PhosphorIconsDuotone.warningCircle,
        title: l10n.dutiesLoadError,
        description: dutiesErrorText(l10n, error),
        action: PrimaryButton(
          key: const ValueKey('duties-retry'),
          label: l10n.retry,
          onPressed: () => _refresh(teamId),
        ),
      ),
    };
  }

  List<Widget> _content(int teamId, DutiesOverview overview) {
    if (!AssistjeDesign.of(context).dark) {
      return _boardContent(teamId, overview);
    }
    final cards = overview.assignsPeople
        ? _individualCards(teamId, overview)
        : _groupCards(teamId, overview);
    return [
      if (overview.dutyTypes.length > 1)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SingleChildScrollView(
              key: const ValueKey('duties-types'),
              scrollDirection: Axis.horizontal,
              child: AppTabPills<String>(
                darkTrack: true,
                selected: overview.type,
                onChanged: _switching
                    ? (_) {}
                    : (slug) => _switchType(teamId, slug),
                tabs: [
                  for (final type in overview.dutyTypes)
                    AppTabPill(
                      value: type.slug,
                      label: type.name,
                      icon: dutyIconFor(type.icon),
                      glyph: dutyGlyphFor(type.icon),
                    ),
                ],
              ),
            ),
          ),
        ),
      if (_switching)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: LinearProgressIndicator(
              key: ValueKey('duties-switching'),
              minHeight: 2,
            ),
          ),
        ),
      SliverList.separated(
        itemCount: cards.length,
        itemBuilder: (context, index) => cards[index],
        separatorBuilder: (context, index) => const SizedBox(height: 12),
      ),
    ];
  }

  Widget _addButton({
    required String key,
    required String label,
    required IconData icon,
    VoidCallback? onPressed,
  }) {
    final t = AssistjeTokens.of(context);
    return IconButton(
      key: ValueKey(key),
      tooltip: label,
      color: t.primary,
      disabledColor: t.line,
      icon: Icon(icon, size: 18),
      onPressed: onPressed,
    );
  }

  List<Widget> _groupCards(int teamId, DutiesOverview overview) {
    final l10n = _l10n;
    final groups = overview.groups;
    final hasGroups = groups.isNotEmpty;
    return [
      DutiesCard(
        key: const ValueKey('duties-groups'),
        title: l10n.dutiesGroupsTitle,
        count: groups.length,
        actions: [
          _addButton(
            key: 'duties-group-add',
            label: l10n.dutiesGroupAdd,
            icon: PhosphorIconsBold.plus,
            onPressed: () => _openGroup(teamId, overview),
          ),
        ],
        child: groups.isEmpty
            ? _quiet(l10n.dutiesGroupsEmpty, 'duties-groups-empty')
            : Column(
                children: [
                  for (final (index, group) in groups.indexed) ...[
                    if (index > 0)
                      const StickerDivider(indent: 16, endIndent: 16),
                    _GroupRow(
                      number: index + 1,
                      names: dutiesShortNames(groups),
                      group: group,
                      onEdit: () => _openGroup(teamId, overview, group: group),
                      onUp: index == 0 ? null : () => _move(teamId, group, -1),
                      onDown: index == groups.length - 1
                          ? null
                          : () => _move(teamId, group, 1),
                    ),
                  ],
                ],
              ),
      ),
      DutiesCard(
        key: const ValueKey('duties-assignments'),
        title: overview.isMatchBound
            ? l10n.dutiesPlannedMatches
            : l10n.dutiesPlannedDates,
        count: overview.assignments.length,
        actions: [
          if (overview.isMatchBound)
            _addButton(
              key: 'duties-auto-assign',
              label: l10n.dutiesAutoAssign,
              icon: PhosphorIconsBold.shuffle,
              onPressed: hasGroups ? () => _autoAssign(teamId, overview) : null,
            ),
          _addButton(
            key: 'duties-plan',
            label: overview.isMatchBound
                ? l10n.dutiesAddMatches
                : l10n.dutiesAddDates,
            icon: PhosphorIconsBold.plus,
            onPressed: hasGroups ? () => _plan(teamId, overview) : null,
          ),
        ],
        child: _assignmentList(
          teamId,
          overview,
          l10n.dutiesAssignmentsEmptyGroups,
        ),
      ),
      if (hasGroups)
        _SeasonCounts(rows: [for (final g in groups) (g.name, g.count)]),
    ];
  }

  List<Widget> _individualCards(int teamId, DutiesOverview overview) {
    final l10n = _l10n;
    final t = AssistjeTokens.of(context);
    final hasPeople = overview.allPeople.isNotEmpty;
    return [
      DutiesCard(
        key: const ValueKey('duties-assignments'),
        title: l10n.dutiesPlannedTurns,
        count: overview.assignments.length,
        actions: [
          // Bij "Eén of meer" kies je zelf wie er per wedstrijd staat; de
          // server weigert verdelen dan (422).
          if (overview.canAutoAssign)
            _addButton(
              key: 'duties-auto-assign',
              label: l10n.dutiesAutoAssign,
              icon: PhosphorIconsBold.shuffle,
              onPressed: hasPeople ? () => _autoAssign(teamId, overview) : null,
            ),
          _addButton(
            key: 'duties-plan',
            label: l10n.dutiesAddTurn,
            icon: PhosphorIconsBold.plus,
            onPressed: hasPeople ? () => _plan(teamId, overview) : null,
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text(switch ((overview.isMulti, overview.isMatchBound)) {
                (true, true) => l10n.dutiesMultiHintMatch,
                (true, false) => l10n.dutiesMultiHint,
                (false, true) => l10n.dutiesIndividualHintMatch,
                (false, false) => l10n.dutiesIndividualHint,
              }, style: TextStyle(fontSize: 12, color: t.muted)),
            ),
            _assignmentList(
              teamId,
              overview,
              l10n.dutiesAssignmentsEmptyIndividual,
            ),
          ],
        ),
      ),
      if (hasPeople)
        _SeasonCounts(
          rows: [for (final p in overview.allPeople) (p.name, p.count)],
        ),
    ];
  }

  Widget _assignmentList(
    int teamId,
    DutiesOverview overview,
    String emptyText,
  ) {
    final rows = overview.assignments;
    if (rows.isEmpty) return _quiet(emptyText, 'duties-assignments-empty');
    return Column(
      children: [
        for (final (index, a) in rows.indexed) ...[
          if (index > 0) const StickerDivider(indent: 16, endIndent: 16),
          _AssignmentRow(
            assignment: a,
            overview: overview,
            onToggleDone: () => _toggleDone(teamId, a),
            onEdit: () => _edit(teamId, overview, a),
            onDelete: () => _delete(teamId, a),
          ),
        ],
      ],
    );
  }

  Widget _quiet(String text, String key) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    child: Text(
      text,
      key: ValueKey(key),
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 14, color: AssistjeTokens.of(context).muted),
    ),
  );

  // ── Licht: het bord Diensten (`ontwerp/Diensten.dc.html`) ─────────────

  /// Soortsegmenten over de breedte, dan per blok een kop met het aantal
  /// als zwart pilletje en stickerknoppen, elke beurt een eigen sticker en
  /// de tellers van dit seizoen; 14 tussen alles.
  List<Widget> _boardContent(int teamId, DutiesOverview overview) {
    final people = overview.assignsPeople;
    final counted = people
        ? [for (final p in overview.allPeople) (p.name, p.count)]
        : [for (final g in overview.groups) (g.name, g.count)];
    final blocks = [
      if (!people) _boardGroups(teamId, overview),
      _boardAssignments(teamId, overview),
      if (counted.isNotEmpty)
        _BoardSeasonCounts(
          rows: counted,
          glyph: dutyGlyphFor(overview.currentType?.icon),
        ),
    ];
    return [
      if (overview.dutyTypes.length > 1)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            // Tot vier soorten delen de tabs de breedte, daarboven schuift
            // de plank (zoals de formaties bij Opstelling).
            child: AppTabPills<String>(
              key: const ValueKey('duties-types'),
              fullWidth: overview.dutyTypes.length <= 4,
              selected: overview.type,
              onChanged: _switching
                  ? (_) {}
                  : (slug) => _switchType(teamId, slug),
              tabs: [
                for (final type in overview.dutyTypes)
                  AppTabPill(
                    value: type.slug,
                    label: type.name,
                    icon: dutyIconFor(type.icon),
                    glyph: dutyGlyphFor(type.icon),
                  ),
              ],
            ),
          ),
        ),
      if (_switching)
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(bottom: 14),
            child: LinearProgressIndicator(
              key: ValueKey('duties-switching'),
              minHeight: 2,
            ),
          ),
        ),
      SliverList.separated(
        itemCount: blocks.length,
        itemBuilder: (context, index) => blocks[index],
        separatorBuilder: (context, index) => const SizedBox(height: 14),
      ),
    ];
  }

  /// Een vierkante stickerknop van 44 met een icoon, voor in een blokkop.
  Widget _boardButton({
    required String key,
    required String label,
    required IconData icon,
    required double iconSize,
    required VoidCallback? onTap,
    Color fill = Colors.white,
  }) => DutiesStickerButton(
    key: ValueKey(key),
    label: label,
    fill: fill,
    width: DutiesStickerButton.minTap,
    onTap: onTap,
    child: Icon(icon, size: iconSize, color: AssistjeDesign.ink),
  );

  /// De groepen (niet op het bord): kop met toevoegknop, dan één sticker
  /// met een rij per groep en stippellijnen ertussen.
  Widget _boardGroups(int teamId, DutiesOverview overview) {
    final l10n = _l10n;
    final groups = overview.groups;
    return Column(
      key: const ValueKey('duties-groups'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DutiesSectionTitle(
          l10n.dutiesGroupsTitle,
          count: groups.length,
          actions: [
            _boardButton(
              key: 'duties-group-add',
              label: l10n.dutiesGroupAdd,
              icon: PhosphorIconsBold.plus,
              iconSize: 18,
              fill: AssistjeDesign.grass,
              onTap: () => _openGroup(teamId, overview),
            ),
          ],
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: EdgeInsets.zero,
          // Zonder groepen valt er niets aan te raken: rand zonder schaduw.
          lifted: groups.isNotEmpty,
          child: groups.isEmpty
              ? _quiet(l10n.dutiesGroupsEmpty, 'duties-groups-empty')
              : Column(
                  children: [
                    for (final (index, group) in groups.indexed) ...[
                      if (index > 0)
                        const StickerDivider(indent: 14, endIndent: 14),
                      _GroupRow(
                        number: index + 1,
                        names: dutiesShortNames(groups),
                        group: group,
                        onEdit: () =>
                            _openGroup(teamId, overview, group: group),
                        onUp: index == 0
                            ? null
                            : () => _move(teamId, group, -1),
                        onDown: index == groups.length - 1
                            ? null
                            : () => _move(teamId, group, 1),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  /// De geplande beurten: kop met "eerlijk verdelen" (wit) en "toevoegen"
  /// (veldgroen), bij personen de uitleg eronder (buiten de kaart), dan
  /// een sticker per beurt.
  Widget _boardAssignments(int teamId, DutiesOverview overview) {
    final l10n = _l10n;
    final t = AssistjeTokens.of(context);
    final people = overview.assignsPeople;
    final ready = people
        ? overview.allPeople.isNotEmpty
        : overview.groups.isNotEmpty;
    // Bij "Eén of meer" kies je zelf wie er per wedstrijd staat; de server
    // weigert verdelen dan (422).
    final canAutoAssign = people
        ? overview.canAutoAssign
        : overview.isMatchBound;
    final rows = overview.assignments;
    final hint = people
        ? switch ((overview.isMulti, overview.isMatchBound)) {
            (true, true) => l10n.dutiesMultiHintMatch,
            (true, false) => l10n.dutiesMultiHint,
            (false, true) => l10n.dutiesIndividualHintMatch,
            (false, false) => l10n.dutiesIndividualHint,
          }
        : null;
    return Column(
      key: const ValueKey('duties-assignments'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DutiesSectionTitle(
          people
              ? l10n.dutiesPlannedTurns
              : overview.isMatchBound
              ? l10n.dutiesPlannedMatches
              : l10n.dutiesPlannedDates,
          count: rows.length,
          actions: [
            if (canAutoAssign)
              _boardButton(
                key: 'duties-auto-assign',
                label: l10n.dutiesAutoAssign,
                icon: PhosphorIconsBold.shuffle,
                iconSize: 20,
                onTap: ready ? () => _autoAssign(teamId, overview) : null,
              ),
            _boardButton(
              key: 'duties-plan',
              label: people
                  ? l10n.dutiesAddTurn
                  : overview.isMatchBound
                  ? l10n.dutiesAddMatches
                  : l10n.dutiesAddDates,
              icon: PhosphorIconsBold.plus,
              iconSize: 18,
              fill: AssistjeDesign.grass,
              onTap: ready ? () => _plan(teamId, overview) : null,
            ),
          ],
        ),
        if (hint != null)
          Padding(
            // Het bord: −4 boven, 4 opzij (14 − 4 = 10 onder de kop).
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
            child: Text(
              hint,
              key: const ValueKey('duties-hint'),
              style: TextStyle(fontSize: 13, color: t.muted, height: 1.3),
            ),
          ),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: AppCard(
              padding: EdgeInsets.zero,
              lifted: false,
              child: _quiet(
                people
                    ? l10n.dutiesAssignmentsEmptyIndividual
                    : l10n.dutiesAssignmentsEmptyGroups,
                'duties-assignments-empty',
              ),
            ),
          )
        else
          for (final a in rows)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: _AssignmentSticker(
                assignment: a,
                overview: overview,
                onToggleDone: () => _toggleDone(teamId, a),
                onEdit: () => _edit(teamId, overview, a),
                onDelete: () => _delete(teamId, a),
              ),
            ),
      ],
    );
  }
}

/// Korte namen voor in een groepsrij: de voornaam, en bij twee dezelfde
/// voornamen in alle groepen de voorletter van de achternaam erbij.
Map<String, String> dutiesShortNames(List<DutyGroup> groups) {
  List<String> parts(String name) => name.trim().split(RegExp(r'\s+'));
  final counts = <String, Set<String>>{};
  for (final g in groups) {
    for (final m in g.members) {
      final first = parts(m.name).first.toLowerCase();
      (counts[first] ??= {}).add(m.name);
    }
  }
  return {
    for (final g in groups)
      for (final m in g.members)
        m.name: () {
          final p = parts(m.name);
          if ((counts[p.first.toLowerCase()]?.length ?? 0) < 2 ||
              p.length < 2) {
            return p.first;
          }
          return '${p.first} ${p[1][0]}.';
        }(),
  };
}

/// De vaste stickertinten voor de groepsnummers, om de beurt.
const _groupTints = [
  AssistjeDesign.sun,
  AssistjeDesign.ice,
  AssistjeDesign.peach,
  AssistjeDesign.lilac,
  AssistjeDesign.chosenPresent,
];

/// Een groep: een gekleurd nummerrondje met inkrand, de naam, de voornamen
/// eronder, en omhoog/omlaag samen in één stickerpilletje.
class _GroupRow extends StatelessWidget {
  const _GroupRow({
    required this.number,
    required this.names,
    required this.group,
    required this.onEdit,
    this.onUp,
    this.onDown,
  });

  /// De plek in de volgorde (1, 2, …), voor het rondje.
  final int number;

  /// Volle naam → korte naam ([dutiesShortNames]).
  final Map<String, String> names;
  final DutyGroup group;
  final VoidCallback onEdit;
  final VoidCallback? onUp;
  final VoidCallback? onDown;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final ink = dark ? t.line : AssistjeDesign.ink;
    final tint = _groupTints[(number - 1) % _groupTints.length];
    Widget arrow(String key, String tip, IconData icon, VoidCallback? onTap) =>
        Semantics(
          container: true,
          button: true,
          enabled: onTap != null,
          label: tip,
          onTap: onTap,
          excludeSemantics: true,
          child: Tooltip(
            message: tip,
            child: InkWell(
              key: ValueKey(key),
              onTap: onTap,
              child: SizedBox(
                width: 40,
                height: 36,
                child: Icon(
                  icon,
                  size: 15,
                  color: onTap == null ? t.line : t.ink,
                ),
              ),
            ),
          ),
        );
    // Licht (bord Diensten): omhoog en omlaag als twee stickertjes van 40
    // (ronding 12, schaduw 2), elk met een tikvlak van 44.
    Widget boardArrow(
      String key,
      String tip,
      IconData icon,
      VoidCallback? on,
    ) => DutiesStickerButton(
      key: ValueKey(key),
      label: tip,
      width: 40,
      height: 40,
      radius: 12,
      lift: StickerLift.dot,
      onTap: on,
      child: Icon(icon, size: 16, color: AssistjeDesign.ink),
    );
    final arrows = dark
        ? Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: t.line, width: 1.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                arrow(
                  'duties-group-${group.id}-up',
                  l10n.dutiesGroupMoveUp,
                  PhosphorIconsBold.caretUp,
                  onUp,
                ),
                Container(width: 1, height: 18, color: t.lineSoft),
                arrow(
                  'duties-group-${group.id}-down',
                  l10n.dutiesGroupMoveDown,
                  PhosphorIconsBold.caretDown,
                  onDown,
                ),
              ],
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              boardArrow(
                'duties-group-${group.id}-up',
                l10n.dutiesGroupMoveUp,
                PhosphorIconsBold.caretUp,
                onUp,
              ),
              const SizedBox(width: 4),
              boardArrow(
                'duties-group-${group.id}-down',
                l10n.dutiesGroupMoveDown,
                PhosphorIconsBold.caretDown,
                onDown,
              ),
            ],
          );
    return InkWell(
      key: ValueKey('duties-group-${group.id}'),
      onTap: onEdit,
      child: Padding(
        padding: dark
            ? const EdgeInsets.fromLTRB(16, 12, 12, 12)
            : const EdgeInsets.fromLTRB(14, 8, 10, 8),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: dark ? tint.withValues(alpha: 0.2) : tint,
                  shape: BoxShape.circle,
                  border: Border.all(color: ink, width: 1.5),
                ),
                child: Text(
                  '$number',
                  style: DesignType.cond(
                    fontSize: 16,
                    color: dark ? t.ink : AssistjeDesign.ink,
                    height: 1,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: t.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    group.members.isEmpty
                        ? l10n.dutiesGroupNoMembers
                        : group.members
                              .map((m) => names[m.name] ?? m.name)
                              .join(', '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    semanticsLabel: group.members.isEmpty
                        ? null
                        : group.members.map((m) => m.name).join(', '),
                    style: dark
                        ? TextStyle(fontSize: 13, color: t.muted)
                        : TextStyle(fontSize: 14, color: t.inkSoft),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            arrows,
          ],
        ),
      ),
    );
  }
}

/// Een klein kalenderblaadje met inkrand — weekdag in de
/// smalle hoofdletter, het dagcijfer groot, de maand eronder.
class _DateSticker extends StatelessWidget {
  const _DateSticker({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return ExcludeSemantics(
      child: Container(
        width: 44,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: dark ? t.line : AssistjeDesign.ink,
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: dark ? t.raised : AssistjeDesign.sun,
              padding: const EdgeInsets.symmetric(vertical: 1),
              child: Text(
                DateTile.weekdayLabel(date).toUpperCase(),
                textAlign: TextAlign.center,
                style: DesignType.cond(
                  fontSize: 10,
                  color: dark ? t.inkSoft : AssistjeDesign.ink,
                  height: 1.2,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 3),
              child: Column(
                children: [
                  Text(
                    '${date.day}',
                    style: DesignType.cond(
                      fontSize: 18,
                      color: t.ink,
                      height: 1,
                    ),
                  ),
                  Text(
                    DateTile.monthLabel(date),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: t.muted,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// De titel en de regel eronder van een beurt. De datum staat in het
/// blaadje, dus niet nog eens in de regel eronder (en zonder wedstrijd is
/// hij de titel niet meer).
(String, String) _assignmentLines(
  AppLocalizations l10n,
  DutiesOverview overview,
  DutyAssignment a,
) {
  final who = overview.assignsPeople
      ? (a.playerName ?? l10n.dutiesNoPerson)
      : a.groupName;
  final time = a.startsAt == null
      ? null
      : [
          dutiesTimeLabel(a.startsAt!),
          if (a.endsAt != null) dutiesTimeLabel(a.endsAt!),
        ].join(' – ');
  final primary = overview.isMatchBound
      ? (a.eventLabel ?? l10n.dutiesNoMatchLinked)
      : dutiesDateLabel(a.scheduledFor);
  final sticker = a.date != null;
  final title = sticker && !overview.isMatchBound ? (who ?? primary) : primary;
  final detail = [
    if (!sticker && overview.isMatchBound) dutiesDateLabel(a.scheduledFor),
    if (overview.isMatchBound || !sticker) ?who,
    ?time,
    if ((a.notes ?? '').trim().isNotEmpty) a.notes!,
  ].join(' · ');
  return (title, detail);
}

/// Licht (bord Diensten): een beurt als eigen sticker. Datumblok van 52,
/// titel en wie eronder, rechtsonder "Gedaan" (veldgroen als hij gedaan
/// is, anders wit), wijzigen (zon-geel) en verwijderen (wit, rode
/// prullenbak), elk 40 hoog met een tikvlak van 44.
class _AssignmentSticker extends StatelessWidget {
  const _AssignmentSticker({
    required this.assignment,
    required this.overview,
    required this.onToggleDone,
    required this.onEdit,
    required this.onDelete,
  });

  final DutyAssignment assignment;
  final DutiesOverview overview;
  final VoidCallback onToggleDone;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  /// "gedaan" → "Gedaan" (de knop op het bord).
  static String _sentence(String text) =>
      text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final a = assignment;
    final date = a.date;
    final (title, detail) = _assignmentLines(l10n, overview, a);
    Widget square(
      String key,
      String label,
      Color fill,
      Widget icon,
      VoidCallback on,
    ) => DutiesStickerButton(
      key: ValueKey(key),
      label: label,
      fill: fill,
      width: 40,
      height: 40,
      radius: 12,
      lift: StickerLift.dot,
      onTap: on,
      child: icon,
    );

    return AppCard(
      key: ValueKey('duties-assignment-${a.id}'),
      // Het bord: 12/14 rondom en 10 tussen de regels. De tikvlakken (44)
      // steken 2 buiten de knoppen (40): rechts, onder en erboven 2 minder.
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (date != null) ...[
                // VoiceOver leest de datum uit het blok, behalve als de
                // titel hem al noemt (een beurt zonder wie).
                ExcludeSemantics(
                  excluding: title == dutiesDateLabel(a.scheduledFor),
                  child: DutiesDateBlock(date: date),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AssistjeDesign.ink,
                        height: 1.25,
                      ),
                    ),
                    if (detail.isNotEmpty)
                      Text(
                        detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          color: t.inkSoft,
                          height: 1.3,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Flexible(
                child: DutiesStickerButton(
                  key: ValueKey('duties-assignment-${a.id}-done'),
                  label: a.isDone ? l10n.dutiesMarkUndone : l10n.dutiesMarkDone,
                  fill: a.isDone ? AssistjeDesign.grass : Colors.white,
                  height: 40,
                  radius: 12,
                  lift: StickerLift.dot,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  tooltip: false,
                  onTap: onToggleDone,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        PhosphorIconsBold.check,
                        size: 16,
                        color: AssistjeDesign.ink,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          _sentence(l10n.dutiesDone),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AssistjeDesign.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // 8 tussen de stickers: "Gedaan" is breder dan 44 (zijn
              // tikvlak steekt niet uit), het potlood wel 2.
              const SizedBox(width: 6),
              square(
                'duties-assignment-${a.id}-edit',
                l10n.dutiesEdit,
                AssistjeDesign.sun,
                const Icon(
                  PhosphorIconsBold.pencilSimple,
                  size: 18,
                  color: AssistjeDesign.ink,
                ),
                onEdit,
              ),
              const SizedBox(width: 4),
              // Rood alleen in de letter (de prullenbak), nooit als vlak.
              square(
                'duties-assignment-${a.id}-delete',
                l10n.dutiesDelete,
                Colors.white,
                const Icon(
                  PhosphorIconsBold.trash,
                  size: 18,
                  color: AssistjeDesign.dangerText,
                ),
                onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Licht: "Beurten dit seizoen" als één sticker. Rijen van minstens 46 met
/// stippellijnen ertussen: de naam, per beurt het getekende icoon van de
/// dienst (hooguit [maxGlyphs]) en het aantal in Archivo Black.
class _BoardSeasonCounts extends StatelessWidget {
  const _BoardSeasonCounts({required this.rows, required this.glyph});

  final List<(String, int)> rows;
  final GlyphName glyph;

  /// Meer tekeningen passen niet naast een naam; het cijfer telt verder.
  static const int maxGlyphs = 5;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      key: const ValueKey('duties-season-counts'),
      // Het bord: 4 extra boven het label, 8 (14 − 6) tot de kaart.
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DutiesSectionTitle(l10n.dutiesSeasonCounts),
          const SizedBox(height: 8),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (index, (name, count)) in rows.indexed) ...[
                  if (index > 0) const StickerDivider(),
                  MergeSemantics(
                    child: ConstrainedBox(
                      key: ValueKey('duties-season-row-$index'),
                      constraints: const BoxConstraints(minHeight: 46),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AssistjeDesign.ink,
                                ),
                              ),
                            ),
                            if (count > 0) ...[
                              const SizedBox(width: 10),
                              ExcludeSemantics(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (
                                      var i = 0;
                                      i < math.min(count, maxGlyphs);
                                      i++
                                    ) ...[
                                      if (i > 0) const SizedBox(width: 2),
                                      Glyph(glyph, size: 20),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(width: 10),
                            ConstrainedBox(
                              constraints: const BoxConstraints(minWidth: 22),
                              child: Text(
                                '$count',
                                textAlign: TextAlign.right,
                                style: DesignType.wide(
                                  fontSize: 16,
                                  color: AssistjeDesign.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AssignmentRow extends StatelessWidget {
  const _AssignmentRow({
    required this.assignment,
    required this.overview,
    required this.onToggleDone,
    required this.onEdit,
    required this.onDelete,
  });

  final DutyAssignment assignment;
  final DutiesOverview overview;
  final VoidCallback onToggleDone;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final a = assignment;
    final date = a.date;
    final sticker = date != null;
    final (title, detail) = _assignmentLines(l10n, overview, a);

    return Padding(
      key: ValueKey('duties-assignment-${a.id}'),
      padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
      child: Row(
        children: [
          if (sticker) ...[_DateSticker(date: date), const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                    ),
                    if (a.isDone) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        PhosphorIconsBold.check,
                        size: 12,
                        color: StatusColors.emerald600,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        l10n.dutiesDone,
                        style: TextStyle(fontSize: 11, color: t.muted),
                      ),
                    ],
                  ],
                ),
                if (detail.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: t.muted),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            key: ValueKey('duties-assignment-${a.id}-done'),
            tooltip: a.isDone ? l10n.dutiesMarkUndone : l10n.dutiesMarkDone,
            color: a.isDone ? StatusColors.emerald600 : t.muted,
            icon: _DoneDot(done: a.isDone),
            onPressed: onToggleDone,
          ),
          IconButton(
            key: ValueKey('duties-assignment-${a.id}-edit'),
            tooltip: l10n.dutiesEdit,
            color: t.muted,
            icon: const Icon(PhosphorIconsBold.pencilSimple, size: 18),
            onPressed: onEdit,
          ),
          IconButton(
            key: ValueKey('duties-assignment-${a.id}-delete'),
            tooltip: l10n.dutiesDelete,
            // Stil grijs, zoals het potlood; het rood staat pas in de
            // bevestiging. Een rij vol rode prullenbakken schreeuwt.
            color: t.muted,
            icon: const Icon(PhosphorIconsBold.trash, size: 18),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

/// Het vinkje van de agenda. Gedaan is de "aanwezig"-sticker
/// (lichtgroen, inkrand, donkergroene vink), open een stil wit rondje.
class _DoneDot extends StatelessWidget {
  const _DoneDot({required this.done});

  final bool done;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done
            ? (dark ? const Color(0xFF143D2A) : AssistjeDesign.chosenPresent)
            : (dark ? Colors.transparent : t.surface),
        border: Border.all(
          color: done
              ? (dark ? const Color(0xFF7EE3A8) : AssistjeDesign.ink)
              : t.line,
          width: done ? 2 : 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        PhosphorIconsBold.check,
        size: 15,
        color: done
            ? (dark ? const Color(0xFF7EE3A8) : AssistjeDesign.gainInk)
            : t.muted.withValues(alpha: 0.7),
      ),
    );
  }
}

/// "Beurten dit seizoen": naam en aantal.
class _SeasonCounts extends StatelessWidget {
  const _SeasonCounts({required this.rows});

  final List<(String, int)> rows;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return DutiesCard(
      key: const ValueKey('duties-season-counts'),
      title: l10n.dutiesSeasonCounts,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(
          children: [
            for (final (name, count) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, color: t.inkSoft),
                      ),
                    ),
                    Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: t.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
