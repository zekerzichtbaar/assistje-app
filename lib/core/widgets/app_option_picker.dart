import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'app_card.dart';
import 'app_icon.dart';
import 'app_sheet.dart';
import 'haptics.dart';

/// Eén keuze in een [AppOptionPicker].
class AppPickerOption<T> {
  const AppPickerOption({
    required this.value,
    required this.label,
    required this.key,
    this.section,
  });

  final T value;
  final String label;

  /// Kopje boven deze keuze (bijv. "Seizoen", "Vorm"); getoond bij de
  /// eerste keuze van een nieuwe groep.
  final String? section;

  /// Key van de rij in de sheet.
  final Key key;
}

/// Een kaartknop met de huidige keuze en een pijltje; opent een sheet met
/// alle keuzes (vinkje bij de huidige). Vervangt een horizontaal scrollende
/// rij pills: alles in één oogopslag, groot tikvlak, niets verstopt.
///
/// Met [chipLabel] is hij in licht een filterknop van het bord Stats: een
/// witte sticker van 40 hoog met alleen de keuze en een pijltje, zo breed als
/// zijn tekst (bedoeld voor een [Wrap]). Het tikvlak is 44 hoog.
class AppOptionPicker<T> extends StatelessWidget {
  const AppOptionPicker({
    super.key,
    required this.icon,
    required this.buttonLabel,
    required this.sheetTitle,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.enabled = true,
    this.chipLabel,
  });

  final IconData icon;

  /// Wat de knop toont, en wat VoiceOver voorleest (ook als filterknop).
  final String buttonLabel;

  /// De keuze alleen ("Heel seizoen"): maakt er in licht een filterknop van.
  final String? chipLabel;
  final String sheetTitle;
  final List<AppPickerOption<T>> options;
  final T? selected;
  final ValueChanged<T> onSelected;
  final bool enabled;

  Future<void> _open(BuildContext context) async {
    unawaited(Haptics.light());
    final chosen = await showAppSheet<(T,)>(
      context: context,
      title: sheetTitle,
      scrollable: true,
      builder: (sheetContext) {
        final t = AssistjeTokens.of(sheetContext);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, option) in options.indexed) ...[
              if (option.section != null &&
                  (i == 0 || options[i - 1].section != option.section))
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 12, bottom: 2),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      option.section!.toUpperCase(),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                        color: t.muted,
                      ),
                    ),
                  ),
                ),
              ListTile(
                key: option.key,
                contentPadding: EdgeInsets.zero,
                selected: option.value == selected,
                title: Text(
                  option.label,
                  style: TextStyle(
                    fontWeight: option.value == selected
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: t.ink,
                  ),
                ),
                trailing: option.value == selected
                    ? Icon(PhosphorIconsBold.check, color: t.primary, size: 18)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop((option.value,)),
              ),
            ],
            const SizedBox(height: 12),
          ],
        );
      },
    );
    // Een record, zodat `null` een geldige keuze is (wegtikken geeft null).
    if (chosen != null && chosen.$1 != selected) onSelected(chosen.$1);
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final chip = chipLabel;
    if (chip != null && !AssistjeDesign.of(context).dark) {
      return _FilterButton(
        label: chip,
        semanticsLabel: buttonLabel,
        onTap: enabled ? () => _open(context) : null,
      );
    }
    return Semantics(
      button: true,
      child: AppCard(
        // 12 pt boven/onder: samen ≥ 44 pt tikvlak.
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: enabled ? () => _open(context) : null,
        child: Row(
          children: [
            AppIcon(icon, size: 18, color: t.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                buttonLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: t.ink,
                ),
              ),
            ),
            Icon(PhosphorIconsBold.caretDown, size: 14, color: t.muted),
          ],
        ),
      ),
    );
  }
}

/// De filterknop van het bord Stats: wit, inkrand, ronding 12, schaduw 2,
/// Figtree 700 14 met een pijltje. Ingedrukt schuift hij in zijn schaduw.
class _FilterButton extends StatefulWidget {
  const _FilterButton({
    required this.label,
    required this.semanticsLabel,
    required this.onTap,
  });

  final String label;
  final String semanticsLabel;
  final VoidCallback? onTap;

  /// De hoogte van het vlak; het tikvlak eromheen is 44.
  static const double height = 40;
  static const double tapHeight = 44;

  @override
  State<_FilterButton> createState() => _FilterButtonState();
}

class _FilterButtonState extends State<_FilterButton> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);
    final enabled = widget.onTap != null;
    final pressed = _pressed && enabled;
    final offset = design.pressedOffset(StickerLift.dot);
    return Semantics(
      // Een eigen knoop, met de tikactie die `excludeSemantics` anders
      // weggooit.
      container: true,
      button: true,
      enabled: enabled,
      label: widget.semanticsLabel,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: widget.onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _FilterButton.tapHeight),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: AnimatedOpacity(
              opacity: enabled ? 1 : 0.4,
              duration: const Duration(milliseconds: 150),
              child: AnimatedContainer(
                key: const ValueKey('app-option-picker-chip'),
                duration: const Duration(milliseconds: 90),
                constraints: const BoxConstraints(
                  minHeight: _FilterButton.height,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                transform: pressed
                    ? Matrix4.translationValues(offset.dx, offset.dy, 0)
                    : Matrix4.identity(),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AssistjeDesign.ink,
                    width: AssistjeDesign.stickerBorder,
                  ),
                  boxShadow: pressed
                      ? const []
                      : design.shadow(StickerLift.dot),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AssistjeDesign.ink,
                          height: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      PhosphorIconsBold.caretDown,
                      size: 12,
                      color: AssistjeDesign.ink,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
