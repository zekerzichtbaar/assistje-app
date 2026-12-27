import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';

/// Tries again by itself for as long as [child] is on screen: first after 5
/// seconds and then less and less often, at most every 30.
class RetryWhileShown extends StatefulWidget {
  const RetryWhileShown({
    required this.onRetry,
    required this.child,
    super.key,
  });

  final Future<void> Function() onRetry;
  final Widget child;

  @override
  State<RetryWhileShown> createState() => _RetryWhileShownState();
}

class _RetryWhileShownState extends State<RetryWhileShown> {
  Timer? _timer;
  int _tries = 0;

  @override
  void initState() {
    super.initState();
    _plan();
  }

  void _plan() {
    _timer = Timer(Duration(seconds: min(30, 5 * ++_tries)), () async {
      await widget.onRetry();
      if (mounted) _plan();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
