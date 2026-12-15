import 'package:flutter/material.dart';

/// Terug met een veeg vanaf de linkerrand, zoals op iOS, voor schermen die
/// hun stappen binnen één route wisselen (aanmelden, meedoen). Er ligt dan
/// geen scherm onder, dus doet de router het niet zelf; Android heeft de
/// systeemterug (via `PopScope`).
class EdgeSwipeBack extends StatefulWidget {
  const EdgeSwipeBack({
    required this.enabled,
    required this.onBack,
    required this.child,
    this.swipeKey,
    super.key,
  });

  final bool enabled;
  final VoidCallback onBack;
  final Widget child;

  /// De key van het veegvlak (voor tests).
  final Key? swipeKey;

  /// Zo breed is de rand waar de veeg moet beginnen (binnen de 18 van de
  /// kaart, zodat velden en knoppen hun tik houden).
  static const double edge = 16;

  @override
  State<EdgeSwipeBack> createState() => _EdgeSwipeBackState();
}

class _EdgeSwipeBackState extends State<EdgeSwipeBack> {
  double _dx = 0;

  @override
  Widget build(BuildContext context) {
    final ios = Theme.of(context).platform == TargetPlatform.iOS;
    if (!widget.enabled || !ios) return widget.child;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: EdgeSwipeBack.edge,
          child: GestureDetector(
            key: widget.swipeKey,
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: (_) => _dx = 0,
            onHorizontalDragUpdate: (details) => _dx += details.delta.dx,
            onHorizontalDragEnd: (details) {
              if (_dx > 60 || (details.primaryVelocity ?? 0) > 400) {
                widget.onBack();
              }
            },
          ),
        ),
      ],
    );
  }
}
