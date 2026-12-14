import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../fines/application/money.dart';
import '../../../fines/presentation/widgets/fines_ui.dart';
import '../../data/models/savings_models.dart';
import 'savings_ui.dart';

const double _nameWidth = 150;
const double _cellWidth = 52;
const double _totalWidth = 92;
const double _rowHeight = 44;
const double _headerHeight = 36;

/// Eén vakje: groen met vinkje als betaald, anders leeg. Alleen tikbaar
/// voor de penningmeester; tijdens een verzoek een spinnertje.
///
/// Licht: een stickertje met inkrand: betaald gras met een inkt-vinkje, open
/// wit, of roze als het al betaald had moeten zijn ([owed]; nooit rood).
/// Tikbaar ligt het op de grond (schaduw 2) en schuift het ingedrukt in zijn
/// schaduw; alleen-lezen is het plat. Het tikvlak is minstens 44.
class SavingsCell extends StatelessWidget {
  const SavingsCell({
    super.key,
    required this.paid,
    required this.pending,
    required this.semanticLabel,
    this.onTap,
    this.size = 30,
    this.owed = false,
  });

  final bool paid;
  final bool pending;
  final String semanticLabel;
  final VoidCallback? onTap;
  final double size;

  /// Open en al verschuldigd (licht: roze in plaats van wit).
  final bool owed;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    if (!design.dark) {
      final hit = math.max(44.0, size + 12);
      return Semantics(
        container: true,
        button: onTap != null,
        checked: paid,
        label: semanticLabel,
        onTap: pending ? null : onTap,
        excludeSemantics: true,
        child: SizedBox(
          width: hit,
          height: hit,
          child: _StickerCell(
            paid: paid,
            pending: pending,
            owed: owed,
            size: size,
            onTap: pending ? null : onTap,
          ),
        ),
      );
    }
    final fill = paid ? StatusColors.emerald500 : t.sunken;
    const mark = Colors.white;
    return Semantics(
      container: true,
      button: onTap != null,
      checked: paid,
      label: semanticLabel,
      onTap: pending ? null : onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: pending ? null : onTap,
        child: SizedBox(
          width: size + 12,
          height: size + 12,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(size * 0.3),
              ),
              child: pending
                  ? Padding(
                      padding: EdgeInsets.all(size * 0.25),
                      child: AppSpinner(
                        size: size * 0.5,
                        color: paid ? mark : t.muted,
                      ),
                    )
                  : paid
                  ? Icon(
                      PhosphorIconsBold.check,
                      size: size * 0.55,
                      color: mark,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Het vakje als sticker (licht), met het indrukken.
class _StickerCell extends StatefulWidget {
  const _StickerCell({
    required this.paid,
    required this.pending,
    required this.owed,
    required this.size,
    required this.onTap,
  });

  final bool paid;
  final bool pending;
  final bool owed;
  final double size;
  final VoidCallback? onTap;

  @override
  State<_StickerCell> createState() => _StickerCellState();
}

class _StickerCellState extends State<_StickerCell> {
  bool _pressed = false;

  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  void didUpdateWidget(_StickerCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onTap == null) _pressed = false;
  }

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);
    final size = widget.size;
    final tappable = widget.onTap != null;
    final pressed = _pressed && tappable;
    final offset = design.pressedOffset(StickerLift.dot);
    const ink = AssistjeDesign.ink;
    final fill = widget.paid
        ? AssistjeDesign.grass
        : (widget.owed ? AssistjeDesign.chosenAbsent : Colors.white);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: tappable ? (_) => _press(true) : null,
      onTapUp: tappable ? (_) => _press(false) : null,
      onTapCancel: tappable ? () => _press(false) : null,
      child: Center(
        child: AnimatedContainer(
          key: const ValueKey('savings-cell-face'),
          duration: Duration(milliseconds: pressed ? 90 : 150),
          curve: Curves.easeOut,
          width: size,
          height: size,
          transform: pressed
              ? Matrix4.translationValues(offset.dx, offset.dy, 0)
              : Matrix4.identity(),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(size * 0.3),
            border: Border.all(color: ink, width: AssistjeDesign.stickerBorder),
            boxShadow: tappable && !pressed
                ? design.shadow(StickerLift.dot)
                : const [],
          ),
          child: widget.pending
              ? Padding(
                  padding: EdgeInsets.all(size * 0.25),
                  child: AppSpinner(size: size * 0.5, color: ink),
                )
              : widget.paid
              ? Icon(PhosphorIconsBold.check, size: size * 0.55, color: ink)
              : null,
        ),
      ),
    );
  }
}

/// Voorleestekst van een vakje: "betaald" bij geld, "afgevinkt" bij een
/// afvinklijst ([withoutAmount]).
String savingsCellLabel(
  AppLocalizations l10n, {
  required String name,
  required String month,
  required bool paid,
  required bool withoutAmount,
}) {
  if (withoutAmount) {
    return paid
        ? l10n.savingsCellChecked(name, month)
        : l10n.savingsCellUnchecked(name, month);
  }
  return paid
      ? l10n.savingsCellPaid(name, month)
      : l10n.savingsCellUnpaid(name, month);
}

/// Naam met rugnummer en label ("staf", "toeschouwer"). In de smalle
/// naamkolom van de matrix ([narrow]) vervalt "toeschouwer": dat duwt anders de
/// naam zelf weg.
class _ParticipantName extends StatelessWidget {
  const _ParticipantName({required this.participant, this.narrow = false});

  final SavingsParticipant participant;
  final bool narrow;

  bool get _showsKind =>
      !narrow || participant.kind != SavingsParticipantKind.spectator;

  /// Licht: het rugnummer smal in `muted`, de naam 700 15 in inkt en "staf"
  /// als labeltje.
  Widget _board(AssistjeTokens t) {
    final p = participant;
    return Row(
      children: [
        if (p.shirtNumber != null) ...[
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 20),
            child: Text(
              '${p.shirtNumber}',
              textAlign: TextAlign.right,
              style: DesignType.cond(fontSize: 13, color: t.muted, height: 1.2),
            ),
          ),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            p.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15,
              height: 1.25,
              fontWeight: FontWeight.w700,
              color: AssistjeDesign.ink,
            ),
          ),
        ),
        if (_showsKind)
          SavingsKindBadge(kind: p.kind, raised: t.raised, color: t.muted),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    if (!AssistjeDesign.of(context).dark) return _board(t);
    final p = participant;
    return Row(
      children: [
        if (p.shirtNumber != null)
          SizedBox(
            width: 20,
            child: Text(
              '${p.shirtNumber}',
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 12, color: t.muted),
            ),
          ),
        if (p.shirtNumber != null) const SizedBox(width: 6),
        Flexible(
          child: Text(
            p.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: t.ink,
            ),
          ),
        ),
        if (_showsKind)
          SavingsKindBadge(kind: p.kind, raised: t.raised, color: t.muted),
      ],
    );
  }
}

/// De maandmatrix: deelnemers (vaste kolom) × maanden (horizontaal scrollend)
/// + totaal per rij, met maandtotalen eronder. Scrolt bij openen naar de
/// huidige maand.
class SavingsGrid extends StatefulWidget {
  const SavingsGrid({
    super.key,
    required this.detail,
    required this.pending,
    required this.currentYm,
    required this.onToggle,
  });

  final SavingsPotDetail detail;
  final Set<String> pending;
  final String currentYm;
  final void Function(String key, String ym) onToggle;

  @override
  State<SavingsGrid> createState() => _SavingsGridState();
}

class _SavingsGridState extends State<SavingsGrid> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final index = widget.detail.periods.indexOf(widget.currentYm);
      if (index <= 0 || !_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      final offset = index * _cellWidth;
      _scroll.jumpTo(offset > max ? max : offset);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Licht: een kaart die informeert (inkrand, geen schaduw); de vakjes zelf
  /// zijn de stickers. Koppen en totalen in smalle hoofdletters op crème,
  /// rijen gescheiden door stippellijnen, de namen apart door een inklijn.
  /// Een vakje van een voorbije maand dat nog open staat is roze (nooit
  /// rood); de huidige maand staat in een zon-pilletje. Rijen en koppen
  /// groeien mee met grote tekst, zodat niets overloopt.
  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final detail = widget.detail;
    final periods = detail.periods;
    final paid = detail.paid;
    final canManage = detail.canManage;
    final noMoney = detail.pot.withoutAmount;
    const ink = AssistjeDesign.ink;

    final rowHeight = math.max(_rowHeight, scaler.scale(15) * 1.25 + 12);
    final headHeight = math.max(_headerHeight, scaler.scale(12) * 1.2 + 16);
    final cellsWidth = periods.length * _cellWidth + _totalWidth;
    final head = savingsCaptionStyle(context, color: ink);
    final total = DesignType.wide(
      fontSize: 13,
      color: ink,
      height: 1.1,
    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

    Widget band({required Widget child, double? width}) => Container(
      width: width,
      height: headHeight,
      color: t.raised,
      child: child,
    );
    Widget rule({double? width}) =>
        SizedBox(width: width, child: const StickerDivider());
    Widget fit(Widget child, {Alignment alignment = Alignment.center}) =>
        FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child);

    final names = Container(
      width: _nameWidth,
      decoration: const BoxDecoration(
        border: Border(
          right: BorderSide(color: ink, width: AssistjeDesign.stickerBorder),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          band(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: fit(
                Text(l10n.savingsGridParticipant.toUpperCase(), style: head),
                alignment: Alignment.centerLeft,
              ),
            ),
          ),
          for (final p in detail.participants) ...[
            rule(),
            Container(
              height: rowHeight,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.centerLeft,
              child: _ParticipantName(participant: p, narrow: true),
            ),
          ],
          rule(),
          band(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: fit(
                Text(l10n.savingsGridPerMonth.toUpperCase(), style: head),
                alignment: Alignment.centerLeft,
              ),
            ),
          ),
        ],
      ),
    );

    final cells = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        band(
          width: cellsWidth,
          child: Row(
            children: [
              for (final ym in periods)
                SizedBox(
                  width: _cellWidth,
                  child: Center(
                    child: fit(
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: ym == widget.currentYm
                            ? BoxDecoration(
                                color: AssistjeDesign.sun,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: ink,
                                  width: AssistjeDesign.stickerBorder,
                                ),
                              )
                            : null,
                        child: Text(
                          savingsMonthLabel(ym),
                          key: ValueKey('savings-month-$ym'),
                          style: head.copyWith(fontSize: 11),
                        ),
                      ),
                    ),
                  ),
                ),
              SizedBox(
                width: _totalWidth,
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: fit(
                    Text(l10n.savingsGridTotal.toUpperCase(), style: head),
                    alignment: Alignment.centerRight,
                  ),
                ),
              ),
            ],
          ),
        ),
        for (final p in detail.participants) ...[
          rule(width: cellsWidth),
          SizedBox(
            height: rowHeight,
            child: Row(
              children: [
                for (final ym in periods)
                  SizedBox(
                    width: _cellWidth,
                    child: Center(
                      child: SavingsCell(
                        key: ValueKey('savings-cell-${p.key}-$ym'),
                        paid: paid.containsKey(cellKey(p.key, ym)),
                        pending: widget.pending.contains(cellKey(p.key, ym)),
                        size: 28,
                        // Een voorbije maand die nog open staat (YYYY-MM
                        // sorteert als tekst).
                        owed:
                            ym.compareTo(widget.currentYm) < 0 &&
                            !paid.containsKey(cellKey(p.key, ym)),
                        semanticLabel: savingsCellLabel(
                          l10n,
                          name: p.name,
                          month: savingsMonthLabel(ym),
                          paid: paid.containsKey(cellKey(p.key, ym)),
                          withoutAmount: noMoney,
                        ),
                        onTap: canManage
                            ? () => widget.onToggle(p.key, ym)
                            : null,
                      ),
                    ),
                  ),
                SizedBox(
                  width: _totalWidth,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: fit(
                      Text(
                        noMoney
                            ? '${detail.rowChecks(p.key)}'
                            : formatCents(detail.rowCents(p.key)),
                        key: ValueKey('savings-row-total-${p.key}'),
                        style: total,
                      ),
                      alignment: Alignment.centerRight,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        rule(width: cellsWidth),
        band(
          width: cellsWidth,
          child: Row(
            children: [
              for (final ym in periods)
                SizedBox(
                  width: _cellWidth,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: fit(
                      Text(
                        noMoney
                            ? '${detail.columnChecks(ym)}'
                            : formatCents(detail.columnCents(ym)),
                        key: ValueKey('savings-col-total-$ym'),
                        style: head.copyWith(fontSize: 11),
                      ),
                    ),
                  ),
                ),
              SizedBox(
                width: _totalWidth,
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: fit(
                    Text(
                      noMoney
                          ? '${detail.payments.length}'
                          : formatCents(detail.savedCents),
                      key: const ValueKey('savings-grid-total'),
                      style: total.copyWith(fontSize: 14),
                    ),
                    alignment: Alignment.centerRight,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return AppCard(
      key: const ValueKey('savings-grid'),
      lifted: false,
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          AssistjeDesign.cardRadius - AssistjeDesign.stickerBorder,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            names,
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('savings-grid-scroll'),
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                child: cells,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AssistjeDesign.of(context).dark) return _board(context);
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final detail = widget.detail;
    final periods = detail.periods;
    final paid = detail.paid;
    final canManage = detail.canManage;
    // Een afvinklijst telt vinkjes in plaats van euro's.
    final noMoney = detail.pot.withoutAmount;

    final headStyle = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      color: t.muted,
    );
    final footStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: t.inkSoft,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    Widget divider() => Container(height: 1, color: t.lineSoft);

    final names = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: _headerHeight,
          color: t.raised,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.centerLeft,
          child: Text(
            l10n.savingsGridParticipant.toUpperCase(),
            style: headStyle.copyWith(letterSpacing: 0.6),
          ),
        ),
        for (final p in detail.participants) ...[
          Container(
            height: _rowHeight,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.centerLeft,
            child: _ParticipantName(participant: p, narrow: true),
          ),
          divider(),
        ],
        Container(
          height: _headerHeight,
          color: t.raised,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.centerLeft,
          child: Text(
            l10n.savingsGridPerMonth.toUpperCase(),
            style: headStyle.copyWith(letterSpacing: 0.6),
          ),
        ),
      ],
    );

    final cells = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: _headerHeight,
          color: t.raised,
          child: Row(
            children: [
              for (final ym in periods)
                SizedBox(
                  width: _cellWidth,
                  child: Text(
                    savingsMonthLabel(ym),
                    key: ValueKey('savings-month-$ym'),
                    textAlign: TextAlign.center,
                    style: headStyle.copyWith(
                      color: ym == widget.currentYm ? t.primary : t.muted,
                    ),
                  ),
                ),
              SizedBox(
                width: _totalWidth,
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Text(
                    l10n.savingsGridTotal.toUpperCase(),
                    textAlign: TextAlign.right,
                    style: headStyle,
                  ),
                ),
              ),
            ],
          ),
        ),
        for (final p in detail.participants) ...[
          SizedBox(
            height: _rowHeight,
            child: Row(
              children: [
                for (final ym in periods)
                  SizedBox(
                    width: _cellWidth,
                    child: SavingsCell(
                      key: ValueKey('savings-cell-${p.key}-$ym'),
                      paid: paid.containsKey(cellKey(p.key, ym)),
                      pending: widget.pending.contains(cellKey(p.key, ym)),
                      size: 28,
                      semanticLabel: savingsCellLabel(
                        l10n,
                        name: p.name,
                        month: savingsMonthLabel(ym),
                        paid: paid.containsKey(cellKey(p.key, ym)),
                        withoutAmount: noMoney,
                      ),
                      onTap: canManage
                          ? () => widget.onToggle(p.key, ym)
                          : null,
                    ),
                  ),
                SizedBox(
                  width: _totalWidth,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Text(
                      noMoney
                          ? '${detail.rowChecks(p.key)}'
                          : formatCents(detail.rowCents(p.key)),
                      key: ValueKey('savings-row-total-${p.key}'),
                      textAlign: TextAlign.right,
                      style: footStyle,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: periods.length * _cellWidth + _totalWidth,
            child: divider(),
          ),
        ],
        Container(
          height: _headerHeight,
          color: t.raised,
          child: Row(
            children: [
              for (final ym in periods)
                SizedBox(
                  width: _cellWidth,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Text(
                        noMoney
                            ? '${detail.columnChecks(ym)}'
                            : formatCents(detail.columnCents(ym)),
                        key: ValueKey('savings-col-total-$ym'),
                        style: footStyle.copyWith(fontSize: 11),
                      ),
                    ),
                  ),
                ),
              SizedBox(
                width: _totalWidth,
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Text(
                    noMoney
                        ? '${detail.payments.length}'
                        : formatCents(detail.savedCents),
                    key: const ValueKey('savings-grid-total'),
                    textAlign: TextAlign.right,
                    style: footStyle,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return AppCard(
      key: const ValueKey('savings-grid'),
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AssistjeTokens.radius2xl),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: _nameWidth, child: names),
            Container(
              width: 1,
              height:
                  _headerHeight * 2 +
                  detail.participants.length * (_rowHeight + 1),
              color: t.lineSoft,
            ),
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('savings-grid-scroll'),
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                child: cells,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Eenmalige inleg: één vakje per persoon. Wie na betalen afmeldde staat er
/// nog voor het terugbetalen (geen vakje maar "Terugbetaald").
class SavingsOneOffList extends StatelessWidget {
  const SavingsOneOffList({
    super.key,
    required this.detail,
    required this.pending,
    required this.onToggle,
    required this.onRefund,
  });

  final SavingsPotDetail detail;
  final Set<String> pending;
  final void Function(String key, String ym) onToggle;
  final void Function(SavingsParticipant participant) onRefund;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final ym = detail.oneOffYm;
    final canManage = detail.canManage;
    final cancelled = detail.pot.isCancelled;

    String refundLabel(SavingsParticipant p) {
      if (p.refunded) return l10n.savingsRefunded;
      return switch (p.refundReason) {
        SavingsRefundReason.absent => l10n.savingsRefundAbsent,
        SavingsRefundReason.left => l10n.savingsRefundLeft,
        SavingsRefundReason.cancelled => l10n.savingsRefundCancelled,
        _ => l10n.savingsRefundOther,
      };
    }

    // Licht: een kaart die informeert (inkrand, geen schaduw); de vakjes en
    // knoppen erin zijn de stickers.
    return AppCard(
      key: const ValueKey('savings-oneoff'),
      lifted: dark,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, p) in detail.participants.indexed) ...[
            if (index > 0) const StickerDivider(),
            Padding(
              key: ValueKey('savings-oneoff-${p.key}'),
              padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ParticipantName(participant: p),
                        if (p.refund)
                          Padding(
                            padding: EdgeInsets.only(
                              top: 2,
                              left: p.shirtNumber == null ? 0 : 26,
                            ),
                            child: Text(
                              refundLabel(p),
                              key: ValueKey('savings-refund-label-${p.key}'),
                              style: TextStyle(
                                fontSize: dark ? 12 : 13,
                                fontWeight: dark
                                    ? FontWeight.w500
                                    : FontWeight.w700,
                                // Licht: nog terug te betalen = schuldinkt.
                                color: p.refunded
                                    ? t.muted
                                    : (dark
                                          ? StatusColors.amber700
                                          : finesOwedInk),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (p.refund)
                    canManage
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: p.refunded
                                ? SecondaryButton(
                                    key: ValueKey('savings-refund-${p.key}'),
                                    label: l10n.savingsRefundUndo,
                                    loading: pending.contains(
                                      'refund|${p.key}',
                                    ),
                                    onPressed: () => onRefund(p),
                                  )
                                : AppButtonBase(
                                    key: ValueKey('savings-refund-${p.key}'),
                                    label: l10n.savingsMarkRefunded,
                                    // De perzik van de huisstijl met
                                    // inkrand (de sticker).
                                    background: AssistjeDesign.peach,
                                    foreground: AssistjeDesign.ink,
                                    loading: pending.contains(
                                      'refund|${p.key}',
                                    ),
                                    onPressed: () => onRefund(p),
                                  ),
                          )
                        : const SizedBox(height: 44)
                  else if (ym != null)
                    SavingsCell(
                      key: ValueKey('savings-cell-${p.key}-$ym'),
                      paid: detail.isPaid(p.key, ym),
                      pending: pending.contains(cellKey(p.key, ym)),
                      size: 36,
                      semanticLabel: savingsCellLabel(
                        l10n,
                        name: p.name,
                        month: savingsMonthLabel(ym),
                        paid: detail.isPaid(p.key, ym),
                        withoutAmount: detail.pot.withoutAmount,
                      ),
                      onTap: canManage ? () => onToggle(p.key, ym) : null,
                    ),
                ],
              ),
            ),
          ],
          if (!cancelled && !dark) const StickerDivider(),
          if (!cancelled)
            Container(
              color: t.raised,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Text(
                detail.pot.withoutAmount
                    ? l10n.savingsOneOffFooterChecklist(
                        detail.countingPaid,
                        detail.counting.length,
                      )
                    : l10n.savingsOneOffFooter(
                        '${detail.countingPaid}',
                        '${detail.counting.length}',
                        formatCents(detail.openCents),
                      ),
                key: const ValueKey('savings-oneoff-footer'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: dark ? FontWeight.w600 : FontWeight.w700,
                  color: dark ? t.inkSoft : AssistjeDesign.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
