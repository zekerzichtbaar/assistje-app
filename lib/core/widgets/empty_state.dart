import 'package:flutter/material.dart';

import 'app_icon.dart';
import 'daan_bubble.dart';
import 'glyph.dart';
import 'presenter.dart';

/// Standaard "leeg"-blok. Daan praat (regel 6 van het stickervel): titel en
/// toelichting staan in zijn tekstballon, de actie eronder; het [icon]/[glyph]
/// doet dan niet mee.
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
    this.presenter = Presenter.daan,
  });

  final IconData icon;

  /// Welke Daan er praat; zie [Presenter].
  final Presenter presenter;

  /// Getekend icoon; wint van [icon].
  final GlyphName? glyph;
  final String title;
  final String? description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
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
              presenter: presenter,
            ),
          ),
          if (action != null)
            Padding(padding: const EdgeInsets.only(top: 20), child: action),
        ],
      ),
    );
  }
}
