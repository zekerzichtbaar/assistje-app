import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../application/fines_controller.dart';
import '../../application/money.dart';
import '../../data/models/fines_models.dart';
import 'fine_edit_sheet.dart';
import 'fine_form_sheet.dart';
import 'fines_ui.dart';

/// De query voor het detail van [row] in de getoonde periode.
PersonFinesQuery personQueryFor(int teamId, FineRow row, int periodId) => (
  teamId: teamId,
  id: row.playerId ?? row.userId ?? 0,
  staff: row.playerId == null,
  periodId: periodId,
);

/// Het boetedetail van één persoon als sheet.
Future<void> showPersonFinesSheet(
  BuildContext context, {
  required int teamId,
  required FineRow row,
  required FinesOverview overview,
}) => showAppSheet<void>(
  context: context,
  title: row.name,
  scrollable: true,
  builder: (context) =>
      PersonFinesView(teamId: teamId, row: row, overview: overview),
);

/// Totalen en de boetes van één speler of staflid. De penningmeester kan
/// een boete bewerken of verwijderen, en deze persoon een boete geven.
class PersonFinesView extends ConsumerStatefulWidget {
  const PersonFinesView({
    super.key,
    required this.teamId,
    required this.row,
    required this.overview,
  });

  final int teamId;
  final FineRow row;
  final FinesOverview overview;

  @override
  ConsumerState<PersonFinesView> createState() => _PersonFinesViewState();
}

class _PersonFinesViewState extends ConsumerState<PersonFinesView> {
  FineRow get row => widget.row;
  FinesOverview get overview => widget.overview;

  /// The period on show: first the one of the screen, then whichever other
  /// period with something open was tapped.
  late int _periodId = overview.period.id;

  PersonFinesQuery get _query => personQueryFor(widget.teamId, row, _periodId);

  FinesController get _controller =>
      ref.read(finesControllerProvider(widget.teamId).notifier);

  /// The last data on show, so switching period does not flash a skeleton.
  PersonFines? _shown;

  Future<void> _edit(Fine fine) async {
    final l10n = AppLocalizations.of(context);
    var deleted = false;
    final done = await showFineEditSheet(
      context,
      fine: fine,
      personName: row.name,
      onSave: (edit) => _controller.updateFine(
        fine.id,
        amountCents: edit.amountCents,
        description: edit.description,
        clearDescription: edit.description == null,
        status: edit.status,
      ),
      onDelete: () async {
        final error = await _controller.deleteFine(fine.id);
        deleted = error == null;
        return error;
      },
    );
    if ((done ?? false) && mounted) {
      showFinesSuccess(context, deleted ? l10n.finesDeleted : l10n.finesSaved);
    }
  }

  Future<void> _give() async {
    var count = 0;
    FineDraft? given;
    final done = await showFineFormSheet(
      context,
      people: overview.countingRows,
      types: overview.activeFineTypes,
      preselectedKey: row.key,
      onSubmit: (draft) async {
        given = draft;
        final result = await _controller.recordFines(
          targets: draft.targets,
          typeId: draft.typeId,
          amountCents: draft.amountCents,
          description: draft.description,
          onceKey: draft.onceKey,
        );
        count = result.count;
        return result.error;
      },
    );
    if ((done ?? false) && mounted) {
      showFineGivenNote(context, overview, given, count);
    } else if (given != null && mounted) {
      // It failed on screen, but may have been stored: show how it is.
      ref.invalidate(personFinesProvider);
      unawaited(_controller.refresh());
    }
  }

  bool _paying = false;

  /// Everything open in the period on show, after asking. [open] is what the
  /// question was about: a fine added since then stays open.
  Future<void> _payAll(PersonFines data, List<Fine> open) async {
    final l10n = AppLocalizations.of(context);
    final amount = formatCents(
      open.fold(0, (sum, fine) => sum + fine.amountCents),
    );
    final ok = await confirmFinesAction(
      context,
      message: l10n.finesPayAllConfirm(
        open.length,
        row.name,
        data.period.name,
        amount,
      ),
      confirmLabel: l10n.finesPayAll,
    );
    if (!ok || !mounted) return;
    setState(() => _paying = true);
    final error = await _controller.payFines(open);
    if (!mounted) return;
    setState(() => _paying = false);
    if (error == null) {
      showFinesSuccess(context, l10n.finesPayAllDone(amount));
    } else {
      showFinesError(context, l10n.finesSaveFailed, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final async = ref.watch(personFinesProvider(_query));
    final fresh = async.value;
    if (fresh != null) _shown = fresh;
    final data = fresh ?? (async.hasError ? null : _shown);

    if (data == null) {
      if (async.hasError) {
        return EmptyState(
          presenter: Presenter.daanTreasurer,
          key: const ValueKey('person-fines-error'),
          icon: PhosphorIconsDuotone.warningCircle,
          title: l10n.finesPersonLoadError,
          description: finesErrorText(l10n, async.error),
          action: PrimaryButton(
            key: const ValueKey('person-fines-retry'),
            label: l10n.retry,
            onPressed: () => ref.invalidate(personFinesProvider(_query)),
          ),
        );
      }
      return const Padding(
        padding: EdgeInsets.only(bottom: 16),
        child: SkeletonList(count: 3),
      );
    }

    final canManage = data.canManage;
    final canGive =
        canManage &&
        row.counting &&
        overview.countingRows.any((r) => r.key == row.key);

    final open = [
      for (final fine in data.fines)
        if (fine.status == FineStatus.open) fine,
    ];

    final others = [
      for (final period in data.openPeriods)
        if (period.id != data.period.id) period,
    ];

    void Function()? editFor(Fine fine) =>
        canManage ? () => unawaited(_edit(fine)) : null;

    return Reveal(
      child: Column(
        key: const ValueKey('person-fines-sheet'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LateProgress(active: fresh == null),
          _BoardHeader(data: data),
          if (others.isNotEmpty) ...[
            const SizedBox(height: 14),
            FinesFieldLabel(l10n.finesAlsoOpenIn),
            const SizedBox(height: 6),
            Wrap(
              key: const ValueKey('person-fines-others'),
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final period in others)
                  StickerChoicePill(
                    key: ValueKey('person-fines-period-${period.id}'),
                    label:
                        '${period.name} · ${formatCents(period.openCents ?? 0)}',
                    selected: false,
                    onTap: () {
                      unawaited(Haptics.selection());
                      setState(() => _periodId = period.id);
                    },
                  ),
              ],
            ),
          ],
          if (canGive) ...[
            const SizedBox(height: 14),
            PrimaryButton(
              key: const ValueKey('person-fines-give'),
              label: l10n.finesGiveFine,
              expand: true,
              onPressed: () => unawaited(_give()),
            ),
          ],
          if (data.canPayAll && open.isNotEmpty) ...[
            const SizedBox(height: 10),
            SecondaryButton(
              key: const ValueKey('person-fines-pay-all'),
              label: l10n.finesPayAll,
              expand: true,
              loading: _paying,
              // Not while the next period is still loading.
              onPressed: _paying || fresh == null
                  ? null
                  : () => unawaited(_payAll(data, open)),
            ),
          ],
          const SizedBox(height: 14),
          if (data.fines.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: FinesDaan(
                l10n.finesPersonEmpty,
                key: const ValueKey('person-fines-empty'),
              ),
            )
          else
            AppCard(
              key: const ValueKey('person-fines-list'),
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, fine) in data.fines.indexed) ...[
                    if (index > 0) const StickerDivider(),
                    _BoardFineRow(fine: fine, onTap: editFor(fine)),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

/// De kop (de taal van "Per persoon" op het bord Boetepot): avatar 48 met
/// inkrand op lila, de periode cond 12, het totaal in Archivo Black (krimpt in
/// plaats van af te breken) en de roze pil "€ 2,50 OPEN".
class _BoardHeader extends StatelessWidget {
  const _BoardHeader({required this.data});

  final PersonFines data;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return Row(
      children: [
        AppAvatar(
          name: data.person.name,
          imageUrl: data.person.avatarUrl,
          size: 48,
          background: AssistjeDesign.lilac,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.period.name.toUpperCase(),
                maxLines: fitLines(context),
                overflow: TextOverflow.ellipsis,
                style: DesignType.cond(
                  fontSize: 12,
                  color: t.muted,
                  height: 1.2,
                  letterSpacing: 12 * 0.06,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatCents(data.totals.allCents),
                  key: const ValueKey('person-fines-total'),
                  maxLines: 1,
                  style: DesignType.wide(
                    fontSize: 26,
                    color: t.ink,
                    height: 1.15,
                  ),
                ),
              ),
              if (data.totals.openCents > 0) ...[
                const SizedBox(height: 4),
                SettingsTag(
                  l10n.finesOpenAmount(formatCents(data.totals.openCents)),
                  key: const ValueKey('person-fines-open'),
                  fill: AssistjeDesign.chosenAbsent,
                  ink: finesOwedInk,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Eén boete in de lijst: soort 700 15, omschrijving en wanneer/door wie 13,
/// rechts het bedrag in Archivo Black met de statuspil eronder. Met [onTap]
/// (penningmeester) tikbaar.
class _BoardFineRow extends StatelessWidget {
  const _BoardFineRow({required this.fine, this.onTap});

  final Fine fine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final meta = _fineMeta(fine);
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fine.typeLabel,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: t.ink,
                  ),
                ),
                if (fine.description case final description?
                    when description.isNotEmpty)
                  Text(
                    description,
                    style: TextStyle(fontSize: 13, color: t.inkSoft),
                  ),
                if (meta.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      meta,
                      style: TextStyle(fontSize: 13, color: t.muted),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatCents(fine.amountCents),
                maxLines: 1,
                softWrap: false,
                style: DesignType.wide(fontSize: 16, color: t.ink, height: 1.2),
              ),
              const SizedBox(height: 4),
              FineStatusBadge(status: fine.status),
            ],
          ),
        ],
      ),
    );
    final key = ValueKey('fine-${fine.id}');
    if (onTap == null) return KeyedSubtree(key: key, child: content);
    return TapInk(key: key, onTap: onTap, child: content);
  }
}

/// `Training · 9 okt 2026 · Coach Ronald`: waar, wanneer en door wie.
String _fineMeta(Fine fine) => [
  // An automatic fine already names the match in its description.
  if (!(fine.description ?? '').contains(fine.event?.title ?? ''))
    fine.event!.title,
  if (fine.event?.startsAt ?? fine.createdAt case final date?) finesDate(date),
  if (fine.createdBy != null) fine.createdBy!,
].join(' · ');
