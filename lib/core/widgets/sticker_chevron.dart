import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme/assistje_tokens.dart';

/// Het pijltje van een rij die iets opent: inkt, 14.
class StickerChevron extends StatelessWidget {
  const StickerChevron({super.key});

  @override
  Widget build(BuildContext context) => Icon(
    PhosphorIconsBold.caretRight,
    size: 14,
    color: AssistjeTokens.of(context).ink,
  );
}
