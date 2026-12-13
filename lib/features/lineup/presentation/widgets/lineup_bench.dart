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
    this.tip,
  });

  /// Daans tip: wie hier het langst wacht ([Lineup.benchTip]). Tikken pakt
  /// hem op, net als tikken op zijn fotootje.
  final ({LineupPlayer player, int minutes})? tip;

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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onPick(player),
      child: LongPressDraggable<LineupPlayer>(
        data: player,
        delay: lineupDragDelay,
        feedback: lineupDragPreview(player),
        childWhenDragging: Opacity(opacity: 0.3, child: card),
        child: card,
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
  Widget _tipSlot(AppLocalizations l10n, {required EdgeInsets padding}) {
    final tip = this.tip;
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: tip == null || pickedId == tip.player.id
          ? const SizedBox(width: double.infinity)
          : _BenchTip(
              key: ValueKey('lineup-bench-tip-${tip.player.id}'),
              padding: padding,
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
    if (!AssistjeDesign.of(context).dark) return _sticker(context, l10n, t);
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          // De bank is van Daan (hij zat er zelf jaren): zijn gezichtje
          // voor de kop. Sier, de kop zegt het al.
          const ExcludeSemantics(child: PresenterFace(size: 36)),
          const SizedBox(width: 10),
          // Kop met de uitleg eronder: naast elkaar past het niet op een
          // klein scherm.
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  (canEdit
                          ? l10n.lineupBench(bench.length)
                          : l10n.lineupSubstitutes(bench.length))
                      .toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  // De smalle sectiekop van de agenda.
                  style: DesignType.cond(
                    fontSize: 13,
                    color: t.ink,
                    height: 1.2,
                    letterSpacing: 13 * 0.1,
                  ),
                ),
                if (hint != null)
                  Text(
                    hint!,
                    key: const ValueKey('lineup-hint'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: pickedId != null
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: pickedId != null ? lineupAmberText : t.muted,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    final Widget list;
    if (bench.isEmpty) {
      list = Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: SizedBox(
          height: 72,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              poolEmpty ? l10n.lineupPoolEmpty : l10n.lineupBenchEmpty,
              key: const ValueKey('lineup-bench-empty'),
              style: TextStyle(fontSize: 14, color: t.muted),
            ),
          ),
        ),
      );
    } else {
      final names = benchNames(bench);
      Widget tile(LineupPlayer player) {
        final card = _BenchCard(
          player: player,
          shortName: names[player.id] ?? player.name,
          // Geen positie meer onder de naam: alleen waar een gast vandaan
          // komt.
          subtitle: player.isGuest
              ? lineupPlayerSubtitle(l10n, sport, player)
              : '',
          picked: pickedId == player.id,
        );
        return _draggable(player, card);
      }

      final hasGuest = bench.any((p) => p.isGuest);
      // Vaste tegels (zelfde tokens als op het veld): geen tekstschaling.
      // De spelers zitten op een houten bank die met de rij mee scrollt.
      list = SizedBox(
        height: hasGuest ? 102 : 88,
        child: MediaQuery.withNoTextScaling(
          child: SingleChildScrollView(
            key: const ValueKey('lineup-bench-list'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const Positioned(
                  left: -6,
                  right: -6,
                  top: 30,
                  height: 16,
                  child: _BenchPlank(),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < bench.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      tile(bench[i]),
                    ],
                  ],
                ),
              ],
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
        header,
        // Onder het gezichtje (16 + 36/2) het puntje.
        _tipSlot(l10n, padding: const EdgeInsets.fromLTRB(16, 8, 16, 0)),
        list,
      ],
    );
    return _dropTarget(
      (over) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        color: over ? lineupAmber.withValues(alpha: 0.12) : Colors.transparent,
        child: content,
      ),
    );
  }

  /// Licht (bord Opstelling): een witte stickergroep. Kop met Daan als heel
  /// poppetje (36×45), "Bij Daan op de bank (N)" in smalle hoofdletters van
  /// 14 en de uitleg in Figtree 13. Daaronder de perzik plank (16 hoog, op
  /// 22 van de bovenkant van de rondjes) met de wissels als dezelfde
  /// stickerrondjes als op het veld. Sleep je een speler van het veld
  /// erboven, dan kleurt de groep zon-geel.
  Widget _sticker(
    BuildContext context,
    AppLocalizations l10n,
    AssistjeTokens t,
  ) {
    final picking = pickedId != null;
    final header = Row(
      children: [
        // Sier: de kop zegt het al.
        const ExcludeSemantics(
          child: PresenterAvatar(presenter: Presenter.daan, size: 45),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                (canEdit
                        ? l10n.lineupBench(bench.length)
                        : l10n.lineupSubstitutes(bench.length))
                    .toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DesignType.cond(
                  fontSize: 14,
                  color: AssistjeDesign.ink,
                  height: 1.2,
                  letterSpacing: 14 * 0.06,
                ),
              ),
              if (hint case final hint?)
                Text(
                  hint,
                  key: const ValueKey('lineup-hint'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.3,
                    fontWeight: picking ? FontWeight.w600 : FontWeight.w400,
                    color: picking ? lineupAmberText : t.muted,
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    final Widget list;
    if (bench.isEmpty) {
      list = Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
        child: Text(
          poolEmpty ? l10n.lineupPoolEmpty : l10n.lineupBenchEmpty,
          key: const ValueKey('lineup-bench-empty'),
          style: TextStyle(fontSize: 14, color: t.muted),
        ),
      );
    } else {
      final names = benchNames(bench);
      final hasGuest = bench.any((p) => p.isGuest);
      // De rondjes beginnen [PlayerDot.overhang] onder de bovenkant (het
      // rugnummer steekt erboven uit); de plank ligt 22 lager dan dat.
      const plankTop = PlayerDot.overhang + 22;
      // Vaste tegels (zelfde rondjes als op het veld): geen tekstschaling.
      // De plank staat stil over de hele breedte; de spelers schuiven er
      // overheen als ze niet allemaal passen.
      list = Padding(
        padding: const EdgeInsets.only(top: 4),
        child: SizedBox(
          height: hasGuest ? 102 : 88,
          child: MediaQuery.withNoTextScaling(
            child: Stack(
              children: [
                const Positioned(
                  left: 14,
                  right: 14,
                  top: plankTop,
                  height: 16,
                  child: _BenchPlank(),
                ),
                Positioned.fill(
                  child: SingleChildScrollView(
                    key: const ValueKey('lineup-bench-list'),
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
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
              ],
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
        _tipSlot(l10n, padding: const EdgeInsets.fromLTRB(14, 10, 14, 0)),
        list,
      ],
    );
    return _dropTarget(
      (over) => AppCard(
        key: const ValueKey('lineup-bench-card'),
        padding: EdgeInsets.zero,
        // Kijkers tikken hier niets aan: rand zonder schaduw.
        lifted: canEdit,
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

/// Korte namen voor op de bank: de voornaam, en bij twee dezelfde
/// voornamen de voorletter van de achternaam erbij ("Tim v.").
Map<int, String> benchNames(List<LineupPlayer> players) {
  String first(String name) => name.trim().split(RegExp(r'\s+')).first;
  final counts = <String, int>{};
  for (final p in players) {
    final f = first(p.name).toLowerCase();
    counts[f] = (counts[f] ?? 0) + 1;
  }
  return {
    for (final p in players)
      p.id: () {
        final parts = p.name.trim().split(RegExp(r'\s+'));
        final f = parts.first;
        if ((counts[f.toLowerCase()] ?? 0) < 2 || parts.length < 2) return f;
        return '$f ${parts[1][0]}.';
      }(),
  };
}

/// Daans tip als geel wolkje onder de kop, met het puntje naar zijn
/// gezichtje. Tikken pakt de genoemde speler op.
class _BenchTip extends StatelessWidget {
  const _BenchTip({
    super.key,
    required this.text,
    required this.actionLabel,
    required this.padding,
    this.onTap,
  });

  /// Ruimte om het wolkje (kop erboven, kanten van de bank).
  final EdgeInsets padding;
  final String text;
  final String actionLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return Semantics(
      container: true,
      button: onTap != null,
      label: 'Daan: $text',
      hint: onTap == null ? null : actionLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Container(
            key: const ValueKey('lineup-bench-tip'),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(
              color: dark
                  ? AssistjeDesign.sun.withValues(alpha: 0.14)
                  : AssistjeDesign.sun,
              border: Border.all(
                color: dark ? t.line : AssistjeDesign.ink,
                width: 1.5,
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(14),
                bottomLeft: Radius.circular(14),
                bottomRight: Radius.circular(14),
              ),
            ),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                height: 1.3,
                fontWeight: FontWeight.w600,
                color: dark ? t.ink : AssistjeDesign.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// De zitting van de bank: een houten plank met inkrand en een
/// donkerder achterrand, achter de onderkant van de fotootjes.
class _BenchPlank extends StatelessWidget {
  const _BenchPlank();

  @override
  Widget build(BuildContext context) {
    // Licht (bord Opstelling): perzik met inkrand, ronding 6, verder kaal.
    if (!AssistjeDesign.of(context).dark) {
      return ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AssistjeDesign.peach,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: AssistjeDesign.ink,
              width: AssistjeDesign.stickerBorder,
            ),
          ),
        ),
      );
    }
    final edge = Colors.white.withValues(alpha: 0.5);
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF6B4A2B),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: edge, width: 1.5),
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Container(height: 1.5, color: edge.withValues(alpha: 0.35)),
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

  /// De voornaam (zie [benchNames]); de volle naam gaat naar de voorlezer.
  final String shortName;
  final String subtitle;
  final bool picked;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final number = player.shirtNumber;
    if (!AssistjeDesign.of(context).dark) {
      return Semantics(
        label: player.name,
        excludeSemantics: true,
        child: SizedBox(
          key: ValueKey('lineup-bench-player-${player.id}'),
          width: 90,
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: t.muted, height: 1.2),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Semantics(
      label: player.name,
      excludeSemantics: true,
      child: SizedBox(
        key: ValueKey('lineup-bench-player-${player.id}'),
        width: 64,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 50,
              height: 46,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  AppAvatar(
                    name: player.name,
                    imageUrl: player.avatarUrl,
                    size: 44,
                    ring: picked ? lineupAmber : AssistjeDesign.ink,
                    ringWidth: picked ? 3 : 1.5,
                  ),
                  if (number != null)
                    Positioned(
                      left: 0,
                      top: 0,
                      child: ShirtBadge(number: number, size: 18),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            // Hetzelfde witte label met inkrand als op het veld. De rand valt
            // buiten het vak, de verticale marge is 1: samen past het in de
            // vaste hoogte van de banklijst.
            Container(
              constraints: const BoxConstraints(maxWidth: 62),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: AssistjeDesign.ink,
                  width: 1.5,
                  strokeAlign: BorderSide.strokeAlignOutside,
                ),
              ),
              child: Text(
                shortName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AssistjeDesign.ink,
                  height: 1.2,
                ),
              ),
            ),
            if (subtitle.isNotEmpty) ...[
              const SizedBox(height: 1),
              Text(
                subtitle,
                maxLines: 1,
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
