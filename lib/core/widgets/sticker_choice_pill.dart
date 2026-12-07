import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'widgets.dart';

/// Een keuzepil (één uit een rij, of aan/uit) die in beide stijlen klopt.
///
/// Nieuwe stijl: gekozen zoals de actieve dashboardpil (clubkleur met
/// contrastletter, inkrand en harde schaduw), anders wit met een dunne lijn,
/// label in de smalle Archivo. Klassiek: gewoon [AppPill].
///
/// Hoort eigenlijk in `core/widgets` (als nieuwe-stijltak van [AppPill]);
/// staat hier tot dat samengevoegd is.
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

  /// Overschrijft de clubkleur als vulling (bijv. een statuskleur). In de
  /// nieuwe stijl nooit vol rood: geef dan een lichte tint met rode letters.
  final Color? selectedColor;
  final Color? selectedForeground;

  @override
  Widget build(BuildContext context) {
    if (!AssistjeDesign.isNextOf(context)) {
      return AppPill(
        label: label,
        selected: selected,
        onTap: onTap,
        selectedColor: selectedColor,
        selectedForeground: selectedForeground,
      );
    }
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
              border: selected
                  ? (design.dark
                        ? null
                        : Border.all(
                            color: AssistjeDesign.ink,
                            width: AssistjeDesign.stickerBorder,
                          ))
                  : Border.all(color: t.line),
              boxShadow: selected ? design.hardShadow : null,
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
