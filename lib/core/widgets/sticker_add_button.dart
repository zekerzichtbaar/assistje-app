import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'haptics.dart';
import 'tap_area.dart';

/// De plusknop (`AddButton.tsx`): een rond stickertje van 40 pt in de clubkleur
/// met een inkrand en een harde schaduw die bij het indrukken wegvalt. Het
/// tikvlak is 44 pt.
class StickerAddButton extends StatefulWidget {
  const StickerAddButton({super.key, required this.label, required this.onTap});

  final String label;

  /// `null` = uitgeschakeld (half doorzichtig).
  final VoidCallback? onTap;

  @override
  State<StickerAddButton> createState() => _StickerAddButtonState();
}

class _StickerAddButtonState extends State<StickerAddButton> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final onTap = widget.onTap;
    final pressed = _pressed && onTap != null;
    final tap = onTap == null
        ? null
        : () {
            unawaited(Haptics.light());
            onTap();
          };

    return Semantics(
      container: true,
      button: true,
      enabled: tap != null,
      label: widget.label,
      onTap: tap,
      excludeSemantics: true,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: tap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Opacity(
            opacity: tap == null ? 0.5 : 1,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 90),
                width: 40,
                height: 40,
                transform: Matrix4.translationValues(0, pressed ? 2 : 0, 0),
                decoration: BoxDecoration(
                  color: t.primary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AssistjeDesign.ink,
                    width: AssistjeDesign.stickerBorder,
                  ),
                  boxShadow: pressed
                      ? const []
                      : design.shadow(StickerLift.button),
                ),
                alignment: Alignment.center,
                child: PhosphorIcon(
                  PhosphorIconsBold.plus,
                  size: 20,
                  color: t.primaryContrast,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
