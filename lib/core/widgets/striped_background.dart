import 'package:flutter/material.dart';

import '../theme/assistje_tokens.dart';

/// De grond van het stickervel (stijl-kern, regel 1): effen warm grijs
/// (`sunken`), in het donker donkergroen. Geen maaibanen meer: rustiger, en
/// niet alleen voor voetbal.
///
/// Elke pagina krijgt hem via [StripedPageTransitionsBuilder] onder zich, en
/// de Scaffolds zijn doorzichtig. De grond ligt dus achter de scrollende
/// inhoud en staat vast aan het scherm.
class StripedBackground extends StatelessWidget {
  const StripedBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: const ValueKey('striped-background'),
      color: AssistjeTokens.of(context).sunken,
      child: child,
    );
  }
}

/// Legt [StripedBackground] onder elke pagina en laat de overgang zelf aan
/// [inner] over (Cupertino-veeg op iOS, fade op Android). Zo is elke pagina
/// tijdens de overgang dekkend, ook al is haar Scaffold doorzichtig.
class StripedPageTransitionsBuilder extends PageTransitionsBuilder {
  const StripedPageTransitionsBuilder(this.inner);

  final PageTransitionsBuilder inner;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      inner.delegatedTransition;

  @override
  Duration get transitionDuration => inner.transitionDuration;

  @override
  Duration get reverseTransitionDuration => inner.reverseTransitionDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => inner.buildTransitions(
    route,
    context,
    animation,
    secondaryAnimation,
    StripedBackground(child: child),
  );
}
