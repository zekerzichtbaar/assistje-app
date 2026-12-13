import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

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

/// De schakelaar (`.sw`/`.kn` op het bord Profiel): een baan van 54×32 met
/// een inkrand van 1,5 (het bord zegt 2,5) en een wit bolletje van 23 met
/// dezelfde rand; aan = clubkleur, uit = crème (`#e9e4d2`). In het donker de baan van 48×28 die
/// hij was, zonder inkrand.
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
  static const Color offTrack = Color(0xFFE9E4D2);

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);
    final t = AssistjeTokens.of(context);
    final dark = design.dark;
    final enabled = onChanged != null;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 200);

    // Licht: 54×32, rand 1,5, bolletje 23. Donker: 48×28, rand 2
    // (onzichtbaar), bolletje 20. `inset` is de ruimte naast het bolletje;
    // boven en onder staat het in het midden.
    final width = dark ? 48.0 : 54.0;
    final height = dark ? 28.0 : 32.0;
    final edgeWidth = dark ? 2.0 : AssistjeDesign.stickerBorder;
    final knob = dark ? 20.0 : 23.0;
    final inset = dark ? 1.0 : 2.0;
    final edge = dark ? Colors.transparent : AssistjeDesign.ink;
    final off = dark ? t.line : offTrack;

    return Semantics(
      toggled: value,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => onChanged!(!value) : null,
        child: Padding(
          // 44 pt tikvlak rond de baan.
          padding: padding ?? EdgeInsets.symmetric(vertical: (44 - height) / 2),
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
                  padding: EdgeInsets.all(inset),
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
