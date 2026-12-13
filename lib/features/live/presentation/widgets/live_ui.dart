import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/live_models.dart';

/// De tekst bij een mislukte aanroep: Laravels `message` als die er is,
/// anders een algemene melding.
String liveErrorText(AppLocalizations l10n, Object? error) => switch (error) {
  NetworkException() => l10n.errorNetwork,
  final ApiException e when e.message != null => e.message!,
  _ => l10n.errorGeneric,
};

/// Fouttoast (met trilling).
void showLiveError(BuildContext context, String title, Object? error) {
  final l10n = AppLocalizations.of(context);
  Haptics.error();
  showAppToast(
    context,
    title: title,
    message: liveErrorText(l10n, error),
    variant: AppToastVariant.error,
    closeLabel: l10n.close,
  );
}

/// Hoe de delen van de sport heten, uit `rules.periods`: het enkelvoud in
/// kleine letters ("helft", "kwart"), en hoe de pauze heet (met twee delen
/// is dat rust, anders pauze — zoals `MatchClockControls` in de PWA).
class LivePeriodNames {
  const LivePeriodNames({
    required this.part,
    required this.breakLabel,
    required this.count,
    required this.minutes,
  });

  factory LivePeriodNames.of(AppLocalizations l10n, LiveRules rules) {
    final periods = rules.periods;
    final count = periods?.count ?? 1;
    return LivePeriodNames(
      part: (periods?.label ?? '').toLowerCase(),
      breakLabel: count == 2 ? l10n.liveBreak : l10n.livePause,
      count: count,
      minutes: periods?.minutes,
    );
  }

  /// "helft", "kwart"; leeg als de sport geen delen kent.
  final String part;
  final String breakLabel;
  final int count;
  final int? minutes;

  /// Volle speeltijd, of `null` bij een sport die niet op tijd speelt.
  int? get fullTime => minutes == null ? null : count * minutes!;
}

/// De uitslag-toevoeging voluit: `n.v.` → "na verlenging", `4–3 n.s.` →
/// "4–3 na strafschoppen" (zoals het scorebord in de PWA); `null` zonder.
String? liveResultSuffixText(AppLocalizations l10n, String? suffix) {
  if (suffix == null || suffix.trim().isEmpty) return null;
  if (suffix == 'n.v.') return l10n.liveAfterExtraTime;
  if (suffix.endsWith(' n.s.')) {
    return l10n.liveAfterShootout(suffix.substring(0, suffix.length - 5));
  }
  return suffix;
}

/// Kleur van een kaart, op de soort uit de API (geel, rood, groen); een
/// onbekende soort wordt grijs.
Color liveCardColor(String type) => switch (type) {
  'yellow' => StatusColors.amber400,
  'red' => StatusColors.red500,
  'green' => StatusColors.emerald500,
  _ => const Color(0xFF9CA3AF),
};

/// De vulling van een stickerknop (`BTN_VARIANT` in
/// `lib/buttonStyles.ts`): primary in de clubkleur, secondary wit, danger
/// wit met rode letters (nooit vol rood).
enum LiveTone { primary, secondary, danger }

/// Een knop op het live-scherm: een stickerknop met de vulling van [tone]
/// (zonder [tone] houdt hij [background]/[foreground], zoals de amber
/// rustknop) in de maat `sm` (36) of `md` (44).
class LiveButton extends StatelessWidget {
  const LiveButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.background,
    required this.foreground,
    this.tone,
    this.icon,
    this.expand = false,
    this.small = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;
  final LiveTone? tone;
  final Widget? icon;
  final bool expand;

  /// `BTN_SIZE.sm` in plaats van `md`.
  final bool small;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final (Color bg, Color fg) = switch (tone) {
      LiveTone.primary => (t.primary, t.primaryContrast),
      LiveTone.secondary => (t.surface, dark ? t.ink : AssistjeDesign.ink),
      LiveTone.danger => (
        t.surface,
        dark ? AssistjeDesign.dangerTextDark : AssistjeDesign.dangerText,
      ),
      null => (background, foreground),
    };
    return AppButtonBase(
      label: label,
      onPressed: onPressed,
      background: bg,
      foreground: fg,
      icon: icon,
      expand: expand,
      height: small ? 36 : 44,
      horizontalPadding: small ? 14 : 20,
    );
  }
}

/// Vraagt bevestiging in een sheet; `true` als de gebruiker bevestigt.
Future<bool> confirmLive(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final ok = await showAppSheet<bool>(
    context: context,
    title: title,
    builder: (sheetContext) {
      final l10n = AppLocalizations.of(sheetContext);
      final t = AssistjeTokens.of(sheetContext);
      return Column(
        key: const ValueKey('live-confirm'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(message, style: TextStyle(fontSize: 15, color: t.inkSoft)),
          const SizedBox(height: 20),
          if (destructive)
            LiveButton(
              key: const ValueKey('live-confirm-ok'),
              label: confirmLabel,
              onPressed: () => Navigator.of(sheetContext).pop(true),
              background: StatusColors.red600,
              foreground: Colors.white,
              tone: LiveTone.danger,
              expand: true,
            )
          else
            PrimaryButton(
              key: const ValueKey('live-confirm-ok'),
              label: confirmLabel,
              onPressed: () => Navigator.of(sheetContext).pop(true),
              expand: true,
            ),
          const SizedBox(height: 8),
          SecondaryButton(
            key: const ValueKey('live-confirm-cancel'),
            label: l10n.liveCancel,
            onPressed: () => Navigator.of(sheetContext).pop(false),
            expand: true,
          ),
        ],
      );
    },
  );
  return ok ?? false;
}

/// Een klein getalveld voor een minuut (0–[max]).
class LiveMinuteField extends StatefulWidget {
  const LiveMinuteField({
    super.key,
    required this.value,
    required this.onChanged,
    this.max = 120,
    this.min = 0,
    this.width = 88,
    this.label,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int max;
  final int min;

  /// De breedte bij gewone tekst; in licht groeit het veld mee met grotere
  /// tekst, tot de ruimte op is.
  final double width;
  final String? label;

  @override
  State<LiveMinuteField> createState() => _LiveMinuteFieldState();
}

class _LiveMinuteFieldState extends State<LiveMinuteField> {
  static const double _fontSize = 17;

  late final TextEditingController _controller = TextEditingController(
    text: '${widget.value}',
  );

  @override
  void didUpdateWidget(LiveMinuteField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final parsed = int.tryParse(_controller.text);
    if (parsed != widget.value && oldWidget.value != widget.value) {
      _controller.text = '${widget.value}';
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    // Wat drie cijfers (samen zo'n twee letterhoogtes breed) erbij nodig
    // hebben door de grotere tekst. Kleinere tekst maakt het veld niet smaller.
    final scaled = MediaQuery.textScalerOf(context).scale(_fontSize);
    final grow = dark ? 0.0 : math.max(0.0, 2 * (scaled - _fontSize));
    return SizedBox(
      width: widget.width + grow,
      child: TextField(
        controller: _controller,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(3),
        ],
        // Cijfers in Archivo Black (regel 4); donker Figtree 600.
        style:
            (dark
                    ? TextStyle(
                        fontSize: _fontSize,
                        fontWeight: FontWeight.w600,
                        color: t.ink,
                      )
                    : DesignType.wide(fontSize: _fontSize, color: t.ink))
                .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        decoration: InputDecoration(
          isDense: true,
          // Licht: zijmarge 8 in plaats van 14, anders past "105" (verlenging)
          // niet in het smalste veld. De hoogte blijft die van het thema.
          contentPadding: dark
              ? null
              : const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
          labelText: widget.label,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
          ),
        ),
        onChanged: (text) {
          final value = int.tryParse(text) ?? widget.min;
          widget.onChanged(value.clamp(widget.min, widget.max));
        },
      ),
    );
  }
}

/// Het zwarte "LIVE"-label naast de wedstrijd (bord Wedstrijd): cond 13
/// wit met een koraal stipje.
class LiveChip extends StatelessWidget {
  const LiveChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('live-chip'),
    padding: const EdgeInsets.fromLTRB(9, 5, 11, 5),
    decoration: BoxDecoration(
      color: AssistjeDesign.ink,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: const BoxDecoration(
            color: AssistjeDesign.badge,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label.toUpperCase(),
          style: DesignType.cond(
            fontSize: 13,
            color: Colors.white,
            height: 1.2,
            letterSpacing: 0.78,
          ),
        ),
      ],
    ),
  );
}

/// Een meldingsvlak (aftrap voorbij, klok doorgelopen). Licht: perzik met
/// inkrand, met schaduw als je erop kunt tikken. Donker: amber.
class LiveNotice extends StatelessWidget {
  const LiveNotice({super.key, required this.text, this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);
    if (!design.dark) {
      final box = Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: AssistjeDesign.peach,
          borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
          border: Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
          boxShadow: onTap == null
              ? const []
              : design.shadow(StickerLift.button),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Glyph(GlyphName.timer, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                  color: AssistjeDesign.ink,
                ),
              ),
            ),
          ],
        ),
      );
      if (onTap == null) return box;
      return Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: box,
        ),
      );
    }
    final dark = design.dark;
    final fg = dark ? StatusColors.amber300 : StatusColors.amber800;
    final bg = dark ? const Color(0x26F59E0B) : StatusColors.amber50;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Glyph(GlyphName.timer, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
