import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../event/presentation/widgets/event_sticker.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';

// De bouwstenen van het penaltybord, de klokbediening en de
// live-sheets (stickervel, `ontwerp/Main.dc.html`).

/// Groter dan dit (tekstschaal) zetten rijen hun delen onder elkaar.
bool liveStacked(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13;

/// Een crème paneel met inkrand, ronding 14, zonder schaduw: er staan
/// velden, uitleg of knoppen in, alleen wat erin staat is tikbaar (regel 2).
class LivePanel extends StatelessWidget {
  const LivePanel({super.key, required this.child, this.fill});

  final Widget child;

  /// Een andere soort dan crème: gras voor winst, roze voor verlies.
  final Color? fill;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: fill ?? AssistjeTokens.of(context).raised,
      borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
      border: Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
      ),
    ),
    child: child,
  );
}

/// Een kleine handeling die geen volle knop verdient ("Klok gelijkzetten",
/// "Laatste schot terug"): een witte sticker met schaduw 2, minstens 44
/// hoog en zo breed als zijn tekst, die bij grote tekst doorloopt in plaats
/// van af te kappen.
class LiveQuietSticker extends StatelessWidget {
  const LiveQuietSticker({
    super.key,
    required this.label,
    required this.onTap,
    this.danger = false,
    this.icon,
  });

  final String label;

  /// `null` = uitgeschakeld: plat en half doorzichtig.
  final VoidCallback? onTap;

  /// Weggooien: rode letters, nooit een rood vlak.
  final bool danger;

  /// Een pijltje achter de tekst.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final color = danger ? AssistjeDesign.of(context).danger : t.ink;
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1,
        child: EventChoiceSticker(
          onTap: onTap,
          lift: StickerLift.dot,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
              if (icon != null) ...[
                const SizedBox(width: 8),
                Icon(icon, size: 14, color: color),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Eén uit een rij (soort moment, kleur van de kaart): wit met schaduw 2,
/// gekozen zon-geel en plat, zoals `SettingsOptionTile`.
class LiveChoiceChip extends StatelessWidget {
  const LiveChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    inMutuallyExclusiveGroup: true,
    child: EventChoiceSticker(
      onTap: selected ? null : onTap,
      fill: selected ? AssistjeDesign.sun : null,
      radius: 22,
      lift: StickerLift.dot,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      constraints: const BoxConstraints(minHeight: 44),
      // Verticaal in het midden, maar zo smal als het label.
      child: Align(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            height: 1.25,
            fontWeight: FontWeight.w700,
            color: selected
                ? AssistjeDesign.ink
                : AssistjeTokens.of(context).ink,
          ),
        ),
      ),
    ),
  );
}

/// Het veld dat een spelerslijst opent: een witte sticker van minstens 48
/// met een pijltje; zolang er niemand gekozen is in `muted`.
class LivePickerSticker extends StatelessWidget {
  const LivePickerSticker({
    super.key,
    required this.text,
    required this.empty,
    required this.onTap,
  });

  final String text;
  final bool empty;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    child: Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: EventChoiceSticker(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                  color: empty
                      ? AssistjeTokens.of(context).muted
                      : AssistjeTokens.of(context).ink,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              PhosphorIconsBold.caretDown,
              size: 14,
              color: AssistjeTokens.of(context).ink,
            ),
          ],
        ),
      ),
    ),
  );
}

/// Een keuze in een [LiveOptionGroup].
typedef LiveOption = ({
  Key key,
  String label,
  bool selected,
  VoidCallback onTap,
});

/// Een groep keuzes in een sheet (veld, bank, alle spelers): een witte
/// sticker met schaduw 4 (elke rij is tikbaar) en stippellijnen ertussen;
/// de gekozen rij zon-geel met een vink. [title] als smalle kop erboven.
class LiveOptionGroup extends StatelessWidget {
  const LiveOptionGroup({super.key, required this.options, this.title});

  final List<LiveOption> options;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Semantics(header: true, child: SettingsFieldLabel(title)),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, option) in options.indexed) ...[
                if (i > 0) const StickerDivider(),
                _OptionRow(key: option.key, option: option),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({super.key, required this.option});

  final LiveOption option;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: option.selected,
    inMutuallyExclusiveGroup: true,
    child: Material(
      color: option.selected ? AssistjeDesign.sun : Colors.transparent,
      child: InkWell(
        onTap: option.onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    option.label,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.25,
                      fontWeight: FontWeight.w600,
                      color: option.selected
                          ? AssistjeDesign.ink
                          : AssistjeTokens.of(context).ink,
                    ),
                  ),
                ),
                if (option.selected) ...[
                  const SizedBox(width: 8),
                  Icon(
                    PhosphorIconsBold.check,
                    size: 16,
                    color: option.selected
                        ? AssistjeDesign.ink
                        : AssistjeTokens.of(context).ink,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
