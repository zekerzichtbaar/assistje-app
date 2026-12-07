import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

/// Een aanvinkregel die de vormgeving volgt. Klassiek precies de
/// `CheckboxListTile.adaptive` van altijd; nieuwe stijl het vinkje van de
/// agenda: lichtgroen met inkrand en donkergroene vink, leeg een wit vakje
/// met haarlijn. Met [badge] een wit label met inkrand achter de titel.
///
/// Hoort eigenlijk in `lib/core/widgets`; staat hier zolang diensten, rad,
/// live en programma de enige gebruikers zijn.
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

  /// De titel als tekst, voor VoiceOver in de nieuwe stijl.
  final String? titleText;
  final String? badge;
  final bool dense;
  final EdgeInsetsGeometry? contentPadding;
  final ListTileControlAffinity controlAffinity;

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);
    final onChanged = this.onChanged;
    if (!design.isNext) {
      return CheckboxListTile.adaptive(
        value: value,
        onChanged: onChanged == null ? null : (v) => onChanged(v ?? false),
        controlAffinity: controlAffinity,
        dense: dense,
        contentPadding: contentPadding,
        title: title,
      );
    }
    final t = AssistjeTokens.of(context);
    final dark = design.dark;
    final enabled = onChanged != null;
    final box = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: value
            ? (dark ? const Color(0xFF143D2A) : AssistjeDesign.chosenPresent)
            : (dark ? Colors.transparent : t.surface),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: value
              ? (dark ? const Color(0xFF7EE3A8) : AssistjeDesign.ink)
              : t.line,
          width: value ? 2 : 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: value
          ? Icon(
              PhosphorIconsBold.check,
              size: 15,
              color: dark ? const Color(0xFF7EE3A8) : const Color(0xFF0D5C34),
            )
          : null,
    );
    final badge = this.badge;
    final label = Row(
      children: [
        Flexible(child: title),
        if (badge != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: dark ? t.raised : Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: dark ? t.lineSoft : AssistjeDesign.ink,
                width: 1.5,
                strokeAlign: BorderSide.strokeAlignOutside,
              ),
            ),
            child: Text(
              badge,
              style: DesignType.cond(fontSize: 11, height: 1.2, color: t.ink),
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
