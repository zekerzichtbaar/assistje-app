import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../agenda/presentation/widgets/duty_icons.dart';
import '../application/duty_overview_controller.dart';
import '../data/models/duty_overview_models.dart';
import 'widgets/duties_ui.dart';

/// Diensten voor wie geen trainer is (`Pages/Player/Duties.tsx`, `/diensten`):
/// eerst wat jij moet doen, daarna per dienst wat er gepland staat en wie in
/// welke groep zit. Alleen lezen; een beurt bij een wedstrijd opent die
/// wedstrijd. Plannen blijft bij de trainer op `/duties`.
class DutyOverviewScreen extends ConsumerWidget {
  const DutyOverviewScreen({super.key});

  Future<void> _refresh(BuildContext context, WidgetRef ref, int teamId) async {
    final l10n = AppLocalizations.of(context);
    final error = await ref
        .read(dutyOverviewControllerProvider(teamId).notifier)
        .refresh();
    if (error != null && context.mounted) {
      showDutiesError(context, l10n.dutiesLoadError, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(dutyOverviewControllerProvider(teamId));
    final overview = async.value;

    final List<Widget> content;
    if (overview != null) {
      content = [
        SliverReveal(
          sliver: SliverMainAxisGroup(slivers: _content(context, overview)),
        ),
      ];
    } else if (async.hasError) {
      content = [
        SliverToBoxAdapter(
          child: EmptyState(
            key: const ValueKey('duty-overview-error'),
            icon: PhosphorIconsDuotone.warningCircle,
            title: l10n.dutiesLoadError,
            description: dutiesErrorText(l10n, async.error),
            action: PrimaryButton(
              key: const ValueKey('duty-overview-retry'),
              label: l10n.retry,
              onPressed: () => _refresh(context, ref, teamId),
            ),
          ),
        ),
      ];
    } else {
      content = const [
        SliverToBoxAdapter(
          child: SkeletonList(key: ValueKey('duty-overview-loading')),
        ),
      ];
    }

    // Titel in de topbar. Zelfde key als de placeholder: de shell-tests
    // lezen de schermtitel via `placeholder-title`. Licht: 18 van de kant,
    // zoals `/duties`.
    final side = AssistjeDesign.of(context).dark ? 12.0 : 18.0;
    return ShellBar(
      title: l10n.navDuties,
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        key: const ValueKey('duty-overview-screen'),
        body: AppRefresh(
          onRefresh: () => _refresh(context, ref, teamId),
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

  List<Widget> _content(BuildContext context, DutyOverview overview) {
    final l10n = AppLocalizations.of(context);
    if (!AssistjeDesign.of(context).dark) {
      return _boardContent(context, overview);
    }
    if (overview.duties.isEmpty) {
      // Een kaart met de getekende vlag en één regel (`Player/Duties.tsx`).
      final t = AssistjeTokens.of(context);
      return [
        SliverToBoxAdapter(
          child: AppCard(
            key: const ValueKey('duty-overview-empty'),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 80),
            child: Column(
              children: [
                const Glyph(
                  GlyphName.flag,
                  key: ValueKey('duty-overview-empty-glyph'),
                  size: 48,
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.dutyOverviewEmpty,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: t.muted),
                ),
              ],
            ),
          ),
        ),
      ];
    }
    final cards = <Widget>[
      DutiesCard(
        key: const ValueKey('duty-overview-mine'),
        title: l10n.dutyOverviewMineTitle,
        child: overview.mine.isEmpty
            ? _Quiet(
                l10n.dutyOverviewMineEmpty,
                key: const ValueKey('duty-overview-mine-empty'),
              )
            : _Rows([
                for (final row in overview.mine)
                  _DutyRow(row: row, showType: true, keyPrefix: 'mine'),
              ]),
      ),
      for (final type in overview.duties) _TypeCard(type: type),
    ];
    return [
      SliverList.separated(
        itemCount: cards.length,
        itemBuilder: (context, index) => cards[index],
        separatorBuilder: (context, index) => const SizedBox(height: 12),
      ),
    ];
  }

  // ── Licht: de taal van het bord Diensten (zoals `/duties`) ──────────────

  /// Per blok een kop in smalle hoofdletters, dan de beurten als losse
  /// stickers; 14 tussen de blokken. Zonder diensten praat Daan.
  List<Widget> _boardContent(BuildContext context, DutyOverview overview) {
    final l10n = AppLocalizations.of(context);
    if (overview.duties.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: EmptyState(
            key: const ValueKey('duty-overview-empty'),
            icon: PhosphorIconsDuotone.flag,
            glyph: GlyphName.flag,
            title: l10n.dutyOverviewEmptyTitle,
            description: l10n.dutyOverviewEmpty,
          ),
        ),
      ];
    }
    final blocks = <Widget>[
      _BoardMine(rows: overview.mine),
      for (final type in overview.duties) _BoardType(type: type),
    ];
    return [
      SliverList.separated(
        itemCount: blocks.length,
        itemBuilder: (context, index) => blocks[index],
        separatorBuilder: (context, index) =>
            const SizedBox(height: _Board.blockGap),
      ),
    ];
  }
}

/// De maten van `/diensten` in licht.
abstract final class _Board {
  /// Tussen de blokken.
  static const double blockGap = 14;

  /// Van een kop tot wat eronder staat.
  static const double headGap = 8;

  /// Tussen twee beurten.
  static const double stickerGap = 10;
}

/// Licht: "Jouw beurten". Elke beurt is een zon-gele sticker (jij,
/// stickervel regel 3); sta je nergens op, dan zegt Daan het.
class _BoardMine extends StatelessWidget {
  const _BoardMine({required this.rows});

  final List<DutyOverviewRow> rows;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      key: const ValueKey('duty-overview-mine'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DutiesSectionTitle(
          l10n.dutyOverviewMineTitle,
          count: rows.isEmpty ? null : rows.length,
        ),
        const SizedBox(height: _Board.headGap),
        if (rows.isEmpty)
          DaanBubble(
            key: const ValueKey('duty-overview-mine-empty'),
            text: l10n.dutyOverviewMineEmpty,
          )
        else
          for (final (index, row) in rows.indexed) ...[
            if (index > 0) const SizedBox(height: _Board.stickerGap),
            _DutySticker(row: row, keyPrefix: 'mine', showType: true),
          ],
      ],
    );
  }
}

/// Licht: één diensttype. De kop met de tekening van de dienst, de
/// geplande beurten als stickers (hooguit 8, met een stickerknop naar de
/// agenda voor de rest) en bij een groepsdienst wie in welke groep zit.
class _BoardType extends StatelessWidget {
  const _BoardType({required this.type});

  final DutyOverviewType type;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final hasGroups = type.groups.isNotEmpty;
    final more = type.more;
    return Column(
      key: ValueKey('duty-overview-type-${type.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const SizedBox(width: 4),
            ExcludeSemantics(
              child: DutyIcon(
                key: ValueKey('duty-overview-type-${type.id}-glyph'),
                icon: type.icon,
                size: 20,
              ),
            ),
            const SizedBox(width: 2),
            Expanded(child: DutiesSectionTitle(type.name)),
          ],
        ),
        const SizedBox(height: _Board.headGap),
        if (hasGroups) ...[
          _BoardSubHeading(l10n.dutyOverviewPlanned),
          const SizedBox(height: 6),
        ],
        if (type.upcoming.isEmpty)
          // Niets om aan te raken: een rand zonder schaduw.
          AppCard(
            key: ValueKey('duty-overview-type-${type.id}-empty'),
            lifted: false,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Text(
              l10n.dutyOverviewNothingPlanned,
              style: TextStyle(fontSize: 14, color: t.inkSoft, height: 1.3),
            ),
          )
        else
          for (final (index, row) in type.upcoming.indexed) ...[
            if (index > 0) const SizedBox(height: _Board.stickerGap),
            _DutySticker(row: row, keyPrefix: 'type-${type.id}'),
          ],
        if (more > 0) ...[
          // Het tikvlak (44) steekt 2 boven de sticker (40) uit.
          const SizedBox(height: _Board.stickerGap - 2),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: DutiesStickerButton(
              key: ValueKey('duty-overview-type-${type.id}-more'),
              label: l10n.dutyOverviewMore(more),
              height: 40,
              radius: 12,
              lift: StickerLift.dot,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              tooltip: false,
              onTap: () => context.go(AppRoutes.agenda),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      l10n.dutyOverviewMore(more),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AssistjeDesign.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    PhosphorIconsBold.arrowRight,
                    size: 14,
                    color: AssistjeDesign.ink,
                  ),
                ],
              ),
            ),
          ),
        ],
        if (hasGroups) ...[
          const SizedBox(height: 14),
          _BoardSubHeading(l10n.dutyOverviewGroups),
          const SizedBox(height: 6),
          _BoardGroups(groups: type.groups),
        ],
      ],
    );
  }
}

/// Licht: een kopje binnen een dienst ("Gepland", "Groepen"): smalle
/// hoofdletters in inkt, een maatje kleiner dan de blokkop.
class _BoardSubHeading extends StatelessWidget {
  const _BoardSubHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 4),
    child: Semantics(
      header: true,
      child: Text(text.toUpperCase(), style: DutiesFieldLabel.boardStyle()),
    ),
  );
}

/// Licht: een beurt als sticker, in de taal van `/duties`. Links het
/// datumblok met een perzik band (dienst, regel 3), dan de dienst (in "Jouw
/// beurten") of wie hem doet, eronder tijd, wedstrijd en notitie. In "Jouw
/// beurten" is de sticker zon-geel; elders staat het scheve "Jij" erop. Bij
/// een wedstrijd tik je door: dan heeft hij schaduw en een pijltje, anders
/// alleen een rand (regel 2).
class _DutySticker extends StatelessWidget {
  const _DutySticker({
    required this.row,
    required this.keyPrefix,
    this.showType = false,
  });

  final DutyOverviewRow row;
  final String keyPrefix;
  final bool showType;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    // De clubdag: alleen het datumdeel, niet omgerekend naar het toestel.
    final day = row.date.length >= 10 ? row.date.substring(0, 10) : row.date;
    final date = DateTime.tryParse(day);
    final start = row.startsAt == null ? null : dutiesTimeLabel(row.startsAt!);
    final end = row.endsAt == null ? null : dutiesTimeLabel(row.endsAt!);
    final time = start == null ? null : (end == null ? start : '$start – $end');
    final notes = (row.notes ?? '').trim();
    final detail = [
      ?time,
      ?row.eventLabel,
      if (notes.isNotEmpty) notes,
    ].join(' · ');
    final who =
        row.groupName ??
        (row.playerNames.isNotEmpty
            ? row.playerNames.join(', ')
            : l10n.dutyOverviewNobody);
    final eventId = row.eventId;

    final title = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showType) ...[
          ExcludeSemantics(
            child: DutyIcon(icon: row.icon, dutyType: row.dutyType, size: 18),
          ),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            showType ? row.title : who,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AssistjeDesign.ink,
              height: 1.25,
            ),
          ),
        ),
      ],
    );

    final card = AppCard(
      key: ValueKey('duty-overview-$keyPrefix-${row.dutyId}'),
      tint: showType ? AssistjeDesign.sun : null,
      lifted: eventId != null,
      onTap: eventId == null
          ? null
          : () => context.push(AppRoutes.event(eventId)),
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          if (date != null) ...[
            DutiesDateBlock(date: date, band: AssistjeDesign.peach),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [title, if (row.done) const _DoneTag()],
                ),
                if (detail.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      detail,
                      style: TextStyle(
                        fontSize: 14,
                        color: t.inkSoft,
                        height: 1.3,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (!showType && row.mine) ...[
            const SizedBox(width: 10),
            YouTag(label: l10n.dutyOverviewMine),
          ],
          if (eventId != null) ...[
            const SizedBox(width: 8),
            const PhosphorIcon(
              PhosphorIconsBold.caretRight,
              size: 16,
              color: AssistjeDesign.ink,
            ),
          ],
        ],
      ),
    );
    return eventId == null ? card : Semantics(button: true, child: card);
  }
}

/// Licht: "gedaan" als veldgroen labeltje met inkrand, zonder schaduw (het
/// informeert alleen).
class _DoneTag extends StatelessWidget {
  const _DoneTag();

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('duty-overview-done'),
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
    decoration: BoxDecoration(
      color: AssistjeDesign.grass,
      borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
      border: Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
      ),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          PhosphorIconsBold.check,
          size: 12,
          color: AssistjeDesign.ink,
        ),
        const SizedBox(width: 3),
        Text(
          AppLocalizations.of(context).dutiesDone.toUpperCase(),
          style: DesignType.cond(
            fontSize: 11,
            color: AssistjeDesign.ink,
            height: 1.2,
            letterSpacing: 11 * 0.06,
          ),
        ),
      ],
    ),
  );
}

/// Licht: de groepen van een groepsdienst in één kaart met stippellijnen.
/// Hij informeert alleen, dus rand zonder schaduw. Jouw groep is een
/// zon-gele sticker in de kaart (ronding 12, marge 2/6) met "Jij" erop en
/// heeft geen stippellijnen naast zich.
class _BoardGroups extends StatelessWidget {
  const _BoardGroups({required this.groups});

  final List<DutyOverviewGroup> groups;

  @override
  Widget build(BuildContext context) => AppCard(
    lifted: false,
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, group) in groups.indexed) ...[
          if (index > 0 && !group.mine && !groups[index - 1].mine)
            const StickerDivider(indent: 14, endIndent: 14),
          _BoardGroupRow(group: group),
        ],
      ],
    ),
  );
}

class _BoardGroupRow extends StatelessWidget {
  const _BoardGroupRow({required this.group});

  final DutyOverviewGroup group;

  /// Van de kaartrand tot de tekst.
  static const double _inset = 14;
  static const double _padV = 10;
  static const double _marginH = 6;
  static const double _marginV = 2;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final mine = group.mine;
    final content = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                group.name,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: mine ? FontWeight.w800 : FontWeight.w600,
                  color: AssistjeDesign.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                group.members.isEmpty
                    ? l10n.dutyOverviewNoMembers
                    : group.members.join(', '),
                style: TextStyle(fontSize: 14, color: t.inkSoft, height: 1.3),
              ),
            ],
          ),
        ),
        if (mine) ...[
          const SizedBox(width: 10),
          // Op een gele sticker is het label wit (zoals bij Stats).
          YouTag(label: l10n.dutyOverviewMine, fill: Colors.white),
        ],
      ],
    );
    final key = ValueKey('duty-overview-group-${group.id}');
    if (!mine) {
      return Padding(
        key: key,
        padding: const EdgeInsets.symmetric(
          horizontal: _inset,
          vertical: _padV,
        ),
        child: content,
      );
    }
    // Marge, rand en binnenruimte samen zijn die van een gewone rij: de
    // namen staan recht onder elkaar.
    const border = AssistjeDesign.stickerBorder;
    return Container(
      key: key,
      margin: const EdgeInsets.symmetric(
        horizontal: _marginH,
        vertical: _marginV,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: _inset - _marginH - border,
        vertical: _padV - _marginV - border,
      ),
      decoration: BoxDecoration(
        color: AssistjeDesign.sun,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AssistjeDesign.ink, width: border),
      ),
      child: content,
    );
  }
}

/// Donker: één diensttype: wat er gepland staat (hooguit 8, met een
/// verwijzing naar de agenda voor de rest) en bij een groepsdienst wie in
/// welke groep zit.
class _TypeCard extends StatelessWidget {
  const _TypeCard({required this.type});

  final DutyOverviewType type;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final hasGroups = type.groups.isNotEmpty;
    return DutiesCard(
      key: ValueKey('duty-overview-type-${type.id}'),
      title: type.name,
      icon: dutyIconFor(type.icon),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasGroups) _SubHeading(l10n.dutyOverviewPlanned),
          if (type.upcoming.isEmpty)
            _Quiet(
              l10n.dutyOverviewNothingPlanned,
              key: ValueKey('duty-overview-type-${type.id}-empty'),
            )
          else
            _Rows([
              for (final row in type.upcoming)
                _DutyRow(row: row, keyPrefix: 'type-${type.id}'),
            ]),
          if (type.more > 0)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: ValueKey('duty-overview-type-${type.id}-more'),
                onPressed: () => context.go(AppRoutes.agenda),
                child: Text(l10n.dutyOverviewMore(type.more)),
              ),
            ),
          if (hasGroups) ...[
            _SubHeading(l10n.dutyOverviewGroups),
            _Rows([
              for (final group in type.groups)
                Padding(
                  key: ValueKey('duty-overview-group-${group.id}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              group.name,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: t.ink,
                              ),
                            ),
                          ),
                          if (group.mine) ...[
                            const SizedBox(width: 8),
                            const _MineBadge(),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        group.members.isEmpty
                            ? l10n.dutyOverviewNoMembers
                            : group.members.join(', '),
                        style: TextStyle(fontSize: 13, color: t.muted),
                      ),
                    ],
                  ),
                ),
            ]),
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

/// Donker: één beurt. Met [showType] (Jouw beurten) staan icoon en diensttype
/// voorop; anders wie het doet, met "Jij" als jij erbij bent. Bij een
/// wedstrijd tik je door naar die wedstrijd.
class _DutyRow extends StatelessWidget {
  const _DutyRow({
    required this.row,
    required this.keyPrefix,
    this.showType = false,
  });

  final DutyOverviewRow row;
  final String keyPrefix;
  final bool showType;

  /// Wanneer, en waarbij: datum, tijd, wedstrijd en notitie op één regel.
  String _whenLine() {
    final day = row.date.length >= 10 ? row.date.substring(0, 10) : row.date;
    final start = row.startsAt == null ? null : dutiesTimeLabel(row.startsAt!);
    final end = row.endsAt == null ? null : dutiesTimeLabel(row.endsAt!);
    final time = start == null ? null : (end == null ? start : '$start – $end');
    return [
      if (day.isNotEmpty) dutiesDateLabel(day),
      ?time,
      ?row.eventLabel,
      if ((row.notes ?? '').trim().isNotEmpty) row.notes!.trim(),
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    // Bij een groep staat de groepsnaam voorop; bij personen zijn de namen
    // het hele verhaal.
    final who =
        row.groupName ??
        (row.playerNames.isNotEmpty
            ? row.playerNames.join(', ')
            : l10n.dutyOverviewNobody);
    final eventId = row.eventId;

    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            if (showType) ...[
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: row.mine
                      ? StatusColors.emerald500.withValues(alpha: 0.15)
                      : t.sunken,
                ),
                child: DutyIcon(
                  icon: row.icon,
                  dutyType: row.dutyType,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        showType ? row.title : who,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                      if (!showType && row.mine) const _MineBadge(),
                      if (row.done)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              PhosphorIconsBold.check,
                              size: 12,
                              color: t.muted,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              l10n.dutiesDone,
                              style: TextStyle(fontSize: 11, color: t.muted),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _whenLine(),
                    style: TextStyle(fontSize: 13, color: t.muted),
                  ),
                ],
              ),
            ),
            if (eventId != null) ...[
              const SizedBox(width: 8),
              PhosphorIcon(
                PhosphorIconsBold.caretRight,
                size: 14,
                color: t.muted,
              ),
            ],
          ],
        ),
      ),
    );

    final key = ValueKey('duty-overview-$keyPrefix-${row.dutyId}');
    if (eventId == null) return KeyedSubtree(key: key, child: body);
    return Semantics(
      button: true,
      child: InkWell(
        key: key,
        onTap: () => context.push(AppRoutes.event(eventId)),
        child: body,
      ),
    );
  }
}

/// Donker: "Jij" als zacht groen pilletje: jij staat op deze beurt of in
/// deze groep.
class _MineBadge extends StatelessWidget {
  const _MineBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: StatusColors.emerald500.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
      ),
      child: Text(
        AppLocalizations.of(context).dutyOverviewMine,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: StatusColors.emerald400,
        ),
      ),
    );
  }
}

/// Rijen met haarlijnen ertussen.
class _Rows extends StatelessWidget {
  const _Rows(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const StickerDivider(indent: 16, endIndent: 16),
          children[i],
        ],
      ],
    );
  }
}

/// Kopje binnen een kaart ("Gepland", "Groepen").
class _SubHeading extends StatelessWidget {
  const _SubHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Semantics(
        header: true,
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
            color: t.muted,
          ),
        ),
      ),
    );
  }
}

/// Een rustige regel tekst als er niets is.
class _Quiet extends StatelessWidget {
  const _Quiet(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    child: Text(
      text,
      style: TextStyle(fontSize: 14, color: AssistjeTokens.of(context).muted),
    ),
  );
}
