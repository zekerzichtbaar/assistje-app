import 'dart:async';

import 'package:flutter/material.dart';

/// A thin progress line that only shows when [active] lasts longer than
/// [delay]. A quick switch then shows nothing, a slow connection still gets
/// feedback. Always takes up [height], so the content below never jumps.
class LateProgress extends StatefulWidget {
  const LateProgress({super.key, required this.active});

  static const double height = 2;
  static const Duration delay = Duration(seconds: 1);

  final bool active;

  @override
  State<LateProgress> createState() => _LateProgressState();
}

class _LateProgressState extends State<LateProgress> {
  Timer? _timer;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) _start();
  }

  @override
  void didUpdateWidget(LateProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active == oldWidget.active) return;
    _timer?.cancel();
    _visible = false;
    if (widget.active) _start();
  }

  void _start() => _timer = Timer(LateProgress.delay, () {
    setState(() => _visible = true);
  });

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: LateProgress.height,
    child: _visible
        ? const LinearProgressIndicator(minHeight: LateProgress.height)
        : null,
  );
}
