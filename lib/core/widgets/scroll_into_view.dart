import 'package:flutter/widgets.dart';

import 'haptics.dart';

/// Scrolls up to [child] when it appears above the visible part. For an error
/// at the top of a form: the button is at the bottom, so without this a failed
/// save on a small phone looks like nothing happened.
class ScrollIntoView extends StatefulWidget {
  const ScrollIntoView({super.key, required this.child});

  final Widget child;

  @override
  State<ScrollIntoView> createState() => _ScrollIntoViewState();
}

class _ScrollIntoViewState extends State<ScrollIntoView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Brings the first missing choice into view: on a small phone the names and
/// types are above the fold when you tap the button.
void showFirstFormError(GlobalKey key, {double alignment = 0.7}) =>
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = key.currentContext;
      if (target == null || !target.mounted) return;
      Haptics.error();
      Scrollable.ensureVisible(
        target,
        alignment: alignment,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });

/// A counter that only shows up when the limit comes near: otherwise typing
/// just stops without a word.
Widget? nearLimitCounter(
  BuildContext context, {
  required int currentLength,
  required int? maxLength,
  required bool isFocused,
}) => maxLength == null || currentLength < maxLength * 0.8
    ? null
    : Text('$currentLength/$maxLength');
