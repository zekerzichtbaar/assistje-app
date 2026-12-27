import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

/// A [GestureDetector] for a control: also reachable with the Tab key of a
/// hardware keyboard, with a thick ring around it, and pressed with space or
/// enter. On touch nothing changes.
class TapArea extends StatefulWidget {
  const TapArea({
    super.key,
    required this.child,
    this.onTap,
    this.onTapDown,
    this.onTapUp,
    this.onTapCancel,
    this.onLongPress,
    this.behavior,
    this.excludeFromSemantics = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final GestureTapDownCallback? onTapDown;
  final GestureTapUpCallback? onTapUp;
  final VoidCallback? onTapCancel;
  final VoidCallback? onLongPress;
  final HitTestBehavior? behavior;
  final bool excludeFromSemantics;

  @override
  State<TapArea> createState() => _TapAreaState();
}

/// Skipped while someone uses touch, so "next" on the on-screen keyboard still
/// goes to the next field and not to a button in between.
class _HardwareKeyboardNode extends FocusNode {
  @override
  bool get skipTraversal =>
      FocusManager.instance.highlightMode == FocusHighlightMode.touch ||
      super.skipTraversal;
}

class _TapAreaState extends State<TapArea> {
  final _node = _HardwareKeyboardNode();
  bool _focused = false;

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
    focusNode: _node,
    enabled: widget.onTap != null,
    // The caller already says what this is; a second focus node in the
    // semantics tree would split the label from the action.
    includeFocusSemantics: false,
    actions: {
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) => widget.onTap?.call(),
      ),
    },
    onShowFocusHighlight: (value) => setState(() => _focused = value),
    child: CustomPaint(
      foregroundPainter: _focused
          ? _FocusRing(AssistjeTokens.of(context).ink)
          : null,
      child: GestureDetector(
        behavior: widget.behavior,
        excludeFromSemantics: widget.excludeFromSemantics,
        onTap: widget.onTap,
        onTapDown: widget.onTapDown,
        onTapUp: widget.onTapUp,
        onTapCancel: widget.onTapCancel,
        onLongPress: widget.onLongPress,
        child: widget.child,
      ),
    ),
  );
}

/// Just outside the control, so it is also visible around a white button with
/// an ink border.
class _FocusRing extends CustomPainter {
  const _FocusRing(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      (Offset.zero & size).inflate(3),
      const Radius.circular(AssistjeDesign.buttonRadius + 3),
    ),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3,
  );

  @override
  bool shouldRepaint(_FocusRing old) => old.color != color;
}
