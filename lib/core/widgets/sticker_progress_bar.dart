import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

/// Een voortgangsbalk die de vormgeving volgt. Klassiek: de dunne
/// `LinearProgressIndicator` van altijd. Nieuwe stijl: een witte baan met
/// inkrand en een vulling in de clubkleur, zoals de opkomstbalk in de
/// agenda (in het donker zonder inkrand).
///
/// Hoort eigenlijk in `lib/core/widgets`; staat hier zolang onboarding de
/// enige gebruiker is.
class StickerProgressBar extends StatelessWidget {
  const StickerProgressBar({super.key, required this.value});

  /// 0..1.
  final double value;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final v = value.clamp(0.0, 1.0);
    if (!design.isNext) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: LinearProgressIndicator(
          value: v,
          minHeight: 4,
          backgroundColor: t.raised,
          color: t.primary,
        ),
      );
    }
    return Semantics(
      value: '${(v * 100).round()}%',
      child: Container(
        height: 10,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: design.dark ? t.raised : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: design.dark ? t.lineSoft : AssistjeDesign.ink,
            width: 1.5,
          ),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: v,
            heightFactor: 1,
            child: ColoredBox(color: t.primary),
          ),
        ),
      ),
    );
  }
}
