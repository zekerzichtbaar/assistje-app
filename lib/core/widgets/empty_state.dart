import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'app_icon.dart';
import 'daan_bubble.dart';
import 'glyph.dart';
import 'status_colors.dart';

/// Standaard "leeg"-blok. In licht praat Daan (regel 6 van het stickervel):
/// titel en toelichting staan in zijn tekstballon, de actie eronder; het
/// [icon]/[glyph] doet dan niet mee. In donker de oude vorm
/// (`EmptyState.tsx`): duotone-icoon in een zacht afgerond vlak met
/// decoratieve stipjes, titel, toelichting en een optionele actie.
///
/// Geef een Phosphor-duotone-icoon mee, bijv. `PhosphorIconsDuotone.calendarBlank`.
///
/// Met een [glyph] (of een tekening die bij [icon] hoort, [glyphForIcon])
/// staat de getekende versie (46 px, in kleur) in het vlak in plaats van het
/// Phosphor-icoon, net als `glyph` in `EmptyState.tsx`; anders het [icon].
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.glyph,
    this.description,
    this.action,
  });

  final IconData icon;

  /// Getekend icoon; wint van [icon].
  final GlyphName? glyph;
  final String title;
  final String? description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    if (!dark) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: DaanBubble(
                key: const ValueKey('empty-state-daan'),
                title: title,
                text: description,
                size: 96,
              ),
            ),
            if (action != null)
              Padding(padding: const EdgeInsets.only(top: 20), child: action),
          ],
        ),
      );
    }
    // Zonder eigen glyph de getekende tegenhanger van [icon] (bijv. het
    // geschrokken gezichtje bij een fout).
    final drawn = glyph ?? glyphForIcon(icon);

    Widget dot(double size, Color color) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 56),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 80,
            height: 80,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: -24,
                  top: 8,
                  child: dot(
                    12,
                    StatusColors.emerald500.withValues(alpha: 0.2),
                  ),
                ),
                Positioned(
                  right: -28,
                  top: 24,
                  child: dot(8, StatusColors.amber200),
                ),
                Positioned(
                  left: -12,
                  bottom: -4,
                  child: dot(6, StatusColors.sky200),
                ),
                Positioned(
                  right: 8,
                  bottom: -12,
                  child: dot(10, StatusColors.rose500.withValues(alpha: 0.2)),
                ),
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      AssistjeTokens.radius3xl,
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [t.raised, t.surface, t.raised],
                    ),
                    border: Border.all(color: t.ink.withValues(alpha: 0.1)),
                    boxShadow: AssistjeTokens.shadowSm,
                  ),
                  alignment: Alignment.center,
                  child: drawn != null
                      ? Glyph(
                          drawn,
                          key: const ValueKey('empty-state-glyph'),
                          size: 46,
                        )
                      : PhosphorIcon(icon, size: 36, color: t.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: t.ink,
            ),
          ),
          if (description != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Text(
                  description!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, height: 1.6, color: t.muted),
                ),
              ),
            ),
          if (action != null)
            Padding(padding: const EdgeInsets.only(top: 20), child: action),
        ],
      ),
    );
  }
}
