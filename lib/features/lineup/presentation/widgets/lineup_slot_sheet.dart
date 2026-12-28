import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/lineup_models.dart';
import 'lineup_ui.dart';

/// Wat er in [showLineupSlotSheet] gekozen is.
sealed class LineupSlotChoice {
  const LineupSlotChoice();
}

/// Deze speler (van de bank) komt op de plek.
final class LineupSlotPlace extends LineupSlotChoice {
  const LineupSlotPlace(this.playerId);

  final int playerId;
}

/// De speler op de plek krijgt de C, of geeft hem af.
final class LineupSlotCaptain extends LineupSlotChoice {
  const LineupSlotCaptain();
}

/// De speler op de plek gaat van het veld (naar de bank).
final class LineupSlotRemove extends LineupSlotChoice {
  const LineupSlotRemove();
}

/// "Wie staat er op LB?": tik op een plek en kies wie er staat. Staat er al
/// iemand, dan kies je hier ook aanvoerder of van het veld halen; een
/// bankspeler kiezen wisselt hem. Slepen en eerst een bankspeler aantikken
/// werken daarnaast gewoon.
Future<LineupSlotChoice?> showLineupSlotSheet(
  BuildContext context, {
  required FormationSlot slot,
  required LineupPlayer? current,
  required bool captain,
  required List<LineupPlayer> bench,
  required bool poolEmpty,
  required Map<String, dynamic> sport,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppSheet<LineupSlotChoice>(
    context: context,
    title: l10n.lineupSlotSheetTitle(
      slot.label.isEmpty ? slot.code : slot.label,
    ),
    scrollable: true,
    builder: (_) => LineupSlotSheet(
      current: current,
      captain: captain,
      bench: bench,
      poolEmpty: poolEmpty,
      sport: sport,
    ),
  );
}

/// De inhoud van [showLineupSlotSheet].
class LineupSlotSheet extends StatelessWidget {
  const LineupSlotSheet({
    super.key,
    required this.current,
    required this.captain,
    required this.bench,
    required this.poolEmpty,
    required this.sport,
  });

  final LineupPlayer? current;
  final bool captain;
  final List<LineupPlayer> bench;
  final bool poolEmpty;
  final Map<String, dynamic> sport;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    void pick(LineupSlotChoice choice) {
      unawaited(Haptics.light());
      Navigator.of(context).pop(choice);
    }

    final current = this.current;
    String label(LineupPlayer p) =>
        p.shirtNumber == null ? p.name : '${p.shirtNumber} · ${p.name}';

    return Column(
      key: const ValueKey('lineup-slot-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (current != null) ...[
          OptionCard(
            title: label(current),
            options: [
              OptionRow(
                key: const ValueKey('lineup-sheet-captain'),
                label: captain
                    ? l10n.lineupRemoveCaptain
                    : l10n.lineupMakeCaptain,
                selected: false,
                exclusive: false,
                onTap: () => pick(const LineupSlotCaptain()),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Weghalen is rood (R5), als knop.
          DangerButton(
            key: const ValueKey('lineup-sheet-remove'),
            label: l10n.lineupRemoveFromField,
            icon: const Icon(PhosphorIconsBold.x, size: 18),
            expand: true,
            onPressed: () => pick(const LineupSlotRemove()),
          ),
          const SizedBox(height: 18),
        ],
        if (bench.isNotEmpty)
          OptionCard(
            title: l10n.lineupBench,
            options: [
              for (final p in bench)
                OptionRow(
                  key: ValueKey('lineup-sheet-player-${p.id}'),
                  label: label(p),
                  subtitle: lineupPlayerSubtitle(l10n, sport, p),
                  selected: false,
                  onTap: () => pick(LineupSlotPlace(p.id)),
                ),
            ],
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              poolEmpty ? l10n.lineupPoolEmpty : l10n.lineupBenchEmpty,
              key: const ValueKey('lineup-sheet-empty'),
              style: TextStyle(fontSize: 14, color: t.muted),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}
