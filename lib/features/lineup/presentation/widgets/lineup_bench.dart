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
  });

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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          // De bank is van Daan (hij zat er zelf jaren): zijn gezichtje
          // voor de kop. Sier, de kop zegt het al.
          const ExcludeSemantics(child: PresenterFace(size: 30)),
          const SizedBox(width: 8),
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
                  // Nieuwe stijl: de smalle sectiekop van de agenda.
                  style: AssistjeDesign.isNextOf(context)
                      ? DesignType.cond(
                          fontSize: 13,
                          color: t.ink,
                          height: 1.2,
                          letterSpacing: 13 * 0.1,
                        )
                      : TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                          color: t.muted,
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
      // Vaste tegels (zelfde tokens als op het veld): geen tekstschaling.
      list = SizedBox(
        height: 96,
        child: MediaQuery.withNoTextScaling(
          child: ListView.separated(
            key: const ValueKey('lineup-bench-list'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            itemCount: bench.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final player = bench[index];
              final card = _BenchCard(
                player: player,
                subtitle: lineupPlayerSubtitle(l10n, sport, player),
                picked: pickedId == player.id,
              );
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
            },
          ),
        ),
      );
    }

    final content = Column(
      key: const ValueKey('lineup-bench'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [header, list],
    );
    if (!canEdit) return content;
    return DragTarget<LineupPlayer>(
      // Alleen spelers van het veld; een bankspeler terugleggen doet niets.
      onWillAcceptWithDetails: (details) =>
          !bench.any((p) => p.id == details.data.id),
      onAcceptWithDetails: (details) => onDropFromField(details.data),
      builder: (context, candidates, rejected) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        color: candidates.isNotEmpty
            ? lineupAmber.withValues(alpha: 0.12)
            : Colors.transparent,
        child: content,
      ),
    );
  }
}

class _BenchCard extends StatelessWidget {
  const _BenchCard({
    required this.player,
    required this.subtitle,
    required this.picked,
  });

  final LineupPlayer player;
  final String subtitle;
  final bool picked;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final next = AssistjeDesign.isNextOf(context);
    final number = player.shirtNumber;
    return SizedBox(
      key: ValueKey('lineup-bench-player-${player.id}'),
      width: 68,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 48,
            height: 44,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                AppAvatar(
                  name: player.name,
                  imageUrl: player.avatarUrl,
                  ring: picked ? lineupAmber : null,
                  ringWidth: picked ? 3 : 2,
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
          const SizedBox(height: 2),
          if (next)
            // Nieuwe stijl: hetzelfde witte label met inkrand als op het
            // veld. De rand valt buiten het vak, de verticale marge is 1:
            // samen past het in de vaste hoogte van de banklijst.
            Container(
              constraints: const BoxConstraints(maxWidth: 66),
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
                player.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AssistjeDesign.ink,
                  height: 1.2,
                ),
              ),
            )
          else
            Text(
              player.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: t.ink,
                height: 1.2,
              ),
            ),
          if (subtitle.isNotEmpty) ...[
            if (next) const SizedBox(height: 1),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: t.muted, height: 1.2),
            ),
          ],
        ],
      ),
    );
  }
}
