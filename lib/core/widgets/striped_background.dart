import 'package:flutter/material.dart';

import '../theme/assistje_tokens.dart';

/// De grond van het stickervel (stijl-kern, regel 1): crème met vage,
/// gelijkmatige maaibanen van 32 breed (`repeating-linear-gradient(90deg,
/// #f6f1e1 0 32px, #f2ecda 32px 64px)`), in het donker hetzelfde veld in donkergroen.
///
/// Elke pagina krijgt hem via [StripedPageTransitionsBuilder] onder zich, en
/// de Scaffolds zijn doorzichtig. De banen liggen dus achter de
/// scrollende inhoud en staan vast aan het scherm.
class StripedBackground extends StatelessWidget {
  const StripedBackground({super.key, required this.child});

  final Widget child;

  /// De lichtere en de donkerdere baan.
  static const Color ground = Color(0xFFF6F1E1);
  static const Color stripe = Color(0xFFF2ECDA);

  /// Dezelfde twee banen in het donker.
  static const Color groundDark = Color(0xFF1D2B23);
  static const Color stripeDark = Color(0xFF213027);

  /// Breedte van één maaibaan.
  static const double bandWidth = 32;

  /// Alleen voor tests: effen in de donkerste baan in plaats van banen. De
  /// contrastmeting van de a11y-audit gaat uit van één achtergrondkleur; zo
  /// meet hij tegen het slechtste geval in plaats van twee banen te verwarren.
  @visibleForTesting
  static bool debugSolidGround = false;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return CustomPaint(
      key: const ValueKey('striped-background'),
      painter: _StripesPainter(
        ground: AssistjeTokens.of(context).sunken,
        stripe: dark ? stripeDark : stripe,
      ),
      child: child,
    );
  }
}

class _StripesPainter extends CustomPainter {
  const _StripesPainter({required this.ground, required this.stripe});

  final Color ground;
  final Color stripe;

  @override
  void paint(Canvas canvas, Size size) {
    if (StripedBackground.debugSolidGround) {
      canvas.drawRect(Offset.zero & size, Paint()..color = stripe);
      return;
    }
    canvas.drawRect(Offset.zero & size, Paint()..color = ground);
    final band2 = Paint()..color = stripe;
    const band = StripedBackground.bandWidth;
    for (var x = band; x < size.width; x += band * 2) {
      canvas.drawRect(Rect.fromLTWH(x, 0, band, size.height), band2);
    }
  }

  @override
  bool shouldRepaint(_StripesPainter oldDelegate) =>
      oldDelegate.ground != ground || oldDelegate.stripe != stripe;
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
