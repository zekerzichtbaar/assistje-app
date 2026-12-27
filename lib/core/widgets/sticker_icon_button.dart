import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'haptics.dart';
import 'tap_area.dart';

/// De icoonknop van de borden (`.ib`): 44×44, wit, inkrand 2,5, ronding 14
/// en de knopschaduw van 3. Ingedrukt schuift hij in zijn schaduw. Met
/// [badge] > 0 hangt rechtsboven een koraal stickertje met het aantal
/// ("9+" boven de 9), zoals de bel op het bord Agenda.
class StickerIconButton extends StatefulWidget {
  const StickerIconButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.badge = 0,
    this.tapKey,
    this.badgeKey,
    this.haptic = true,
  });

  /// Wat VoiceOver voorleest; het icoon zelf zegt niets.
  final String label;
  final Widget icon;

  /// `null` = uitgeschakeld (half doorzichtig).
  final VoidCallback? onTap;
  final int badge;

  /// De key op het tikvlak, voor tests die erop tikken.
  final Key? tapKey;
  final Key? badgeKey;

  /// Een licht tikje bij het tikken.
  final bool haptic;

  /// De maat van de knop: ook zijn tikvlak.
  static const double size = 44;

  @override
  State<StickerIconButton> createState() => _StickerIconButtonState();
}

class _StickerIconButtonState extends State<StickerIconButton> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);

    final enabled = widget.onTap != null;

    final face = Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        widget.icon,
        if (widget.badge > 0)
          Positioned(
            // Het stickertje steekt buiten de knop (`top/right -9`).
            top: -9,
            right: -9,
            child: _Badge(key: widget.badgeKey, count: widget.badge),
          ),
      ],
    );

    final Widget surface;
    final pressed = _pressed && enabled;
    final offset = design.pressedOffset(StickerLift.button);
    surface = AnimatedContainer(
      duration: const Duration(milliseconds: 90),
      width: StickerIconButton.size,
      height: StickerIconButton.size,
      transform: pressed
          ? Matrix4.translationValues(offset.dx, offset.dy, 0)
          : Matrix4.identity(),
      decoration: BoxDecoration(
        color: design.chip,
        borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
        boxShadow: pressed ? const [] : design.shadow(StickerLift.button),
      ),
      child: face,
    );

    void tap() {
      if (widget.haptic) unawaited(Haptics.light());
      widget.onTap?.call();
    }

    return Semantics(
      // Een eigen knoop, ook in een tikbare kaart; `excludeSemantics` gooit de
      // tikactie van de GestureDetector weg, dus die staat er hier bij.
      container: true,
      button: true,
      enabled: enabled,
      label: widget.label,
      onTap: enabled ? tap : null,
      excludeSemantics: true,
      child: TapArea(
        key: widget.tapKey,
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: enabled ? tap : null,
        child: AnimatedOpacity(
          opacity: enabled ? 1 : 0.4,
          duration: const Duration(milliseconds: 150),
          child: surface,
        ),
      ),
    );
  }
}

/// Het aantal op de knop: koraal met inkrand en Archivo Black 11
/// (20 hoog).
class _Badge extends StatelessWidget {
  const _Badge({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final text = count > 9 ? '9+' : '$count';
    return MediaQuery.withNoTextScaling(
      child: Container(
        constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AssistjeDesign.badge,
          borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
          border: Border.all(color: AssistjeDesign.ink, width: 2),
        ),
        child: Text(
          text,
          style: DesignType.wide(
            fontSize: 11,
            height: 1,
            color: AssistjeDesign.ink,
          ),
        ),
      ),
    );
  }
}
