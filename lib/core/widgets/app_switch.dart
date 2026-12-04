import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

/// Een schakelaar die de vormgeving van het team volgt.
///
/// Klassiek: precies `Switch.adaptive` zoals de app hem altijd had (met de
/// [key] erop, zodat tests en schermlezers hem blijven vinden). Nieuwe stijl:
/// [StickerSwitch].
Widget appSwitch(
  BuildContext context, {
  Key? key,
  required bool value,
  required ValueChanged<bool>? onChanged,
  Color? activeTrackColor,
  EdgeInsetsGeometry? padding,
}) {
  if (!AssistjeDesign.isNextOf(context)) {
    return Switch.adaptive(
      key: key,
      value: value,
      onChanged: onChanged,
      activeTrackColor: activeTrackColor,
      padding: padding,
    );
  }
  return StickerSwitch(
    key: key,
    value: value,
    onChanged: onChanged,
    padding: padding,
  );
}

/// De schakelaar van de nieuwe stijl (`Toggle.tsx`): een baan van 48×28 met
/// een inkrand en een wit bolletje met dezelfde rand; aan = clubkleur, uit =
/// lichtgrijs. In het donker zonder inkrand.
class StickerSwitch extends StatelessWidget {
  const StickerSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.padding,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);
    final t = AssistjeTokens.of(context);
    final enabled = onChanged != null;
    final edge = design.dark ? Colors.transparent : AssistjeDesign.ink;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 200);

    return Semantics(
      toggled: value,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => onChanged!(!value) : null,
        child: Padding(
          // 44 pt tikvlak rond een baan van 28.
          padding: padding ?? const EdgeInsets.symmetric(vertical: 8),
          child: Opacity(
            opacity: enabled ? 1 : 0.5,
            child: AnimatedContainer(
              duration: duration,
              width: 48,
              height: 28,
              decoration: BoxDecoration(
                color: value ? t.primary : t.line,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: edge, width: 2),
              ),
              child: AnimatedAlign(
                duration: duration,
                curve: Curves.easeOut,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.all(1),
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: edge, width: 2),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
