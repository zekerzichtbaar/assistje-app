import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'tap_area.dart';

/// Een keuzepil (één uit een rij, of aan/uit): gekozen zon-geel en
/// plat, anders wit met een inkrand en een harde schaduw van
/// 2, zoals elke keuze in de app ("wat je nog kunt kiezen ligt op de grond").
/// Label in de smalle Archivo.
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

  /// Overschrijft het geel als vulling (bijv. een statuskleur). Nooit
  /// vol rood: geef dan een lichte tint met rode letters.
  final Color? selectedColor;
  final Color? selectedForeground;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final fill = selectedColor ?? AssistjeDesign.sun;
    final fg = selected ? (selectedForeground ?? AssistjeDesign.ink) : t.ink;
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: TapArea(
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
              // Gekozen of niet, dezelfde rand, dus de pil verspringt niet bij
              // het kiezen.
              border: Border.all(
                color: AssistjeDesign.ink,
                width: AssistjeDesign.stickerBorder,
              ),
              boxShadow: selected || onTap == null
                  ? const []
                  : design.shadow(StickerLift.dot),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width - 96,
              ),
              // Fades along with the fill: white letters at once would be
              // unreadable on a pill that is still white.
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: fg),
                duration: const Duration(milliseconds: 150),
                builder: (context, color, _) => Text(
                  label,
                  style: DesignType.cond(
                    fontSize: 14,
                    color: color ?? fg,
                    height: 22 / 14,
                    letterSpacing: 14 * 0.04,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
