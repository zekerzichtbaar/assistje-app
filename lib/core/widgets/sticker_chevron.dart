import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme/assistje_tokens.dart';

/// Het pijltje van een rij die iets opent: inkt, 14. Overal dit ene pijltje,
/// nooit een nagemaakt: het betekent "hierachter zit meer".
class StickerChevron extends StatelessWidget {
  const StickerChevron({super.key, this.color});

  /// Alleen op een gekleurd vlak (jouw gele rij): de inkt van dat vlak.
  final Color? color;

  @override
  Widget build(BuildContext context) => Icon(
    PhosphorIconsBold.caretRight,
    size: 14,
    color: color ?? AssistjeTokens.of(context).ink,
  );
}
