import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

/// Een aanvinkregel met het vinkje van de agenda: lichtgroen met inkrand en
/// donkergroene vink, leeg een wit vakje met inkrand. Met [badge] een perzik
/// label (een gast) achter de titel.
class StickerCheckTile extends StatelessWidget {
  const StickerCheckTile({
    super.key,
    required this.value,
    required this.onChanged,
    required this.title,
    this.titleText,
    this.badge,
    this.dense = false,
    this.contentPadding,
    this.controlAffinity = ListTileControlAffinity.leading,
  });

  final bool value;

  /// `null` zet de regel uit.
  final ValueChanged<bool>? onChanged;
  final Widget title;

  /// De titel als tekst, voor VoiceOver.
  final String? titleText;
  final String? badge;

  /// Doet niets meer; weghalen zodra geen aanroeper hem nog meegeeft.
  final bool dense;
  final EdgeInsetsGeometry? contentPadding;
  final ListTileControlAffinity controlAffinity;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    final enabled = onChanged != null;
    final box = StickerCheckBox(value: value);
    final badge = this.badge;
    final label = Row(
      children: [
        Flexible(child: title),
        if (badge != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: AssistjeDesign.peach,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: AssistjeDesign.ink,
                width: 1.5,
                strokeAlign: BorderSide.strokeAlignOutside,
              ),
            ),
            child: Text(
              badge,
              style: DesignType.cond(
                fontSize: 11,
                height: 1.2,
                color: AssistjeDesign.ink,
              ),
            ),
          ),
        ],
      ],
    );
    final leading = controlAffinity != ListTileControlAffinity.trailing;
    return Semantics(
      checked: value,
      enabled: enabled,
      label: titleText == null
          ? null
          : (badge == null ? titleText : '$titleText, $badge'),
      excludeSemantics: titleText != null,
      // Leaving out the InkWell also leaves out its tap.
      onTap: titleText != null && enabled ? () => onChanged(!value) : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusLg),
        onTap: enabled ? () => onChanged(!value) : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding:
                contentPadding ??
                const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Opacity(
              opacity: enabled ? 1 : 0.55,
              child: Row(
                children: [
                  if (leading) ...[box, const SizedBox(width: 12)],
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: label,
                    ),
                  ),
                  if (!leading) ...[const SizedBox(width: 12), box],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The box itself, for a row that draws more than a title.
class StickerCheckBox extends StatelessWidget {
  const StickerCheckBox({super.key, required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 150),
    width: 26,
    height: 26,
    decoration: BoxDecoration(
      color: value
          ? AssistjeDesign.chosenPresent
          : AssistjeTokens.of(context).surface,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(
        color: value ? AssistjeDesign.ink : AssistjeDesign.of(context).boxEdge,
        width: value ? 2 : AssistjeDesign.stickerBorder,
      ),
    ),
    alignment: Alignment.center,
    child: value
        ? const Icon(
            PhosphorIconsBold.check,
            size: 15,
            color: AssistjeDesign.gainInk,
          )
        : null,
  );
}
