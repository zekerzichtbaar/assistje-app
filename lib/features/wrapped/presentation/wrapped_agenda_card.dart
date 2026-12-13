import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../agenda/data/models/agenda_models.dart';

/// Deze sessie al aangetikt: de agenda weet `opened` pas na verversen, dus
/// meteen bij terugkomen de rustige rij (zoals `tappedThisSession` op het web).
final wrappedCardTappedProvider = NotifierProvider<WrappedCardTapped, bool>(
  WrappedCardTapped.new,
);

class WrappedCardTapped extends Notifier<bool> {
  @override
  bool build() => false;

  void tap() => state = true;
}

/// De kaart bovenaan de agenda naar "Jouw winterstop" / "Jouw seizoen", voor
/// wie de push niet kreeg of wegveegde (vogels3 `Wrapped/AgendaCard.tsx`).
/// Komt van de server (`wrapped` in de agenda): alleen bij een live editie,
/// en hij blijft staan (ook na openen) tot de eerste wedstrijd na het
/// uitsturen begonnen is. Nog niet geopend: de aankondiging in de clubkleur;
/// geopend: een rustige rij "Opnieuw bekijken". Geen wegklikknop.
class WrappedAgendaCard extends ConsumerWidget {
  const WrappedAgendaCard({
    super.key,
    required this.card,
    required this.onOpen,
  });

  final AgendaWrapped card;
  final VoidCallback onOpen;

  /// Licht: een tikbare sticker (rand 1,5, schaduw 4) in de kleur van de
  /// soort: ijs voor de winterstop (kijken), zon voor "jouw seizoen" (jij).
  /// Tekst in inkt; de knop is een witte stickerknop.
  Widget _board(
    BuildContext context,
    AppLocalizations l10n,
    VoidCallback open,
  ) {
    const ink = AssistjeDesign.ink;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Semantics(
        button: true,
        child: GestureDetector(
          key: const ValueKey('agenda-wrapped-card'),
          behavior: HitTestBehavior.opaque,
          onTap: open,
          child: Container(
            key: const ValueKey('agenda-wrapped-face'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: card.isWinter ? AssistjeDesign.ice : AssistjeDesign.sun,
              borderRadius: BorderRadius.circular(AssistjeDesign.cardRadius),
              border: Border.all(
                color: ink,
                width: AssistjeDesign.stickerBorder,
              ),
              boxShadow: AssistjeDesign.of(context).shadow(StickerLift.card),
            ),
            child: Row(
              children: [
                _BoardEmoji(card: card),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.wrappedCardTitle(card.title),
                        style: DesignType.wide(
                          fontSize: 15,
                          color: ink,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        card.isWinter
                            ? l10n.wrappedCardWinter
                            : l10n.wrappedCardSeason,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.3,
                          color: ink,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SecondaryButton(
                  label: l10n.wrappedCardOpen,
                  size: AppButtonSize.sm,
                  onPressed: open,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    void open() {
      ref.read(wrappedCardTappedProvider.notifier).tap();
      onOpen();
    }

    if (card.opened || ref.watch(wrappedCardTappedProvider)) {
      return _OpenedRow(card: card, onOpen: open);
    }
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    if (!design.dark) return _board(context, l10n, open);
    final fg = t.primaryContrast;
    final border = design.dark ? Colors.black : AssistjeDesign.ink;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Semantics(
        button: true,
        child: GestureDetector(
          key: const ValueKey('agenda-wrapped-card'),
          behavior: HitTestBehavior.opaque,
          onTap: open,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: t.primary,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border, width: 2),
              boxShadow: AssistjeDesign.of(
                context,
              ).shadow(StickerLift.card, darkColor: border),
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
                        style: DesignType.wide(
                          fontSize: 15,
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
                  onPressed: open,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Het emoji-vlakje van de kaart (licht): wit met inkrand, recht (de agenda
/// heeft zijn eigen scheve aftraptegels).
class _BoardEmoji extends StatelessWidget {
  const _BoardEmoji({required this.card, this.size = 44});

  final AgendaWrapped card;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
      ),
    ),
    child: ExcludeSemantics(
      child: Text(
        card.isWinter ? '❄️' : '🏁',
        style: TextStyle(fontSize: size / 2),
      ),
    ),
  );
}

/// Geopend: een rustige rij om terug te kijken, op het ritme van een agendarij.
class _OpenedRow extends StatelessWidget {
  const _OpenedRow({required this.card, required this.onOpen});

  final AgendaWrapped card;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    if (!AssistjeDesign.of(context).dark) {
      // Licht: een witte, tikbare stickerkaart (rand 1,5, schaduw 4).
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: AppCard(
          key: const ValueKey('agenda-wrapped-card'),
          padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
          onTap: onOpen,
          child: Row(
            children: [
              _BoardEmoji(card: card, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      card.title,
                      style: DesignType.wide(
                        fontSize: 14,
                        color: AssistjeDesign.ink,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.wrappedCardAgain,
                      style: TextStyle(fontSize: 13, color: t.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                PhosphorIconsBold.caretRight,
                size: 16,
                color: AssistjeDesign.ink,
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        key: const ValueKey('agenda-wrapped-card'),
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  child: ExcludeSemantics(
                    child: Text(
                      card.isWinter ? '❄️' : '🏁',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.title,
                        style: DesignType.wide(fontSize: 14, color: t.ink),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.wrappedCardAgain,
                        style: TextStyle(fontSize: 13, color: t.muted),
                      ),
                    ],
                  ),
                ),
                Icon(PhosphorIconsBold.caretRight, size: 16, color: t.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
