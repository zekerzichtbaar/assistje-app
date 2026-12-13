import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'presenter.dart';

/// Daan met een tekstballon ernaast: de stem van de app (regel 6 van het
/// stickervel: "Daan praat, het systeem niet").
///
/// Zoals boven de sheet op het bord Afmelden en onder de lijst op het bord
/// Meldingen: een witte stickerballon (rand 2,5, ronding 18 met de hoek
/// naar Daan op 4, schaduw 3) die op zijn ooghoogte hangt, Daan rechts
/// ernaast. In het donker een vlakke ballon met een zachte lijn, zonder
/// schaduw.
class DaanBubble extends StatelessWidget {
  const DaanBubble({
    super.key,
    this.title,
    this.text,
    this.size = 80,
    this.alignment = MainAxisAlignment.center,
    this.textAlign = TextAlign.start,
  }) : assert(title != null || text != null);

  /// De vette regel (Figtree 700).
  final String? title;

  /// Een gewone regel eronder (of alleen deze).
  final String? text;

  /// Hoogte van Daan; de ballon hangt op 60 % daarvan (64 op 104 bij de
  /// sheet, 40 op 80 onder een lijst).
  final double size;

  final MainAxisAlignment alignment;
  final TextAlign textAlign;

  /// De ballonvorm: rond, behalve de hoek rechtsonder, die naar Daan wijst.
  static const BorderRadius radius = BorderRadius.only(
    topLeft: Radius.circular(18),
    topRight: Radius.circular(18),
    bottomLeft: Radius.circular(18),
    bottomRight: Radius.circular(4),
  );

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final dark = design.dark;
    final title = this.title;
    final text = this.text;
    // 15 bij de sheet, 14 bij een kleinere Daan onder een lijst.
    final fontSize = size >= 84 ? 15.0 : 14.0;

    final bubble = Container(
      key: const ValueKey('daan-bubble'),
      padding: size >= 84
          ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10)
          : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: dark ? t.surface : Colors.white,
        borderRadius: radius,
        border: Border.all(
          color: dark ? t.line : AssistjeDesign.ink,
          width: dark ? 1.5 : AssistjeDesign.stickerBorder,
        ),
        boxShadow: design.shadow(StickerLift.button),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: switch (textAlign) {
          TextAlign.center => CrossAxisAlignment.center,
          TextAlign.end || TextAlign.right => CrossAxisAlignment.end,
          _ => CrossAxisAlignment.start,
        },
        children: [
          if (title != null)
            Text(
              title,
              textAlign: textAlign,
              style: TextStyle(
                fontSize: fontSize,
                height: 1.3,
                fontWeight: FontWeight.w700,
                color: t.ink,
              ),
            ),
          if (text != null)
            Padding(
              padding: EdgeInsets.only(top: title == null ? 0 : 3),
              child: Text(
                text,
                textAlign: textAlign,
                style: title == null
                    ? TextStyle(
                        fontSize: fontSize,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: t.ink,
                      )
                    : TextStyle(
                        fontSize: fontSize - 1,
                        height: 1.4,
                        color: t.inkSoft,
                      ),
              ),
            ),
        ],
      ),
    );

    return Row(
      mainAxisAlignment: alignment,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
          child: Padding(
            // Op ooghoogte, niet bij de voeten.
            padding: EdgeInsets.only(bottom: (size * 0.6).roundToDouble()),
            child: bubble,
          ),
        ),
        SizedBox(width: size >= 84 ? 4 : 6),
        ExcludeSemantics(
          child: PresenterAvatar(
            key: const ValueKey('daan-bubble-daan'),
            presenter: Presenter.daan,
            size: size,
          ),
        ),
      ],
    );
  }
}
