import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

/// De dagkop (`.day` op het bord Agenda): het dagnummer als zwart blokje
/// (Archivo Black 18, wit op inkt, ronding 9), de dag in smalle hoofdletters
/// en daarachter in gewone letter wat je nog moet weten ("december").
///
/// In het donker blijft hij wat hij was: het nummer zonder blokje, kleiner.
class DayHeader extends StatelessWidget {
  const DayHeader({
    super.key,
    required this.number,
    required this.label,
    this.detail,
    this.first = false,
  });

  /// Het dagnummer ("12").
  final String number;

  /// De dag ("Donderdag", "Vandaag"); wordt in hoofdletters gezet.
  final String label;

  /// Wat erachter staat ("december", "donderdag").
  final String? detail;

  /// De eerste kop van een lijst: minder ruimte erboven.
  final bool first;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final detail = this.detail;

    if (dark) {
      return Semantics(
        header: true,
        child: Padding(
          padding: EdgeInsets.fromLTRB(4, first ? 2 : 16, 4, 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                number,
                style: DesignType.wide(fontSize: 18, color: t.ink, height: 1),
              ),
              const SizedBox(width: 7),
              Text(
                label.toUpperCase(),
                style: DesignType.cond(
                  fontSize: 13,
                  color: t.ink,
                  height: 1,
                  letterSpacing: 1.3,
                ),
              ),
              if (detail != null) ...[
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, height: 1, color: t.muted),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    // Bord: `padding: 18px 2px 8px; gap: 8px; align-items: center`.
    return Semantics(
      header: true,
      child: Padding(
        padding: EdgeInsets.fromLTRB(2, first ? 4 : 18, 2, 8),
        child: Row(
          children: [
            Container(
              key: const ValueKey('day-header-number'),
              // `padding: 1px 7px; line-height: 1.35`.
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(
                color: AssistjeDesign.ink,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                number,
                style: DesignType.wide(
                  fontSize: 18,
                  color: Colors.white,
                  height: 1.35,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label.toUpperCase(),
              style: DesignType.cond(
                fontSize: 15,
                color: t.ink,
                height: 1.2,
                letterSpacing: 15 * 0.06,
              ),
            ),
            if (detail != null) ...[
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, height: 1.2, color: t.muted),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
