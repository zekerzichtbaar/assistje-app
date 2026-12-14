import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';

/// Zet [child] in het lichte thema, ook als de app donker is: voor de inhoud
/// van een sticker die in beide thema's dezelfde lichte kleur houdt (jouw gele
/// kaart, een veld in gras). Zo blijven de letters erop inkt. In licht doet
/// hij niets.
class Daylight extends StatelessWidget {
  const Daylight({super.key, required this.child, this.enabled = true});

  final Widget child;

  /// Uit voor een vlak dat nu géén lichte kleur heeft.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final day = enabled ? AssistjeDesign.of(context).daylight : null;
    // Altijd dezelfde boom, zodat aan/uit zetten geen state kost.
    return Theme(
      data: day ?? Theme.of(context),
      child: DefaultTextStyle.merge(
        style: day == null ? null : const TextStyle(color: AssistjeDesign.ink),
        child: child,
      ),
    );
  }
}
