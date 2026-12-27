import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

/// Ronde avatar (`Avatar.tsx`): initialen op `raised`, met de foto eroverheen
/// zodra die geladen is. Faalt de foto, dan blijven de initialen staan.
///
/// Overal dezelfde inktrand en letter; een andere [ring] alleen als die iets
/// betekent (jouw stem), en optioneel een
/// [statusColor]-stip rechtsonder.
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = 40,
    this.ring,
    this.ringWidth = AssistjeDesign.stickerBorder,
    this.statusColor,
    this.shirtNumber,
    this.background,
    this.labelled = false,
  });

  /// Whether a screen reader reads [name]. Off, because the name is nearly
  /// always next to the picture already and would sound twice.
  final bool labelled;

  final String name;
  final String? imageUrl;

  /// Diameter. PWA-maten: xs 24, sm 32, smd 36, md 40, lg 56, xl 80.
  final double size;
  final Color? ring;
  final double ringWidth;
  final Color? statusColor;

  /// The shirt number as a [ShirtBadge] on the picture.
  final int? shirtNumber;

  /// Het vlak achter de initialen; standaard `raised` (een soortkleur, zoals de
  /// lila en ijsblauwe rondjes op het bord Stats).
  final Color? background;

  /// Max. twee initialen uit de eerste twee woorden, in hoofdletters; `?` als
  /// er niets bruikbaars is.
  static String initialsOf(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final out = parts.take(2).map((p) => p.characters.first).join();
    return out.isEmpty ? '?' : out.toUpperCase();
  }

  double get _fontSize {
    if (size <= 24) return 9;
    if (size <= 36) return 11;
    if (size <= 40) return 12;
    if (size <= 48) return 14;
    if (size <= 56) return 16;
    return 18;
  }

  /// The initials never sound: "S S" says nothing.
  Widget _semantics(Widget child) => Semantics(
    label: labelled ? name : null,
    child: ExcludeSemantics(child: child),
  );

  @override
  Widget build(BuildContext context) {
    final number = shirtNumber;
    if (number == null) return _picture(context);
    final badge = (size * 0.45).clamp(16, 24).toDouble();
    final grown = ShirtBadge.sideOf(context, badge) - badge;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _picture(context),
        Positioned(
          // With large text the badge grows outwards, not over the initials.
          left: -4 - grown / 2,
          top: -4 - grown / 2,
          child: ShirtBadge(number: number, size: badge),
        ),
      ],
    );
  }

  Widget _picture(BuildContext context) {
    final t = AssistjeTokens.of(context);

    final url = imageUrl;
    final initials = Text(
      initialsOf(name),
      // Next to a shirt number the initials keep their size: grown, they end up
      // underneath it. The name itself is beside the picture and does grow.
      textScaler: shirtNumber == null ? null : TextScaler.noScaling,
      style: DesignType.wide(
        fontSize: _fontSize,
        // The disc stays light in dark mode only when a fill was given.
        color: background == null ? t.ink : AssistjeDesign.ink,
      ),
    );

    final circle = Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: background ?? t.raised,
        shape: BoxShape.circle,
        boxShadow: AssistjeTokens.shadowSm,
        border: Border.all(
          color: ring ?? AssistjeDesign.ink,
          width: ringWidth,
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            // Bij grote tekst krimpen de initialen tot ze in het rondje passen;
            // de marge houdt ze uit de ronding.
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: size * 0.1),
              child: FittedBox(fit: BoxFit.scaleDown, child: initials),
            ),
          ),
          if (url != null && url.isNotEmpty)
            Image.network(
              url,
              fit: BoxFit.cover,
              // Decoderen op de getoonde maat, niet de volle foto: scheelt
              // geheugen en haperingen in lange lijsten (bank, opkomst).
              cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                  .ceil(),
              excludeFromSemantics: true,
              frameBuilder: (context, child, frame, sync) {
                if (sync) return child;
                return AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: child,
                );
              },
              errorBuilder: (context, error, stack) => const SizedBox.shrink(),
            ),
        ],
      ),
    );

    final dot = statusColor;
    if (dot == null) return _semantics(circle);

    final dotSize = (size * 0.28).clamp(8.0, 16.0);
    return _semantics(
      SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            circle,
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                key: const ValueKey('app-avatar-status'),
                width: dotSize,
                height: dotSize,
                decoration: BoxDecoration(
                  color: dot,
                  shape: BoxShape.circle,
                  border: Border.all(color: t.surface, width: 2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rond rugnummer-label (linksboven op een kaart of foto).
class ShirtBadge extends StatelessWidget {
  const ShirtBadge({super.key, required this.number, this.size = 20});

  final int number;
  final double size;

  /// Grows with the text, up to half as big again.
  static double sideOf(BuildContext context, double size) =>
      size * (MediaQuery.textScalerOf(context).scale(10) / 10).clamp(1, 1.5);

  @override
  Widget build(BuildContext context) {
    // A long number shrinks instead of losing a digit.
    final side = sideOf(context, size);
    // Een stickertje met inkrand, zoals de labels op het veld.
    return Container(
      width: side,
      height: side,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: AssistjeDesign.ink, width: 1.5),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '$number',
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: AssistjeDesign.ink,
            height: 1,
          ),
        ),
      ),
    );
  }
}
