import 'package:flutter/material.dart';

/// An [InkWell] that tells a screen reader it is a button. A bare InkWell only
/// says it can be tapped, so VoiceOver reads the row as plain text.
class TapInk extends StatelessWidget {
  const TapInk({
    super.key,
    required this.onTap,
    required this.child,
    this.borderRadius,
    this.highlightColor,
    this.onHighlightChanged,
  });

  final VoidCallback? onTap;
  final Widget child;
  final BorderRadius? borderRadius;
  final Color? highlightColor;
  final ValueChanged<bool>? onHighlightChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    // Its own node, never one with the text above it.
    container: true,
    button: onTap != null,
    child: InkWell(
      onTap: onTap,
      borderRadius: borderRadius,
      highlightColor: highlightColor,
      onHighlightChanged: onHighlightChanged,
      child: child,
    ),
  );
}
