import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/router/app_router.dart';
import '../../../core/shell/app_shell.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/sticker_chevron.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../fines/application/money.dart';
import '../../fines/presentation/widgets/fines_ui.dart';
import '../../settings/presentation/widgets/settings_ui.dart';
import '../application/savings_controller.dart';
import '../data/models/savings_models.dart';
import 'savings_form_screen.dart';
import 'widgets/savings_grid.dart';
import 'widgets/savings_ui.dart';
import 'widgets/settle_sheet.dart';

/// Eén pot (`Pages/Savings/Show` in de PWA): de "bankpas" met voortgang, de
/// gekoppelde activiteit, de matrix (deelnemers × maanden, of bij eenmalig
/// één vakje per persoon), afrekenen en herinneren. Alleen de
/// penningmeester (`can_manage`) tikt vakjes af, bewerkt en archiveert.
///
/// Wordt vanuit de lijst imperatief gepusht (geen eigen route).
class SavingsPotScreen extends ConsumerStatefulWidget {
  const SavingsPotScreen({
    super.key,
    required this.teamId,
    required this.potId,
    this.name,
    this.now,
  });

  final int teamId;
  final int potId;

  /// The pot's name, when known: the title is right while the rest loads.
  final String? name;

  /// Voor tests: "nu" (huidige maand in de matrix).
  final DateTime? now;

  @override
  ConsumerState<SavingsPotScreen> createState() => _SavingsPotScreenState();
}

class _SavingsPotScreenState extends ConsumerState<SavingsPotScreen> {
  SavingsPotRef get _ref => (teamId: widget.teamId, potId: widget.potId);

  SavingsPotController get _controller =>
      ref.read(savingsPotControllerProvider(_ref).notifier);

  Future<void> _refresh() async {
    final error = await _controller.refresh();
    if (error != null && mounted) {
      showSavingsError(
        context,
        AppLocalizations.of(context).savingsPotLoadError,
        error,
      );
    }
  }

  Future<void> _toggle(String key, String ym) async {
    unawaited(Haptics.light());
    final error = await _controller.togglePayment(key, ym);
    if (error != null && mounted) {
      showSavingsError(
        context,
        AppLocalizations.of(context).savingsSaveFailed,
        error,
      );
    }
  }

  Future<void> _refund(SavingsParticipant p) async {
    unawaited(Haptics.light());
    final error = await _controller.setRefunded(p.key, refunded: !p.refunded);
    if (error != null && mounted) {
      showSavingsError(
        context,
        AppLocalizations.of(context).savingsSaveFailed,
        error,
      );
    }
  }

  Future<void> _remind(SavingsPot pot) async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmSavings(
      context,
      title: l10n.savingsRemindConfirmTitle,
      message: pot.withoutAmount
          ? l10n.savingsRemindConfirmChecklist
          : pot.oneOff
          ? l10n.savingsRemindConfirmOneOff
          : l10n.savingsRemindConfirmMonthly,
      confirmLabel: l10n.savingsRemindSend,
    );
    if (!ok || !mounted) return;
    final result = await _controller.remind();
    if (!mounted) return;
    if (result.error != null) {
      showSavingsError(context, l10n.savingsRemindFailed, result.error);
      return;
    }
    final names = result.unreachable;
    final title = result.sent > 0
        ? l10n.savingsRemindSent(result.sent)
        : names == null || names.isNotEmpty
        ? l10n.savingsRemindNobody
        : l10n.savingsRemindSent(0);
    if (names == null || names.isEmpty) {
      showSavingsSuccess(context, title);
      return;
    }
    // Names to act on, so a sheet: it stays until it has been read.
    unawaited(Haptics.success());
    await showAppSheet<void>(
      context: context,
      title: title,
      scrollable: true,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          FinesDaan(
            l10n.savingsRemindUnreachable(names.length, names.join(', ')),
            key: const ValueKey('savings-remind-unreachable'),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            key: const ValueKey('savings-remind-close'),
            label: l10n.close,
            expand: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Future<void> _edit() async {
    unawaited(Haptics.light());
    final l10n = AppLocalizations.of(context);
    final controller = _controller;
    final saved = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => SavingsFormScreen(
          teamId: widget.teamId,
          potId: widget.potId,
          hasPayments:
              ref
                  .read(savingsPotControllerProvider(_ref))
                  .value
                  ?.detail
                  .payments
                  .isNotEmpty ??
              false,
          onSubmit: controller.updatePot,
        ),
      ),
    );
    if ((saved ?? false) && mounted) {
      showSavingsSuccess(context, l10n.savingsUpdated);
    }
  }

  Future<void> _archive(SavingsPotDetail detail) async {
    final pot = detail.pot;
    final l10n = AppLocalizations.of(context);
    final ok = await confirmSavings(
      context,
      title: l10n.savingsArchive,
      message: pot.withoutAmount
          ? l10n.savingsArchiveConfirmChecklist(pot.name)
          : [
              if (detail.savedCents > 0 && !pot.isSettled)
                l10n.savingsArchiveMoneyLeft(formatCents(detail.savedCents)),
              l10n.savingsArchiveConfirm(pot.name),
            ].join(' '),
      confirmLabel: l10n.savingsArchiveAction,
      destructive: true,
    );
    if (!ok || !mounted) return;
    final error = await _controller.archive();
    if (!mounted) return;
    if (error != null) {
      showSavingsError(context, l10n.savingsArchiveFailed, error);
      return;
    }
    showSavingsSuccess(context, l10n.savingsArchived);
    Navigator.of(context).pop();
  }

  Future<void> _settle(SavingsPotDetail detail) async {
    unawaited(Haptics.light());
    final l10n = AppLocalizations.of(context);
    final controller = _controller;
    final done = await showSettleSheet(
      context,
      paidCents: detail.savedCents,
      finesEnabled: detail.finesEnabled,
      withoutAmount: detail.pot.withoutAmount,
      currentCostCents: detail.pot.actualCostCents,
      onSubmit: controller.settle,
    );
    if ((done ?? false) && mounted) {
      showSavingsSuccess(context, l10n.savingsSettled);
    }
  }

  Future<void> _unsettle() async {
    final l10n = AppLocalizations.of(context);
    final ok = await confirmSavings(
      context,
      title: l10n.savingsSettleUndoTitle,
      message: l10n.savingsSettleUndoMessage,
      confirmLabel: l10n.savingsSettleUndo,
      destructive: true,
    );
    if (!ok || !mounted) return;
    final error = await _controller.unsettle();
    if (!mounted) return;
    if (error != null) {
      showSavingsError(context, l10n.savingsSaveFailed, error);
    } else {
      showSavingsSuccess(context, l10n.savingsUnsettled);
    }
  }

  void _openEvent(int eventId) {
    final router = ref.read(routerProvider);
    Navigator.of(context).pop();
    unawaited(router.push('/events/$eventId'));
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);

    final async = ref.watch(savingsPotControllerProvider(_ref));
    final state = async.value;
    final detail = state?.detail;

    // 18 opzij, zoals de borden.
    final side = savingsSide(context);

    final Widget body;
    if (state != null && detail != null) {
      body = Reveal(
        child: AppRefresh(
          key: const ValueKey('savings-pot'),
          onRefresh: _refresh,
          padding: EdgeInsets.fromLTRB(side, 8, side, 32),
          slivers: [SliverList.list(children: _content(state))],
        ),
      );
    } else if (async.hasError) {
      body = ListView(
        padding: EdgeInsets.all(side),
        children: [
          EmptyState(
            presenter: Presenter.daanTreasurer,
            key: const ValueKey('savings-pot-error'),
            icon: PhosphorIconsDuotone.warningCircle,
            title: l10n.savingsPotLoadError,
            description: savingsLoadErrorText(l10n, async.error),
            action: PrimaryButton(
              key: const ValueKey('savings-pot-retry'),
              label: l10n.retry,
              onPressed: _refresh,
            ),
          ),
        ],
      );
    } else {
      body = Padding(
        padding: EdgeInsets.all(side),
        child: const Column(
          key: ValueKey('savings-pot-loading'),
          children: [
            Skeleton(height: 168, radius: AssistjeTokens.radius2xl),
            SizedBox(height: 12),
            SkeletonList(count: 4),
          ],
        ),
      );
    }

    final canManage = detail?.canManage ?? false;
    // De kop van het bord Boetepot (terug, titel, acties als stickerknoppen),
    // doorzichtig zodat de grond doorloopt.
    return PhoneWidth(
      child: Scaffold(
        key: const ValueKey('savings-pot-screen'),
        appBar: SavingsBoardBar(
          title: detail?.pot.name ?? widget.name ?? l10n.navSavings,
          titleKey: const ValueKey('savings-pot-title'),
          actions: [
            if (canManage && detail != null) ...[
              StickerIconButton(
                key: const ValueKey('savings-edit'),
                label: l10n.savingsEdit,
                onTap: _edit,
                icon: PhosphorIcon(
                  PhosphorIconsBold.pencilSimple,
                  size: 20,
                  color: t.ink,
                ),
              ),
              StickerIconButton(
                key: const ValueKey('savings-archive'),
                label: l10n.savingsArchive,
                onTap: () => _archive(detail),
                icon: PhosphorIcon(
                  PhosphorIconsBold.archive,
                  size: 20,
                  color: t.ink,
                ),
              ),
            ],
          ],
        ),
        body: SafeArea(top: false, child: body),
      ),
    );
  }

  List<Widget> _content(SavingsPotState state) {
    return _board(state);
  }

  /// Dezelfde blokken als stickers. Wat je aantikt (activiteit, vakjes,
  /// knoppen) heeft een schaduw; wat informeert (pas, raster, afgelast,
  /// afrekenen) een inkrand zonder schaduw. Geen deelnemers: Daan zegt het (de
  /// enige Daan op het scherm).
  List<Widget> _board(SavingsPotState state) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final gap = savingsGap(context);
    final detail = state.detail;
    final pot = detail.pot;
    final cancelled = pot.isCancelled;
    final event = pot.event;
    final refunds = detail.refunds;
    final mine = detail.myOpenMonths(ymOf(widget.now ?? DateTime.now()));
    const ink = AssistjeDesign.ink;

    return [
      _BankCard(detail: detail),
      if (event != null) ...[
        SizedBox(height: gap),
        AppCard(
          key: const ValueKey('savings-event'),
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          onTap: () => _openEvent(event.id),
          child: Row(
            children: [
              const Glyph(GlyphName.agenda, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  event.title,
                  maxLines: fitLines(context, 2),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    color: t.ink,
                  ),
                ),
              ),
              if (event.startsAt case final startsAt?) ...[
                const SizedBox(width: 8),
                SettingsTag(savingsDateLabel(startsAt)),
              ],
              const SizedBox(width: 8),
              StickerChevron(color: t.ink),
            ],
          ),
        ),
      ],
      if (cancelled && refunds.isNotEmpty) ...[
        SizedBox(height: gap),
        AppCard(
          key: const ValueKey('savings-cancelled'),
          tint: AssistjeDesign.chosenAbsent,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.savingsCancelledTitle,
                style: DesignType.wide(
                  fontSize: 15,
                  color: finesOwedInk,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                detail.refundsOpen > 0
                    ? l10n.savingsCancelledRefundsOpen(
                        '${detail.refundsOpen}',
                        '${refunds.length}',
                      )
                    : l10n.savingsCancelledAllRefunded,
                style: const TextStyle(fontSize: 14, height: 1.35, color: ink),
              ),
            ],
          ),
        ),
      ],
      if (mine != null) ...[
        SizedBox(height: gap),
        AppCard(
          key: const ValueKey('savings-mine'),
          // Your own row has the same yellow in the fines pot.
          tint: AssistjeDesign.sun,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Text(
            mine == 0
                ? l10n.savingsMineDone
                : pot.withoutAmount
                ? l10n.savingsMineUnchecked
                : pot.oneOff
                ? l10n.savingsMineOpen(formatCents(pot.amountCents))
                : l10n.savingsMineOpenMonths(
                    formatCents(mine * pot.amountCents),
                  ),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
        ),
      ],
      SizedBox(height: gap),
      if (detail.members.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: DaanBubble(
            presenter: Presenter.daanTreasurer,
            key: const ValueKey('savings-no-participants'),
            text: pot.scope == SavingsScope.event
                ? (cancelled
                      ? l10n.savingsNoParticipantsEventCancelled
                      : l10n.savingsNoParticipantsEvent)
                : (detail.canManage
                      ? l10n.savingsNoParticipantsManage
                      : l10n.savingsNoParticipants),
          ),
        )
      else if (pot.oneOff)
        SavingsOneOffList(
          detail: detail,
          pending: state.pending,
          onToggle: _toggle,
          onRefund: _refund,
        )
      else
        SavingsGrid(
          detail: detail,
          pending: state.pending,
          currentYm: ymOf(widget.now ?? DateTime.now()),
          onToggle: _toggle,
        ),
      if (detail.formers.isNotEmpty) ...[
        FinesSectionTitle(
          detail.formers.every((p) => p.former)
              ? l10n.savingsFormerTitle
              : l10n.savingsOutTitle,
          board: true,
        ),
        SavingsFormerList(
          detail: detail,
          pending: state.pending,
          onRefund: _refund,
        ),
      ],
      if (detail.showsSettle) ...[
        SizedBox(height: gap),
        _SettleSection(
          detail: detail,
          onSettle: () => _settle(detail),
          onUndo: _unsettle,
        ),
      ],
      if (detail.canRemind) ...[
        SizedBox(height: gap),
        Text(
          pot.withoutAmount
              ? l10n.savingsTapHintChecklist
              : l10n.savingsTapHint(formatCents(pot.amountCents)),
          key: const ValueKey('savings-tap-hint'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, height: 1.35, color: t.muted),
        ),
        const SizedBox(height: 10),
        // De hoofdactie in de clubkleur, 52 hoog zoals Opslaan op de borden.
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: PrimaryButton(
            key: const ValueKey('savings-remind'),
            label: l10n.savingsRemind,
            expand: true,
            icon: const Icon(PhosphorIconsFill.paperPlaneTilt, size: 18),
            onPressed: () => _remind(pot),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          pot.withoutAmount
              ? l10n.savingsRemindHintChecklist
              : pot.oneOff
              ? l10n.savingsRemindHintOneOff
              : l10n.savingsRemindHintMonthly,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, height: 1.35, color: t.muted),
        ),
      ],
    ];
  }
}

/// De voortgang als bankpas in de clubkleur, met een ring.
class _BankCard extends StatelessWidget {
  const _BankCard({required this.detail});

  final SavingsPotDetail detail;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final pot = detail.pot;

    final saved = detail.savedCents;
    final whole = formatCents(
      saved - saved % 100,
    ).replaceAll('€', '').replaceAll(RegExp(r',\d\d$'), '').trim();
    final frac = (saved % 100).toString().padLeft(2, '0');
    final amount = formatCents(pot.amountCents);

    final periods = detail.periods;
    final event = pot.event;

    // Een afvinklijst telt vinkjes in plaats van geld.
    final noMoney = pot.withoutAmount;
    final checked = pot.oneOff
        ? detail.countingPaid
        : detail.memberPayments.length;
    final cells = pot.oneOff ? detail.counting.length : detail.cellsTotal;

    final String line;
    if (noMoney) {
      line = l10n.savingsCardChecked;
    } else if (pot.oneOff) {
      final n = detail.counting.length;
      line = [
        l10n.savingsCardPerPerson(amount),
        if (n > 0) l10n.savingsCardPaidOf('${detail.countingPaid}', '$n'),
      ].join(' · ');
    } else {
      line = [
        l10n.savingsCardPerMonth(amount),
        if (detail.cellsTotal > 0)
          l10n.savingsCardPaidOf(
            '${detail.memberPayments.length}',
            '${detail.cellsTotal}',
          ),
      ].join(' · ');
    }

    // Geen bankpas in de clubkleur (die is voor de hoofdactie), maar een witte
    // kaart die informeert.
    final startsAt = event?.startsAt;
    final String? whenLabel;
    final String? whenValue;
    if (pot.oneOff) {
      whenLabel = event != null
          ? l10n.savingsCardActivity
          : l10n.savingsCardMonth;
      whenValue = event != null
          ? [
              if (startsAt != null) savingsDateLabel(startsAt),
              if (event.cancelled) l10n.savingsCancelledSuffix,
            ].join(' · ')
          : (periods.isEmpty ? '' : savingsMonthLabel(periods.first));
    } else if (periods.isNotEmpty) {
      whenLabel = l10n.savingsCardDuration;
      whenValue =
          '${savingsMonthLabel(periods.first)} – '
          '${savingsMonthLabel(periods.last)}';
    } else {
      whenLabel = null;
      whenValue = null;
    }
    return _BoardBankCard(
      detail: detail,
      checked: checked,
      cells: cells,
      whole: whole,
      frac: frac,
      line: line,
      whenLabel: whenLabel,
      whenValue: whenValue,
    );
  }
}

/// De pas: een witte kaart met inkrand zonder schaduw (hij informeert). Het
/// bedrag in Archivo Black (krimpt, breekt nooit); het percentage als het ene
/// scheve ding van het scherm (gras, -2 graden); onder een stippellijn de
/// looptijd en het doel in smalle hoofdletters.
class _BoardBankCard extends StatelessWidget {
  const _BoardBankCard({
    required this.detail,
    required this.checked,
    required this.cells,
    required this.whole,
    required this.frac,
    required this.line,
    required this.whenLabel,
    required this.whenValue,
  });

  final SavingsPotDetail detail;
  final int checked;
  final int cells;
  final String whole;
  final String frac;
  final String line;
  final String? whenLabel;
  final String? whenValue;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    final pot = detail.pot;
    final noMoney = pot.withoutAmount;
    final ring = detail.ringPercent;
    final target = noMoney ? 0 : detail.targetCents;
    final big = DesignType.wide(fontSize: 38, color: t.ink, height: 1);
    final small = DesignType.wide(fontSize: 18, color: t.ink, height: 1);

    final amount = noMoney
        ? Semantics(
            label: l10n.savingsCardCheckedOf('$checked', '$cells'),
            excludeSemantics: true,
            child: Text.rich(
              key: const ValueKey('savings-card-saved'),
              TextSpan(
                children: [
                  TextSpan(text: '$checked', style: big),
                  TextSpan(
                    text: ' ${l10n.savingsCardOf('$cells')}',
                    style: small,
                  ),
                ],
              ),
              maxLines: 1,
              softWrap: false,
            ),
          )
        : Semantics(
            label: formatCents(detail.savedCents),
            excludeSemantics: true,
            child: Text.rich(
              key: const ValueKey('savings-card-saved'),
              TextSpan(
                children: [
                  TextSpan(text: '€ ', style: small),
                  TextSpan(text: whole, style: big),
                  TextSpan(text: ',$frac', style: small),
                ],
              ),
              maxLines: 1,
              softWrap: false,
            ),
          );

    Widget fact(String label, String value, Key key, {bool end = false}) =>
        Column(
          crossAxisAlignment: end
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), style: savingsCaptionStyle(context)),
            const SizedBox(height: 2),
            Text(
              value,
              key: key,
              textAlign: end ? TextAlign.end : TextAlign.start,
              style: TextStyle(
                fontSize: 15,
                height: 1.25,
                fontWeight: FontWeight.w700,
                color: t.ink,
                fontFeatures: [const FontFeature.tabularFigures()],
              ),
            ),
          ],
        );

    final when = whenValue;
    return AppCard(
      key: const ValueKey('savings-card'),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!noMoney) ...[
                        Text(
                          l10n.savingsListSaved.toUpperCase(),
                          style: savingsCaptionStyle(context),
                        ),
                        const SizedBox(height: 6),
                      ],
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: amount,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        line,
                        key: const ValueKey('savings-card-line'),
                        maxLines: fitLines(context, 2),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          color: t.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (ring != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 12, top: 2),
                    child: _RingTile(
                      percent: ring,
                      caption: noMoney
                          ? l10n.savingsRingChecked
                          : pot.goalCents != null
                          ? l10n.savingsRingGoal
                          : l10n.savingsRingPaid,
                    ),
                  ),
              ],
            ),
          ),
          if ((whenLabel != null && when != null) || target > 0) ...[
            const StickerDivider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: whenLabel != null && when != null
                        ? fact(
                            whenLabel!,
                            when,
                            const ValueKey('savings-card-when'),
                          )
                        : const SizedBox.shrink(),
                  ),
                  if (target > 0) ...[
                    const SizedBox(width: 12),
                    fact(
                      pot.goalCents != null
                          ? l10n.savingsCardGoal
                          : l10n.savingsCardFull,
                      formatCents(target),
                      const ValueKey('savings-card-target'),
                      end: true,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Het percentage als scheef grastegeltje: het ene scheve ding van het
/// potscherm. Groeit niet mee voorbij 1,6x, zodat hij naast het bedrag blijft
/// passen.
class _RingTile extends StatelessWidget {
  const _RingTile({required this.percent, required this.caption});

  final int percent;
  final String caption;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.6,
    child: Transform.rotate(
      angle: -2 * math.pi / 180,
      child: Container(
        key: const ValueKey('savings-ring-tile'),
        constraints: const BoxConstraints(minWidth: 76),
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(
          color: AssistjeDesign.grass,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$percent%',
              key: const ValueKey('savings-ring'),
              style: DesignType.wide(
                fontSize: 22,
                color: AssistjeDesign.ink,
                height: 1.1,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
            const SizedBox(height: 2),
            Text(
              caption.toUpperCase(),
              style: DesignType.cond(
                fontSize: 11,
                color: AssistjeDesign.ink,
                height: 1.1,
                letterSpacing: 11 * 0.06,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Afrekenen na afloop: de werkelijke kosten, het verschil naar de teampot.
class _SettleSection extends StatelessWidget {
  const _SettleSection({
    required this.detail,
    required this.onSettle,
    required this.onUndo,
  });

  final SavingsPotDetail detail;
  final VoidCallback onSettle;
  final VoidCallback onUndo;

  /// Een kaart die informeert (inkrand, geen schaduw) met de bon als perzik
  /// stickertje (geld), het tekort in schuldinkt en het overschot in winstinkt
  /// (nooit rood). De knoppen hebben een schaduw; bij grote tekst staan ze
  /// onder elkaar.
  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    const ink = AssistjeDesign.ink;
    final pot = detail.pot;
    final diff = detail.settleDiffCents;
    final fines = detail.finesEnabled;
    final body = TextStyle(fontSize: 13, height: 1.35, color: t.muted);

    final Widget summary;
    if (diff != null) {
      summary = Text.rich(
        key: const ValueKey('savings-settle-summary'),
        TextSpan(
          children: [
            TextSpan(
              text:
                  '${l10n.savingsSettleCost(formatCents(pot.actualCostCents ?? 0))} · ',
            ),
            TextSpan(
              text: diff < 0
                  ? l10n.savingsSettleShortage(formatCents(diff.abs()))
                  : l10n.savingsSettleSurplus(formatCents(diff)),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: diff < 0
                    ? AssistjeDesign.of(context).owed
                    : AssistjeDesign.of(context).gain,
              ),
            ),
            if (fines)
              TextSpan(
                text:
                    ' ${diff < 0 ? l10n.savingsSettleFromPot : l10n.savingsSettleToPot}',
              ),
          ],
        ),
        style: body,
      );
    } else {
      summary = Text(
        pot.isCancelled
            ? (fines
                  ? l10n.savingsSettleCancelledFines
                  : l10n.savingsSettleCancelledNoFines)
            : (fines
                  ? l10n.savingsSettleHintFines
                  : l10n.savingsSettleHintNoFines),
        key: const ValueKey('savings-settle-summary'),
        style: body,
      );
    }

    final open = SecondaryButton(
      key: const ValueKey('savings-settle-open'),
      label: pot.isSettled ? l10n.savingsSettleChange : l10n.savingsSettleEnter,
      expand: true,
      onPressed: onSettle,
    );
    final undo = SecondaryButton(
      key: const ValueKey('savings-settle-undo'),
      label: l10n.savingsSettleUndo,
      expand: true,
      onPressed: onUndo,
    );

    return AppCard(
      key: const ValueKey('savings-settle'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                key: const ValueKey('savings-settle-icon'),
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AssistjeDesign.peach,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: ink,
                    width: AssistjeDesign.stickerBorder,
                  ),
                ),
                child: const Icon(
                  PhosphorIconsBold.receipt,
                  size: 18,
                  color: ink,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.savingsSettleTitle,
                      style: DesignType.wide(
                        fontSize: 15,
                        color: t.ink,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    summary,
                  ],
                ),
              ),
            ],
          ),
          if (detail.canManage) ...[
            const SizedBox(height: 12),
            // Below each other: side by side the labels do not fit a phone.
            open,
            if (pot.isSettled) ...[const SizedBox(height: 10), undo],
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
