import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'large_text.dart';

/// De dagkop (`.day` op het bord Agenda): het dagnummer als zwart blokje
/// (Archivo Black 18, wit op inkt, ronding 9), de dag in smalle hoofdletters
/// en daarachter in gewone letter wat je nog moet weten ("december").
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

    final detail = this.detail;

    // De dag en wat erachter staat onder elkaar naast het datumblok: leest
    // rustiger dan alles op één regel. Het blok is even hoog als die twee
    // regels samen.
    final number = Container(
      key: const ValueKey('day-header-number'),
      constraints: const BoxConstraints(minWidth: 38),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AssistjeDesign.ink,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        this.number,
        style: DesignType.wide(fontSize: 20, color: Colors.white, height: 1.35),
      ),
    );
    return Semantics(
      container: true,
      header: true,
      child: Padding(
        padding: EdgeInsets.fromLTRB(2, first ? 4 : 18, 2, 8),
        child: Row(
          children: [
            number,
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label.toUpperCase(),
                    style: DesignType.cond(
                      fontSize: 15,
                      color: t.ink,
                      height: 1.15,
                      letterSpacing: 15 * 0.06,
                    ),
                  ),
                  if (detail != null)
                    Text(
                      detail,
                      maxLines: fitLines(context),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.2,
                        color: t.muted,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
