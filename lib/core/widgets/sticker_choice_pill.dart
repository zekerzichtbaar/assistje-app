import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

/// Een keuzepil (één uit een rij, of aan/uit): gekozen in de clubkleur met
/// contrastletter en plat, anders wit met een inkrand en een harde schaduw
/// van 2, zoals elke keuze in de app ("wat je nog kunt kiezen ligt op de
/// grond"). Donker: ongekozen een haarlijn, geen schaduw. Label in de smalle
/// Archivo.
class StickerChoicePill extends StatelessWidget {
  const StickerChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.selectedColor,
    this.selectedForeground,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  /// Overschrijft de clubkleur als vulling (bijv. een statuskleur). Nooit
  /// vol rood: geef dan een lichte tint met rode letters.
  final Color? selectedColor;
  final Color? selectedForeground;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final fill = selectedColor ?? t.primary;
    final fg = selected ? (selectedForeground ?? t.primaryContrast) : t.ink;
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // Tikvlak 44 pt hoog; de pil zelf 36.
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: onTap == null ? 0 : 4),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? fill : t.surface,
              borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
              // Licht: gekozen of niet, dezelfde rand, dus de pil verspringt
              // niet bij het kiezen.
              border: !design.dark
                  ? Border.all(
                      color: AssistjeDesign.ink,
                      width: AssistjeDesign.stickerBorder,
                    )
                  : (selected ? null : Border.all(color: t.line)),
              boxShadow: selected || onTap == null
                  ? const []
                  : design.shadow(StickerLift.dot),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width - 96,
              ),
              child: Text(
                label,
                style: DesignType.cond(
                  fontSize: 14,
                  color: fg,
                  height: 22 / 14,
                  letterSpacing: 14 * 0.04,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
