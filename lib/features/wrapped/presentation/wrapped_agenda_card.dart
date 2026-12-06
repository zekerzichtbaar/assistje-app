import 'package:flutter/material.dart';

import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../agenda/data/models/agenda_models.dart';

/// De kaart bovenaan de agenda naar "Jouw winterstop" / "Jouw seizoen", voor
/// wie de push niet kreeg of wegveegde (vogels3 `Wrapped/AgendaCard.tsx`).
/// Komt van de server (`wrapped` in de agenda): alleen bij een live editie,
/// en hij blijft staan (ook na openen) tot de eerste wedstrijd na het
/// uitsturen begonnen is. Geen wegklikknop.
class WrappedAgendaCard extends StatelessWidget {
  const WrappedAgendaCard({
    super.key,
    required this.card,
    required this.onOpen,
  });

  final AgendaWrapped card;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final fg = t.primaryContrast;
    final border = design.dark ? Colors.black : AssistjeDesign.ink;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Semantics(
        button: true,
        child: GestureDetector(
          key: const ValueKey('agenda-wrapped-card'),
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: t.primary,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border, width: 2),
              boxShadow: [BoxShadow(color: border, offset: const Offset(0, 2))],
            ),
            child: Row(
              children: [
                Transform.rotate(
                  angle: -0.1,
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: border, width: 2),
                    ),
                    child: ExcludeSemantics(
                      child: Text(
                        card.isWinter ? '❄️' : '🏁',
                        style: const TextStyle(fontSize: 22),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.wrappedCardTitle(card.title),
                        style: design.isNext
                            ? DesignType.wide(
                                fontSize: 15,
                                color: fg,
                                height: 1.2,
                              )
                            : TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: fg,
                                height: 1.2,
                              ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        card.isWinter
                            ? l10n.wrappedCardWinter
                            : l10n.wrappedCardSeason,
                        style: TextStyle(
                          fontSize: 13,
                          color: fg.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SecondaryButton(
                  label: l10n.wrappedCardOpen,
                  size: AppButtonSize.sm,
                  onPressed: onOpen,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
