import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/lineup_models.dart';
import 'lineup_field.dart';
import 'lineup_ui.dart';

/// De bank: wie aanwezig is maar niet op het veld staat. Voor wie mag
/// bewerken is het ook een [DragTarget]: een speler van het veld hierheen
/// slepen haalt hem van het veld.
class LineupBench extends StatelessWidget {
  const LineupBench({
    super.key,
    required this.bench,
    required this.poolEmpty,
    required this.sport,
    required this.canEdit,
    required this.pickedId,
    required this.hint,
    required this.onPick,
    required this.onDropFromField,
    required this.names,
    this.tip,
    this.onFillAttendance,
  });

  /// Voornamen van iedereen in de opstelling ([lineupFirstNames]).
  final Map<int, String> names;

  /// Daans tip: wie hier het langst wacht ([Lineup.benchTip]). Tikken pakt
  /// hem op, net als tikken op zijn fotootje.
  final ({LineupPlayer player, int minutes})? tip;

  /// To the attendance list, for when nobody is on it yet; `null` for someone
  /// who may not fill that in.
  final VoidCallback? onFillAttendance;

  final List<LineupPlayer> bench;

  /// Is er helemaal niemand aanwezig?
  final bool poolEmpty;

  /// Het sportprofiel uit `/me` (positienamen).
  final Map<String, dynamic> sport;
  final bool canEdit;
  final int? pickedId;

  /// Korte uitleg rechts in de kop (alleen voor bewerkers).
  final String? hint;
  final ValueChanged<LineupPlayer> onPick;
  final ValueChanged<LineupPlayer> onDropFromField;

  /// Een bankspeler: tikken pakt hem op, vasthouden sleept hem.
  Widget _draggable(LineupPlayer player, Widget card) {
    if (!canEdit) return card;
    return Semantics(
      button: true,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: () => onPick(player),
        child: LongPressDraggable<LineupPlayer>(
          data: player,
          delay: lineupDragDelay,
          feedback: lineupDragPreview(player),
          childWhenDragging: Opacity(opacity: 0.3, child: card),
          child: card,
        ),
      ),
    );
  }

  /// Een speler van het veld hierheen slepen haalt hem van het veld; een
  /// bankspeler terugleggen doet niets.
  Widget _dropTarget(Widget Function(bool over) builder) {
    if (!canEdit) return builder(false);
    return DragTarget<LineupPlayer>(
      onWillAcceptWithDetails: (details) =>
          !bench.any((p) => p.id == details.data.id),
      onAcceptWithDetails: (details) => onDropFromField(details.data),
      builder: (context, candidates, rejected) =>
          builder(candidates.isNotEmpty),
    );
  }

  /// Daans tip, als hij er is en zijn speler nog niet opgepakt is.
  Widget _tipSlot(AppLocalizations l10n) {
    final tip = this.tip;
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: tip == null || pickedId == tip.player.id
          ? const SizedBox(width: double.infinity)
          : _BenchTip(
              key: ValueKey('lineup-bench-tip-${tip.player.id}'),
              text: l10n.lineupBenchTip(
                tip.player.name.trim().split(RegExp(r'\s+')).first,
                tip.minutes,
              ),
              actionLabel: l10n.lineupBenchTipAction(tip.player.name),
              onTap: canEdit ? () => onPick(tip.player) : null,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return _sticker(context, l10n, t);
  }

  /// Bord opstelling: een witte stickergroep. Kop met Daan als heel poppetje
  /// (36×45), "Bij Daan op de bank (N)" in smalle hoofdletters van 14 en
  /// daaronder zijn wolkje (of de uitleg bij een opgepakte speler). Daaronder
  /// de wissels als dezelfde stickerrondjes als op het veld, dicht op elkaar.
  /// Sleep je een speler van het veld erboven, dan kleurt de groep zon-geel.
  Widget _sticker(
    BuildContext context,
    AppLocalizations l10n,
    AssistjeTokens t,
  ) {
    final picking = pickedId != null;
    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sier: de kop zegt het al.
        const ExcludeSemantics(
          child: PresenterAvatar(presenter: Presenter.daanTrainer, size: 45),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                TextSpan(
                  text: (canEdit ? l10n.lineupBench : l10n.lineupSubstitutes)
                      .toUpperCase(),
                  children: [
                    const TextSpan(text: '  '),
                    // Het aantal in een pilletje.
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Container(
                        key: const ValueKey('lineup-bench-count'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(
                            AssistjeTokens.radiusFull,
                          ),
                          border: Border.all(
                            color: AssistjeDesign.ink,
                            width: AssistjeDesign.stickerBorder,
                          ),
                        ),
                        child: Text(
                          '${bench.length}',
                          style: DesignType.cond(
                            fontSize: 13,
                            color: t.ink,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                maxLines: fitLines(context),
                overflow: TextOverflow.ellipsis,
                style: DesignType.cond(
                  fontSize: 14,
                  color: t.ink,
                  height: 1.2,
                  letterSpacing: 14 * 0.06,
                ),
              ),
              if (hint case final hint?)
                Text(
                  hint,
                  key: const ValueKey('lineup-hint'),
                  maxLines: fitLines(context, 2),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.3,
                    fontWeight: picking ? FontWeight.w600 : FontWeight.w400,
                    color: picking ? lineupAmberText : t.muted,
                  ),
                ),
              _tipSlot(l10n),
            ],
          ),
        ),
      ],
    );

    final Widget list;
    if (bench.isEmpty) {
      list = Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              poolEmpty ? l10n.lineupPoolEmpty : l10n.lineupBenchEmpty,
              key: const ValueKey('lineup-bench-empty'),
              style: TextStyle(fontSize: 14, color: t.muted),
            ),
            if (poolEmpty && onFillAttendance != null) ...[
              const SizedBox(height: 12),
              SecondaryButton(
                key: const ValueKey('lineup-fill-attendance'),
                label: l10n.lineupFillAttendance,
                onPressed: onFillAttendance,
              ),
            ],
          ],
        ),
      );
    } else {
      final hasGuest = bench.any((p) => p.isGuest);
      // Vaste tegels (zelfde rondjes als op het veld): geen tekstschaling.
      // De spelers schuiven als ze niet allemaal passen.
      list = Padding(
        padding: const EdgeInsets.only(top: 10),
        child: SizedBox(
          height: hasGuest ? 102 : 88,
          child: MediaQuery.withNoTextScaling(
            child: SingleChildScrollView(
              key: const ValueKey('lineup-bench-list'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < bench.length; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    _draggable(
                      bench[i],
                      _BenchCard(
                        player: bench[i],
                        shortName: names[bench[i].id] ?? bench[i].name,
                        subtitle: bench[i].isGuest
                            ? lineupPlayerSubtitle(l10n, sport, bench[i])
                            : '',
                        picked: pickedId == bench[i].id,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    final content = Column(
      key: const ValueKey('lineup-bench'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: header,
        ),
        list,
      ],
    );
    return _dropTarget(
      (over) => AppCard(
        key: const ValueKey('lineup-bench-card'),
        padding: EdgeInsets.zero,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          color: over ? AssistjeDesign.sun : Colors.transparent,
          padding: const EdgeInsets.only(top: 12, bottom: 14),
          child: content,
        ),
      ),
    );
  }
}

/// Daans tip als geel wolkje onder de titel, naast hem, met het puntje
/// naar zijn gezichtje. Tikken pakt de genoemde speler op.
class _BenchTip extends StatelessWidget {
  const _BenchTip({
    super.key,
    required this.text,
    required this.actionLabel,
    this.onTap,
  });

  final String text;
  final String actionLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: onTap != null,
      label: 'Daan: $text',
      hint: onTap == null ? null : actionLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Container(
            key: const ValueKey('lineup-bench-tip'),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(
              color: AssistjeDesign.sun,
              border: Border.all(color: AssistjeDesign.ink, width: 1.5),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(14),
                bottomLeft: Radius.circular(14),
                bottomRight: Radius.circular(14),
              ),
            ),
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                height: 1.3,
                fontWeight: FontWeight.w600,
                color: AssistjeDesign.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BenchCard extends StatelessWidget {
  const _BenchCard({
    required this.player,
    required this.shortName,
    required this.subtitle,
    required this.picked,
  });

  final LineupPlayer player;

  /// De voornaam (zie [lineupFirstNames]); de volle naam gaat naar de
  /// voorlezer.
  final String shortName;
  final String subtitle;
  final bool picked;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);

    return Semantics(
      label: player.name,
      excludeSemantics: true,
      child: ConstrainedBox(
        key: ValueKey('lineup-bench-player-${player.id}'),
        constraints: const BoxConstraints(minWidth: PlayerDot.boxWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PlayerDot(
              player: player,
              ring: picked ? lineupAmber : AssistjeDesign.ink,
              ringWidth: picked ? 3 : AssistjeDesign.stickerBorder,
            ),
            const SizedBox(height: 4),
            NamePill(shortName),
            if (subtitle.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: fitLines(context),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: t.muted, height: 1.2),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
