import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'tap_area.dart';

/// Een schakelaar: [StickerSwitch], met de [key] erop zodat tests en
/// schermlezers hem vinden.
///
/// [activeTrackColor] doet niets meer (de baan is aan altijd de clubkleur);
/// weghalen zodra geen aanroeper hem nog meegeeft.
Widget appSwitch(
  BuildContext context, {
  Key? key,
  required bool value,
  required ValueChanged<bool>? onChanged,
  Color? activeTrackColor,
  EdgeInsetsGeometry? padding,
}) => StickerSwitch(
  key: key,
  value: value,
  onChanged: onChanged,
  padding: padding,
);

/// A row with a switch: tapping the text beside it works too. The switch stays
/// the one control a screen reader and a keyboard find.
class SwitchRowTap extends StatelessWidget {
  const SwitchRowTap({super.key, required this.onTap, required this.child});

  /// `null` = the switch is off limits.
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTap: onTap,
    child: child,
  );
}

/// De schakelaar (`.sw`/`.kn` op het bord Profiel): een baan van 54×32 met een
/// inkrand van 1,5 (het bord zegt 2,5) en een wit bolletje van 23 met dezelfde
/// rand; aan = clubkleur, uit = warm grijs (`#e5e1d8`).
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

  /// De uit-baan van het bord.
  static const Color offTrack = Color(0xFFE5E1D8);

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);

    final enabled = onChanged != null;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 200);

    // 54×32, rand 1,5, bolletje 23.
    const width = 54.0;
    const height = 32.0;
    const edgeWidth = AssistjeDesign.stickerBorder;
    const knob = 23.0;
    const inset = 2.0;
    const edge = AssistjeDesign.ink;
    final off = AssistjeDesign.of(context).dark ? t.sunken : offTrack;

    return Semantics(
      toggled: value,
      enabled: enabled,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => onChanged!(!value) : null,
        child: Padding(
          // 44 pt tikvlak rond de baan.
          padding:
              padding ??
              const EdgeInsets.symmetric(vertical: (44 - height) / 2),
          child: Opacity(
            opacity: enabled ? 1 : 0.5,
            child: AnimatedContainer(
              key: const ValueKey('sticker-switch-track'),
              duration: duration,
              width: width,
              height: height,
              decoration: BoxDecoration(
                color: value ? t.primary : off,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: edge, width: edgeWidth),
              ),
              child: AnimatedAlign(
                duration: duration,
                curve: Curves.easeOut,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.all(inset),
                  child: Container(
                    key: const ValueKey('sticker-switch-knob'),
                    width: knob,
                    height: knob,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: edge, width: edgeWidth),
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
