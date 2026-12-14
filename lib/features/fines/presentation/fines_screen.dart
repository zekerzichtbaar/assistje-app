import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/theme/theme_providers.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../event/presentation/widgets/event_match_field.dart';
import '../application/fines_controller.dart';
import '../application/money.dart';
import '../data/models/fines_models.dart';
import 'widgets/fine_form_sheet.dart';
import 'widgets/fine_types_sheet.dart';
import 'widgets/fines_ui.dart';
import 'widgets/period_name_sheet.dart';
import 'widgets/person_fines_sheet.dart';
import 'widgets/pot_entry_sheet.dart';

/// De Boetepot (`Pages/Fines` in de PWA): periodekiezer, de pot en wat er
/// open staat, één rij per persoon (tik = detail), en de potregels. De
/// penningmeester (`can_manage`) deelt boetes uit, bewerkt ze en boekt geld
/// in of uit de pot; anderen zien alleen. Via "Beheer" (ook alleen voor de
/// penningmeester) hernoemt hij de periode, begint hij een nieuwe en beheert
/// hij de boetesoorten; de lopende periode sluit hij af vanaf de kaart.
class FinesScreen extends ConsumerStatefulWidget {
  const FinesScreen({super.key});

  @override
  ConsumerState<FinesScreen> createState() => _FinesScreenState();
}

class _FinesScreenState extends ConsumerState<FinesScreen> {
  FinesController _controller(int teamId) =>
      ref.read(finesControllerProvider(teamId).notifier);

  Future<void> _refresh(int teamId) async {
    final error = await _controller(teamId).refresh();
    if (error != null && mounted) {
      showFinesError(
        context,
        AppLocalizations.of(context).finesLoadError,
        error,
      );
    }
  }

  Future<void> _selectPeriod(int teamId, int periodId) async {
    unawaited(Haptics.selection());
    final error = await _controller(teamId).selectPeriod(periodId);
    if (error != null && mounted) {
      showFinesError(
        context,
        AppLocalizations.of(context).finesPeriodSwitchFailed,
        error,
      );
    }
  }

  Future<void> _giveFine(int teamId, FinesOverview overview) async {
    unawaited(Haptics.light());
    var count = 0;
    FineDraft? given;
    final done = await showFineFormSheet(
      context,
      people: overview.countingRows,
      types: overview.activeFineTypes,
      onSubmit: (draft) async {
        given = draft;
        final result = await _controller(teamId).recordFines(
          targets: draft.targets,
          typeId: draft.typeId,
          amountCents: draft.amountCents,
          description: draft.description,
        );
        count = result.count;
        return result.error;
      },
    );
    if ((done ?? false) && mounted) {
      showFineGivenNote(context, overview, given, count);
    }
  }

  Future<void> _potEntry(int teamId, {PotLine? entry}) async {
    unawaited(Haptics.light());
    final l10n = AppLocalizations.of(context);
    final controller = _controller(teamId);
    final entryId = entry?.id;
    var deleted = false;
    final done = await showPotEntrySheet(
      context,
      entry: entry,
      onSave: (draft) => entryId == null
          ? controller.createPotEntry(draft)
          : controller.updatePotEntry(entryId, draft),
      onDelete: entryId == null
          ? null
          : () async {
              final error = await controller.deletePotEntry(entryId);
              deleted = error == null;
              return error;
            },
    );
    if ((done ?? false) && mounted) {
      showFinesSuccess(context, deleted ? l10n.finesDeleted : l10n.finesSaved);
    }
  }

  /// Het "Beheer"-menu (`optionsOpen` in de PWA).
  Future<void> _manage(int teamId, FinesOverview overview) async {
    unawaited(Haptics.light());
    final l10n = AppLocalizations.of(context);
    final choice = await showAppSheet<_ManageAction>(
      context: context,
      title: l10n.finesManage,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ManageTile(
            key: const ValueKey('fines-manage-types'),
            icon: PhosphorIconsDuotone.currencyEur,
            glyph: GlyphName.coins,
            label: l10n.finesManageTypes,
            onTap: () => Navigator.of(context).pop(_ManageAction.types),
          ),
          _ManageTile(
            key: const ValueKey('fines-manage-rename'),
            icon: PhosphorIconsDuotone.pencilSimple,
            label: l10n.finesRenamePeriod,
            onTap: () => Navigator.of(context).pop(_ManageAction.rename),
          ),
          _ManageTile(
            key: const ValueKey('fines-manage-new-period'),
            icon: PhosphorIconsDuotone.calendarPlus,
            label: l10n.finesNewPeriod,
            onTap: () => Navigator.of(context).pop(_ManageAction.newPeriod),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    switch (choice) {
      case _ManageAction.types:
        final saved = await showFineTypesSheet(context, teamId: teamId);
        if ((saved ?? false) && mounted) {
          showFinesSuccess(context, l10n.finesSaved);
        }
      case _ManageAction.rename:
        final period = overview.period;
        final saved = await showPeriodNameSheet(
          context,
          title: l10n.finesRenamePeriod,
          label: l10n.finesPeriodNameLabel,
          note: l10n.finesRenameNote,
          submitLabel: l10n.finesSave,
          initial: period.name,
          onSubmit: (name) => _controller(teamId).renamePeriod(period.id, name),
        );
        if ((saved ?? false) && mounted) {
          showFinesSuccess(context, l10n.finesSaved);
        }
      case _ManageAction.newPeriod:
        final created = await showPeriodNameSheet(
          context,
          title: l10n.finesNewPeriod,
          label: l10n.finesNewPeriodLabel,
          note: l10n.finesNewPeriodNote,
          submitLabel: l10n.finesNewPeriodSubmit,
          onSubmit: (name) => _controller(teamId).createPeriod(name),
        );
        if ((created ?? false) && mounted) {
          showFinesSuccess(context, l10n.finesPeriodCreated);
        }
    }
  }

  /// De getoonde (lopende) periode afsluiten, na bevestiging.
  Future<void> _closePeriod(int teamId, FinePeriod period) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmFinesAction(
      context,
      message: l10n.finesClosePeriodConfirm(period.name),
      confirmLabel: l10n.finesClosePeriod,
      destructive: true,
    );
    if (!ok || !mounted) return;
    final error = await _controller(teamId).closePeriod(period.id);
    if (!mounted) return;
    if (error == null) {
      showFinesSuccess(context, l10n.finesPeriodClosedToast);
    } else if (!finesShowForbidden(context, error)) {
      showFinesError(context, l10n.finesSaveFailed, error);
    }
  }

  /// Eén keer per bezoek kijken of er een boete op jouw naam bij kwam.
  bool _receivedChecked = false;

  void _checkFineReceived(int teamId, FinesState state) {
    if (_receivedChecked || state.selectedPeriodId != null) return;
    _receivedChecked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      maybeShowFineReceived(
        context,
        ref.read(sharedPreferencesProvider),
        teamId,
        state.overview,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(finesControllerProvider(teamId));
    final state = async.value;

    final List<Widget> content;
    if (state != null) {
      _checkFineReceived(teamId, state);
      content = [
        SliverReveal(
          sliver: SliverMainAxisGroup(slivers: _content(teamId, state)),
        ),
      ];
    } else if (async.hasError) {
      content = [
        SliverToBoxAdapter(
          child: EmptyState(
            key: const ValueKey('fines-error'),
            icon: PhosphorIconsDuotone.warningCircle,
            title: l10n.finesLoadError,
            description: finesErrorText(l10n, async.error),
            action: PrimaryButton(
              key: const ValueKey('fines-retry'),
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
            key: ValueKey('fines-loading'),
            children: [
              Skeleton(height: 120, radius: AssistjeTokens.radius2xl),
              SizedBox(height: 12),
              SkeletonList(count: 4),
            ],
          ),
        ),
      ];
    }

    // Licht: 18 van de kant (bord Boetepot); donker 12 zoals het was.
    final side = AssistjeDesign.of(context).dark ? 12.0 : 18.0;

    // Titel in de topbar (zelfde key als de placeholder: de shell-tests
    // lezen de schermtitel via `placeholder-title`); "Beheer" onder de ⋯.
    return ShellBar(
      title: l10n.navFines,
      titleKey: const Key('placeholder-title'),
      actions: [
        if (state != null && state.overview.canManage)
          ShellAction(
            key: const ValueKey('fines-manage'),
            label: l10n.finesManage,
            icon: PhosphorIconsDuotone.gearSix,
            onTap: () => _manage(teamId, state.overview),
          ),
      ],
      child: Scaffold(
        key: const ValueKey('fines-screen'),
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

  List<Widget> _content(int teamId, FinesState state) {
    final l10n = AppLocalizations.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final overview = state.overview;
    final canManage = overview.canManage;
    final showPeriods = overview.periods.length > 1;

    void openPerson(FineRow row) {
      unawaited(Haptics.light());
      unawaited(
        showPersonFinesSheet(
          context,
          teamId: teamId,
          row: row,
          overview: overview,
        ),
      );
    }

    return [
      if (showPeriods)
        SliverToBoxAdapter(
          child: Padding(
            // Licht: 14 tot de samenvatting, min het tikvlak onder de sticker.
            padding: EdgeInsets.only(
              bottom: dark ? 12 : 14 - _PeriodChip.tapInset,
            ),
            child: SingleChildScrollView(
              key: const ValueKey('fines-periods'),
              scrollDirection: Axis.horizontal,
              // Licht: de schaduw van de laatste sticker niet afknippen.
              clipBehavior: dark ? Clip.hardEdge : Clip.none,
              child: Row(
                children: [
                  for (final period in overview.periods)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: dark
                          ? StickerChoicePill(
                              key: ValueKey('fines-period-${period.id}'),
                              label: period.isClosed
                                  ? l10n.finesPeriodClosed(period.name)
                                  : period.name,
                              selected: period.id == overview.period.id,
                              onTap: state.switching
                                  ? null
                                  : () => _selectPeriod(teamId, period.id),
                            )
                          : _PeriodChip(
                              key: ValueKey('fines-period-${period.id}'),
                              label: period.isClosed
                                  ? l10n.finesPeriodClosed(period.name)
                                  : period.name,
                              selected: period.id == overview.period.id,
                              onTap: state.switching
                                  ? null
                                  : () => _selectPeriod(teamId, period.id),
                            ),
                    ),
                ],
              ),
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: _SummaryCard(
          overview: overview,
          // Zonder periodekiezer staat de naam in de samenvatting.
          named: !showPeriods,
          onClosePeriod: canManage && !overview.period.isClosed
              ? () => _closePeriod(teamId, overview.period)
              : null,
        ),
      ),
      if (canManage)
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: dark ? 12 : 14),
            child: Row(
              children: [
                Expanded(
                  child: PrimaryButton(
                    key: const ValueKey('fines-give'),
                    label: l10n.finesGiveFine,
                    expand: true,
                    icon: const Icon(PhosphorIconsBold.plus, size: 16),
                    onPressed: () => _giveFine(teamId, overview),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SecondaryButton(
                    key: const ValueKey('fines-add-pot'),
                    label: l10n.finesAddPotEntry,
                    expand: true,
                    onPressed: () => _potEntry(teamId),
                  ),
                ),
              ],
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: FinesSectionTitle(l10n.finesPeopleTitle, board: true),
      ),
      if (overview.rows.isEmpty)
        SliverToBoxAdapter(
          child: EmptyState(
            key: const ValueKey('fines-empty'),
            icon: PhosphorIconsDuotone.coins,
            title: l10n.finesEmptyTitle,
            description: l10n.finesEmptyDescription,
          ),
        )
      else if (dark)
        SliverList.builder(
          itemCount: overview.rows.length,
          itemBuilder: (context, index) {
            final row = overview.rows[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _PersonTile(row: row, onTap: () => openPerson(row)),
            );
          },
        )
      else
        SliverToBoxAdapter(
          child: _PeopleCard(rows: overview.rows, onTap: openPerson),
        ),
      SliverToBoxAdapter(
        child: FinesSectionTitle(l10n.finesPotTitle, board: true),
      ),
      SliverToBoxAdapter(
        child: _PotCard(
          pot: overview.pot,
          onEdit: canManage ? (line) => _potEntry(teamId, entry: line) : null,
        ),
      ),
    ];
  }
}

enum _ManageAction { types, rename, newPeriod }

class _ManageTile extends StatelessWidget {
  const _ManageTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.glyph,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// De getekende variant van [icon] (`SheetAction` met
  /// `<Glyph … size={20} />` op het web), als die er is.
  final GlyphName? glyph;

  /// Licht: de ruimte onder elke rij (de schaduw valt erin).
  static const double gap = 10;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    if (!AssistjeDesign.of(context).dark) return _sticker(context);
    return InkWell(
      borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Row(
          children: [
            if (glyph case final glyph?)
              Glyph(glyph, size: 20)
            else
              AppIcon(icon, color: t.inkSoft),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: t.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Licht: een tikbare sticker (wit, inkrand, ronding 14, schaduw; hij
  /// schuift ingedrukt in zijn schaduw), de tekening links in een vak van
  /// 26, Figtree 700 16 en een inkt-pijltje. Minstens 52 hoog.
  Widget _sticker(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: gap),
    child: AppCard(
      radius: AssistjeDesign.buttonRadius,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 28),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              child: Center(
                child: glyph != null
                    ? Glyph(glyph!, size: 26)
                    : AppIcon(icon, size: 21, color: AssistjeDesign.ink),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AssistjeDesign.ink,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              PhosphorIconsBold.caretRight,
              size: 14,
              color: AssistjeDesign.ink,
            ),
          ],
        ),
      ),
    ),
  );
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.overview,
    this.named = false,
    this.onClosePeriod,
  });

  final FinesOverview overview;

  /// Licht: de naam van de periode in de perioderegel (als er geen
  /// periodekiezer boven staat die hem al toont).
  final bool named;

  /// Alleen voor de penningmeester bij een lopende periode.
  final VoidCallback? onClosePeriod;

  FinePeriod get period => overview.period;

  /// Onder de totalen: "Afgesloten" bij een afgesloten periode, anders voor
  /// de penningmeester de knop om af te sluiten.
  Widget? _periodAction(AppLocalizations l10n) {
    const ink = AssistjeDesign.ink;
    if (period.isClosed) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Container(
          key: const ValueKey('fines-period-closed'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: ink,
              width: 1.5,
              strokeAlign: BorderSide.strokeAlignOutside,
            ),
          ),
          child: Text(
            l10n.finesPeriodClosedBadge.toUpperCase(),
            style: DesignType.cond(
              fontSize: 12,
              color: ink,
              height: 1.1,
              letterSpacing: 0.6,
            ),
          ),
        ),
      );
    }
    if (onClosePeriod != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: SecondaryButton(
          key: const ValueKey('fines-close-period'),
          label: l10n.finesClosePeriod,
          icon: const Icon(PhosphorIconsBold.lockSimple, size: 14),
          size: AppButtonSize.sm,
          onPressed: onClosePeriod,
        ),
      );
    }
    return null;
  }

  /// Licht, het bord Boetepot: een witte sticker met bovenin een perzik band
  /// (spaarvarken "In de pot", munten "Nog te innen", bedragen in Archivo
  /// Black, open in donkerrood) en eronder de periode in cond en de totalen.
  Widget _sticker(BuildContext context, AppLocalizations l10n) {
    final t = AssistjeTokens.of(context);
    const ink = AssistjeDesign.ink;
    Widget figure(
      GlyphName glyph,
      String label,
      String value,
      Key key, {
      Color? color,
    }) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Glyph(glyph, size: 30),
        const SizedBox(height: 4),
        Text(
          label.toUpperCase(),
          style: DesignType.cond(
            fontSize: 12,
            color: ink,
            height: 1.2,
            letterSpacing: 12 * 0.06,
          ),
        ),
        const SizedBox(height: 4),
        // Een bedrag breekt nooit af (grote tekst): dan krimpt het.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            key: key,
            maxLines: 1,
            softWrap: false,
            style: DesignType.wide(
              fontSize: 28,
              color: color ?? ink,
              height: 1,
            ),
          ),
        ),
      ],
    );

    final line = [
      l10n.finesPeriodTotal,
      if (named) period.name,
      ?_periodLine(l10n),
    ].join(' · ');

    return AppCard(
      key: const ValueKey('fines-summary'),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            key: const ValueKey('fines-summary-band'),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: const BoxDecoration(
              color: AssistjeDesign.peach,
              border: Border(
                bottom: BorderSide(
                  color: ink,
                  width: AssistjeDesign.stickerBorder,
                ),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: figure(
                    GlyphName.piggy,
                    l10n.finesPotBalance,
                    formatCents(overview.pot.balanceCents),
                    const ValueKey('fines-balance'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: figure(
                    GlyphName.coins,
                    l10n.finesPotOpen,
                    formatCents(overview.pot.openCents),
                    const ValueKey('fines-open'),
                    color: overview.pot.openCents > 0 ? finesOwedInk : null,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.toUpperCase(),
                  key: const ValueKey('fines-period-dates'),
                  style: DesignType.cond(
                    fontSize: 12,
                    color: t.muted,
                    height: 1.2,
                    letterSpacing: 12 * 0.06,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.finesPeriodTotalValue(
                    formatCents(overview.totals.allCents),
                    formatCents(overview.totals.openCents),
                  ),
                  key: const ValueKey('fines-period-totals'),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: t.ink,
                  ),
                ),
                ?_periodAction(l10n),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// `loopt sinds 1 okt 2026` of `1 jul 2026 t/m 30 sep 2026`.
  String? _periodLine(AppLocalizations l10n) {
    final starts = period.startsOn;
    if (starts == null) return null;
    final ends = period.endsOn;
    if (period.isClosed && ends != null) {
      return l10n.finesPeriodRange(finesDate(starts), finesDate(ends));
    }
    return l10n.finesPeriodRunningSince(finesDate(starts));
  }

  /// Een stickerkaart met de pot in een geel vlak (zoals de winnaarskaart
  /// van het rad), de bedragen in Archivo Black, en eronder de periode.
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!AssistjeDesign.of(context).dark) return _sticker(context, l10n);
    final t = AssistjeTokens.of(context);
    const ink = AssistjeDesign.ink;
    Widget figure(String label, String value, Key key, {Color? color}) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              style: DesignType.cond(
                fontSize: 12,
                color: ink,
                height: 1.1,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              key: key,
              style: DesignType.wide(
                fontSize: 26,
                color: color ?? ink,
                height: 1.05,
              ),
            ),
          ],
        );

    return MatchStickerCard(
      key: const ValueKey('fines-summary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            decoration: const BoxDecoration(
              color: AssistjeDesign.sun,
              border: Border(bottom: BorderSide(color: ink, width: 2)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: figure(
                    l10n.finesPotBalance,
                    formatCents(overview.pot.balanceCents),
                    const ValueKey('fines-balance'),
                  ),
                ),
                Expanded(
                  child: figure(
                    l10n.finesPotOpen,
                    formatCents(overview.pot.openCents),
                    const ValueKey('fines-open'),
                    color: overview.pot.openCents > 0
                        ? AssistjeDesign.dangerText
                        : null,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l10n.finesPeriodTotal} · ${overview.period.name}',
                  style: TextStyle(fontSize: 13, color: t.muted),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.finesPeriodTotalValue(
                    formatCents(overview.totals.allCents),
                    formatCents(overview.totals.openCents),
                  ),
                  key: const ValueKey('fines-period-totals'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: t.ink,
                  ),
                ),
                if (_periodLine(l10n) case final line?) ...[
                  const SizedBox(height: 2),
                  Text(
                    line,
                    key: const ValueKey('fines-period-dates'),
                    style: TextStyle(fontSize: 13, color: t.muted),
                  ),
                ],
                ?_periodAction(l10n),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.row, required this.onTap});

  final FineRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final subtitle = [
      l10n.finesCount(row.count),
      if (row.isStaff) l10n.finesStaff,
      if (!row.counting) l10n.finesNotCounting,
    ].join(' · ');

    return AppCard(
      key: ValueKey('fines-row-${row.key}'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          AppAvatar(name: row.name, imageUrl: row.avatarUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.shirtNumber == null
                      ? row.name
                      : '${row.name}  #${row.shirtNumber}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: row.counting ? t.ink : t.muted,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: t.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatCents(row.totalCents),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: t.ink,
                ),
              ),
              if (row.openCents > 0)
                Text(
                  l10n.finesOpenAmount(formatCents(row.openCents)),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: StatusColors.red600,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PotCard extends StatelessWidget {
  const _PotCard({required this.pot, this.onEdit});

  final FinePot pot;

  /// Alleen voor de penningmeester: tik op een handmatige boeking.
  final void Function(PotLine line)? onEdit;

  /// Licht, het bord Boetepot: één sticker, per regel een tekening van 30
  /// (munten, spaarvarken of bier), titel en datum, en het bedrag in Archivo
  /// Black (erin groen, eruit donkerrood); stippellijnen ertussen. Alleen de
  /// penningmeester kan regels openen, dus alleen dan een schaduw.
  Widget _sticker(BuildContext context, AppLocalizations l10n) {
    final t = AssistjeTokens.of(context);
    final onEdit = this.onEdit;
    return AppCard(
      key: const ValueKey('fines-pot'),
      padding: EdgeInsets.zero,
      lifted: onEdit != null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, line) in pot.lines.indexed) ...[
            if (index > 0) const StickerDivider(),
            InkWell(
              key: ValueKey('pot-line-${line.key}'),
              onTap: onEdit != null && line.isEditable
                  ? () => onEdit(line)
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Glyph(
                      _potGlyph(line),
                      key: ValueKey('pot-line-glyph-${line.key}'),
                      size: 30,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            line.description,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: t.ink,
                            ),
                          ),
                          if (_potLineDetail(l10n, line) case final detail?)
                            Text(
                              detail,
                              style: TextStyle(fontSize: 13, color: t.muted),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      formatSignedCents(line.amountCents),
                      key: ValueKey('pot-line-amount-${line.key}'),
                      style: DesignType.wide(
                        fontSize: 16,
                        color: line.amountCents < 0
                            ? finesOwedInk
                            : finesGainInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    if (pot.lines.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          l10n.finesPotEmpty,
          key: const ValueKey('fines-pot-empty'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: t.muted),
        ),
      );
    }
    if (!AssistjeDesign.of(context).dark) return _sticker(context, l10n);
    final onEdit = this.onEdit;
    return AppCard(
      key: const ValueKey('fines-pot'),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          for (final (index, line) in pot.lines.indexed) ...[
            if (index > 0) const StickerDivider(indent: 16, endIndent: 16),
            InkWell(
              key: ValueKey('pot-line-${line.key}'),
              onTap: onEdit != null && line.isEditable
                  ? () => onEdit(line)
                  : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            line.description,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: t.ink,
                            ),
                          ),
                          Text(
                            [
                              if (line.occurredOn case final date?)
                                finesDate(date),
                              if (line.createdBy case final by?)
                                l10n.finesPotBy(by),
                            ].join(' · '),
                            style: TextStyle(fontSize: 12, color: t.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatSignedCents(line.amountCents),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: line.amountCents < 0
                            ? StatusColors.red600
                            : StatusColors.emerald600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// De tekening bij een potregel: betaalde boetes munten, een afrekening het
/// spaarvarken, een uitgave bier; geld dat met de hand in de pot ging munten.
GlyphName _potGlyph(PotLine line) => switch (line.kind) {
  PotLineKind.settlement => GlyphName.piggy,
  PotLineKind.entry when line.amountCents < 0 => GlyphName.beer,
  PotLineKind.fines ||
  PotLineKind.entry ||
  PotLineKind.unknown => GlyphName.coins,
};

/// `9 okt. 2026 · door Coach Ronald`, of `null` als er niets te zeggen is.
String? _potLineDetail(AppLocalizations l10n, PotLine line) {
  final parts = [
    if (line.occurredOn case final date?) finesDate(date),
    if (line.createdBy case final by?) l10n.finesPotBy(by),
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// Het vlak achter de initialen (bord Boetepot): om en om lila en ijsblauw,
/// te beginnen bij de eerste rij (de kleur zegt niets over de persoon).
Color _avatarFill(int index) =>
    index.isEven ? AssistjeDesign.lilac : AssistjeDesign.ice;

/// Een periode als sticker (licht, bord Boetepot): 40 hoog, ronding 12,
/// inkrand, cond 14 in hoofdletters. Gekozen in de clubkleur met schaduw 2,
/// de rest wit zonder schaduw. Het tikvlak is 44 hoog.
class _PeriodChip extends StatelessWidget {
  const _PeriodChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  /// Boven en onder de sticker: samen met de 40 een tikvlak van 44.
  static const double tapInset = 2;

  final String label;
  final bool selected;

  /// `null` terwijl er gewisseld wordt.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    const border = AssistjeDesign.stickerBorder;
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: tapInset),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            constraints: const BoxConstraints(minHeight: 40),
            // `padding: 0 14px` binnen de rand; 20 regel in 40 hoog.
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: (40 - 20 - 2 * border) / 2,
            ),
            decoration: BoxDecoration(
              color: selected ? t.primary : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AssistjeDesign.ink, width: border),
              boxShadow: selected
                  ? AssistjeDesign.of(context).shadow(StickerLift.dot)
                  : null,
            ),
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              style: DesignType.cond(
                fontSize: 14,
                color: selected ? t.primaryContrast : AssistjeDesign.ink,
                height: 20 / 14,
                letterSpacing: 14 * 0.06,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Per persoon (licht, bord Boetepot): één sticker met de rijen onder
/// elkaar, gescheiden door stippellijnen. Jouw rij is een zon-gele sticker
/// in de kaart, zonder stippellijn erboven of eronder.
class _PeopleCard extends StatelessWidget {
  const _PeopleCard({required this.rows, required this.onTap});

  final List<FineRow> rows;
  final ValueChanged<FineRow> onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    key: const ValueKey('fines-people'),
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, row) in rows.indexed) ...[
          if (index > 0 && !row.isMe && !rows[index - 1].isMe)
            const StickerDivider(),
          _PersonRow(
            row: row,
            fill: _avatarFill(index),
            onTap: () => onTap(row),
          ),
        ],
      ],
    ),
  );
}

/// Eén rij in [_PeopleCard]: avatar 40 met inkrand, naam en aantal, rechts
/// het totaal in Archivo Black met een roze "open"-pil eronder. Tik opent de
/// boetes van die persoon.
class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.row,
    required this.fill,
    required this.onTap,
  });

  final FineRow row;
  final Color fill;
  final VoidCallback onTap;

  /// De rij: `padding: 10px 14px`.
  static const double _padH = 14;
  static const double _padV = 10;

  /// Jouw rij: de marge rond de gele sticker (6 opzij, 2 boven en onder).
  static const double _marginH = 6;
  static const double _marginV = 2;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    const ink = AssistjeDesign.ink;
    const border = AssistjeDesign.stickerBorder;
    final subtitle = [
      l10n.finesCount(row.count),
      if (row.isStaff) l10n.finesStaff,
      if (!row.counting) l10n.finesNotCounting,
    ].join(' · ');

    final content = Row(
      children: [
        AppAvatar(
          name: row.name,
          imageUrl: row.avatarUrl,
          ring: ink,
          ringWidth: border,
          background: fill,
          initialsStyle: DesignType.wide(fontSize: 12, color: ink),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                row.shirtNumber == null
                    ? row.name
                    : '${row.name} #${row.shirtNumber}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: row.counting ? t.ink : t.muted,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: t.muted),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              formatCents(row.totalCents),
              key: ValueKey('fines-row-total-${row.key}'),
              style: DesignType.wide(fontSize: 17, color: ink, height: 1.2),
            ),
            if (row.openCents > 0) ...[
              const SizedBox(height: 3),
              FinesPill(
                key: ValueKey('fines-row-open-${row.key}'),
                label: l10n.finesOpenAmount(formatCents(row.openCents)),
              ),
            ],
          ],
        ),
      ],
    );

    if (!row.isMe) {
      return InkWell(
        key: ValueKey('fines-row-${row.key}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: _padH,
            vertical: _padV,
          ),
          child: content,
        ),
      );
    }

    // Jouw rij: een zon-gele sticker (ronding 12, schaduw 2) in de kaart.
    // Marge en binnenruimte samen zijn die van een gewone rij, zodat avatars
    // en bedragen recht onder elkaar staan en de rij even hoog is.
    const radius = BorderRadius.all(Radius.circular(12));
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: _marginH,
        vertical: _marginV,
      ),
      child: DecoratedBox(
        key: const ValueKey('fines-row-mine'),
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: AssistjeDesign.of(context).shadow(StickerLift.dot),
        ),
        child: Material(
          color: AssistjeDesign.sun,
          clipBehavior: Clip.antiAlias,
          shape: const RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: ink, width: border),
          ),
          child: InkWell(
            key: ValueKey('fines-row-${row.key}'),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: _padH - _marginH,
                vertical: _padV - _marginV,
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
