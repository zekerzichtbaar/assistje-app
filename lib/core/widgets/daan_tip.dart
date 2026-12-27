import 'package:flutter/material.dart';

import 'app_buttons.dart';
import 'daan_bubble.dart';
import 'tap_area.dart';

/// Een eenmalige Daan-tip op een scherm: Daan legt in zijn ballon iets uit,
/// met eronder een kleine knop om hem weg te doen ([dismissLabel], meestal
/// "Begrepen"). Een tik op de tip zelf sluit hem ook ([onDismiss]).
///
/// Zoals bij de eerste activiteit in de agenda en bij het eerste bezoek aan
/// boetes en opstelling. Het scherm zelf onthoudt dat hij gezien is.
class DaanTip extends StatelessWidget {
  const DaanTip({
    required this.text,
    required this.dismissLabel,
    required this.onDismiss,
    this.title,
    this.bubbleKey,
    this.dismissKey,
    super.key,
  });

  /// De vette regel in de ballon (optioneel).
  final String? title;

  /// De uitleg.
  final String text;

  final String dismissLabel;
  final VoidCallback onDismiss;

  /// Keys voor de ballon en de knop (tests).
  final Key? bubbleKey;
  final Key? dismissKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // De hele tip is tikbaar; VoiceOver leest eerst Daan en dan de
        // knop, dus de ballon zelf is geen extra knop.
        TapArea(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onDismiss,
          // On its own for a screen reader, else it becomes part of the
          // button of the card underneath.
          child: Semantics(
            container: true,
            child: DaanBubble(
              key: bubbleKey,
              title: title,
              text: text,
              size: 72,
              alignment: MainAxisAlignment.end,
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: SecondaryButton(
            key: dismissKey,
            label: dismissLabel,
            size: AppButtonSize.sm,
            onPressed: onDismiss,
          ),
        ),
      ],
    );
  }
}
