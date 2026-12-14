import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../event/presentation/widgets/event_sticker.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';

/// De tekst bij een mislukte aanroep: Laravels `message` als die er is (ook
/// de demo-403), anders een algemene melding.
String scheduleErrorText(AppLocalizations l10n, Object? error) =>
    switch (error) {
      NetworkException() => l10n.errorNetwork,
      final ApiException e when e.message != null => e.message!,
      _ => l10n.errorGeneric,
    };

/// Toont een fouttoast (met trilling).
void showScheduleError(BuildContext context, String title, Object? error) {
  final l10n = AppLocalizations.of(context);
  Haptics.error();
  showAppToast(
    context,
    title: title,
    message: scheduleErrorText(l10n, error),
    variant: AppToastVariant.error,
    closeLabel: l10n.close,
  );
}

/// Toont een succestoast (met trilling).
void showScheduleSuccess(BuildContext context, String title) {
  Haptics.success();
  showAppToast(
    context,
    title: title,
    closeLabel: AppLocalizations.of(context).close,
  );
}

/// Vraagt bevestiging; `true` als bevestigd.
Future<bool> confirmSchedule(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final l10n = AppLocalizations.of(context);
  return showConfirmDialog(
    context,
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    cancelLabel: l10n.scheduleConfirmBack,
    destructive: destructive,
    cancelKey: const ValueKey('schedule-confirm-back'),
    confirmKey: const ValueKey('schedule-confirm-ok'),
  );
}

/// Label boven een veld. Smalle hoofdletters in inkt ([SettingsFieldLabel]).
class ScheduleFieldLabel extends StatelessWidget {
  const ScheduleFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return SettingsFieldLabel(text);
  }
}

/// Een veldfout onder een veld.
class ScheduleFieldError extends StatelessWidget {
  const ScheduleFieldError(this.text, {super.key});

  final String? text;

  @override
  Widget build(BuildContext context) {
    final text = this.text;
    if (text == null) return const SizedBox.shrink();
    return SettingsHint(text, error: true);
  }
}

/// Een tikbaar veld (datum of tijd) met icoon, waarde of placeholder, en
/// optioneel een wisknop.
///
/// Een witte sticker met schaduw 3 (tikbaar), minstens 50 hoog; de waarde loopt
/// bij grote tekst door in plaats van af te kappen.
class SchedulePickerField extends StatelessWidget {
  const SchedulePickerField({
    super.key,
    required this.label,
    required this.icon,
    required this.value,
    required this.placeholder,
    required this.onTap,
    this.onClear,
    this.clearLabel,
    this.error,
  });

  final String label;
  final IconData icon;
  final String? value;
  final String placeholder;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final String? clearLabel;
  final String? error;

  /// Sleutel van de wisknop: `<sleutel van het veld>-clear`.
  Key? get _clearKey => key is ValueKey<String>
      ? ValueKey('${(key! as ValueKey<String>).value}-clear')
      : null;

  Widget _board(AssistjeTokens t) {
    final value = this.value;
    final clear = value == null ? null : onClear;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScheduleFieldLabel(label),
        Semantics(
          button: true,
          enabled: onTap != null,
          label: label,
          value: value,
          child: EventChoiceSticker(
            onTap: onTap,
            // Zo hoog als een tekstveld ernaast.
            constraints: const BoxConstraints(minHeight: 50),
            padding: EdgeInsets.fromLTRB(12, 0, clear != null ? 0 : 12, 0),
            child: Row(
              children: [
                Icon(icon, size: 20, color: t.ink),
                const SizedBox(width: 10),
                Expanded(
                  child: ExcludeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        value ?? placeholder,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.25,
                          fontWeight: FontWeight.w600,
                          color: value == null ? t.muted : t.ink,
                        ),
                      ),
                    ),
                  ),
                ),
                if (clear != null)
                  IconButton(
                    key: _clearKey,
                    tooltip: clearLabel,
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: clear,
                    constraints: const BoxConstraints.tightFor(
                      width: 44,
                      height: 44,
                    ),
                    padding: EdgeInsets.zero,
                    icon: Icon(PhosphorIconsBold.x, size: 14, color: t.ink),
                  ),
              ],
            ),
          ),
        ),
        ScheduleFieldError(error),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return _board(t);
  }
}

/// Eén knop in een [ScheduleSegmented].
class ScheduleSegment<T> {
  const ScheduleSegment({required this.value, required this.label, this.glyph});

  final T value;
  final String label;

  /// De tekening voor het label.
  final GlyphName? glyph;
}

/// Knoppen naast elkaar waarvan er één aan staat (type, thuis/uit, soort).
/// Sleutel per knop: `<keyPrefix>-<value>`.
///
/// Stickers met schaduw 2, de gekozen zon-geel en plat. Even breed naast elkaar
/// als elk label op één regel past, anders zo breed als hun label en doorlopend
/// naar een volgende regel.
class ScheduleSegmented<T> extends StatelessWidget {
  const ScheduleSegmented({
    super.key,
    required this.keyPrefix,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.keyOf,
  });

  final String keyPrefix;
  final List<ScheduleSegment<T>> segments;
  final T selected;
  final ValueChanged<T>? onChanged;

  /// Hoe een waarde in de sleutel komt (standaard `toString()`).
  final String Function(T value)? keyOf;

  static const double _gap = 8;

  Widget _board(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final equal =
          (constraints.maxWidth - _gap * (segments.length - 1)) /
          segments.length;
      final fits = segments.every(
        (s) => _BoardSegment.widthOf(context, s.label) <= equal,
      );
      Widget button(ScheduleSegment<T> segment) {
        final selected = segment.value == this.selected;
        return _BoardSegment(
          key: ValueKey(
            '$keyPrefix-${keyOf?.call(segment.value) ?? segment.value}',
          ),
          label: segment.label,
          glyph: segment.glyph,
          selected: selected,
          tile: fits,
          onTap: onChanged == null || selected
              ? null
              : () {
                  Haptics.selection();
                  onChanged!(segment.value);
                },
        );
      }

      if (!fits) {
        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [for (final s in segments) button(s)],
        );
      }
      return Row(
        children: [
          for (final (index, segment) in segments.indexed) ...[
            if (index > 0) const SizedBox(width: _gap),
            Expanded(child: button(segment)),
          ],
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    return _board(context);
  }
}

/// Eén keuze: gekozen zon-geel en plat, anders wit met schaduw 2, minstens 44
/// hoog. Als [tile] staat de tekening boven het label.
class _BoardSegment extends StatelessWidget {
  const _BoardSegment({
    super.key,
    required this.label,
    required this.glyph,
    required this.selected,
    required this.tile,
    required this.onTap,
  });

  final String label;
  final GlyphName? glyph;
  final bool selected;
  final bool tile;
  final VoidCallback? onTap;

  static const TextStyle _style = TextStyle(
    fontSize: 14,
    height: 1.25,
    fontWeight: FontWeight.w700,
  );

  static double _padding(bool tile) => tile ? 6 : 12;

  /// De breedte die de tegel met [label] op één regel nodig heeft.
  static double widthOf(BuildContext context, String label) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: DefaultTextStyle.of(context).style.merge(_style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    // Een pixel speling voor afronding.
    return width + 2 * (_padding(true) + AssistjeDesign.stickerBorder) + 1;
  }

  @override
  Widget build(BuildContext context) {
    final glyph = this.glyph;
    final text = Text(
      label,
      textAlign: TextAlign.center,
      style: _style.copyWith(
        color: selected ? AssistjeDesign.ink : AssistjeTokens.of(context).ink,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: EventChoiceSticker(
        onTap: onTap,
        fill: selected ? AssistjeDesign.sun : null,
        lift: StickerLift.dot,
        constraints: const BoxConstraints(minHeight: 44),
        padding: EdgeInsets.symmetric(horizontal: _padding(tile), vertical: 8),
        // In het midden, en los zo smal als het label.
        child: Align(
          widthFactor: tile ? null : 1,
          heightFactor: 1,
          child: glyph == null
              ? text
              : tile
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Glyph(glyph, size: 26),
                    const SizedBox(height: 4),
                    text,
                  ],
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Glyph(glyph, size: 22),
                    const SizedBox(width: 6),
                    Flexible(child: text),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Een omrande kaart met icoon, titel, uitleg en schakelaar (wekelijks
/// herhalen, toeschouwers). [child] staat eronder als de schakelaar aan is.
///
/// Een platte kaart met inkrand (alleen de schakelaar is tikbaar) en een
/// [SettingsToggleRow]; [child] onder een stippellijn. Zonder tekening geen
/// icoon, en bij grote tekst gaat de ruimte naar de woorden.
class ScheduleToggleCard extends StatelessWidget {
  const ScheduleToggleCard({
    super.key,
    required this.switchKey,
    required this.icon,
    required this.title,
    required this.body,
    required this.value,
    required this.onChanged,
    this.child,
    this.glyph,
  });

  final Key switchKey;
  final IconData icon;

  /// De tekening (gaat voor [icon]).
  final GlyphName? glyph;
  final String title;
  final String body;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget? child;

  Widget _board(BuildContext context) {
    final change = onChanged;
    final glyph = this.glyph;
    final child = this.child;
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    final row = SettingsToggleRow(
      title: title,
      subtitle: body,
      value: value,
      switchKey: switchKey,
      onChanged: change == null
          ? null
          : (v) {
              Haptics.selection();
              change(v);
            },
    );
    return AppCard(
      lifted: false,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (glyph == null || large)
            row
          else
            Row(
              children: [
                const SizedBox(width: 14),
                Glyph(glyph, size: 26),
                Expanded(child: row),
              ],
            ),
          if (value && child != null) ...[
            const StickerDivider(),
            Padding(padding: const EdgeInsets.all(14), child: child),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _board(context);
  }
}
