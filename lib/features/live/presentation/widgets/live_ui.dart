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

  factory LivePeriodNames.of(
    AppLocalizations l10n,
    LiveRules rules, {
    required int period,
  }) {
    final periods = rules.periods;
    final count = periods?.count ?? 1;
    return LivePeriodNames(
      part: (periods?.label ?? '').toLowerCase(),
      // Halfway is "rust", also with four quarters. In the last part the clock
      // can still stop, but that is a pause.
      breakLabel: period * 2 == count ? l10n.liveBreak : l10n.livePause,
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
String? liveResultSuffixText(
  AppLocalizations l10n,
  String? suffix, {
  String sport = '',
}) {
  if (suffix == null || suffix.trim().isEmpty) return null;
  if (suffix == 'n.v.') return l10n.liveAfterExtraTime;
  if (suffix.endsWith(' n.s.')) {
    return l10n.liveAfterShootout(
      sport,
      suffix.substring(0, suffix.length - 5),
    );
  }
  return suffix;
}

/// The name of a moment (or of its type without a name). An older server says
/// "Penalty gemist" for every sport; a newer one uses the word of the sport.
String liveMomentText(
  AppLocalizations l10n,
  String sport,
  String type,
  String label,
) => label.isEmpty
    ? type
    : label.replaceFirst('Penalty', l10n.livePenalty(sport));

/// Which part is being played: "2e helft", "Rust" while the clock stands
/// still, "1e verlenging" after the [regular] parts. `null` when the sport or
/// the server does not say.
String? livePeriodLabel(
  AppLocalizations l10n, {
  required int period,
  required int regular,
  required String? part,
  required bool running,
}) {
  if (regular <= 0) return null;
  // Halfway is "rust", also with four quarters.
  if (!running) return period * 2 == regular ? l10n.liveBreak : l10n.livePause;
  if (period > regular) return l10n.liveExtraPeriod(period - regular);
  if (part == null || part.isEmpty) return null;
  return l10n.livePeriodOrdinal(period, part.toLowerCase());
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

    final (Color bg, Color fg) = switch (tone) {
      LiveTone.primary => (t.primary, t.primaryContrast),
      LiveTone.secondary => (AssistjeDesign.of(context).chip, t.ink),
      LiveTone.danger => (
        AssistjeDesign.of(context).chip,
        AssistjeDesign.of(context).danger,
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
  return showConfirmDialog(
    context,
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    cancelLabel: AppLocalizations.of(context).liveCancel,
    destructive: destructive,
    cancelKey: const ValueKey('live-confirm-cancel'),
    confirmKey: const ValueKey('live-confirm-ok'),
  );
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

  /// De breedte bij gewone tekst; groeit het veld mee met grotere tekst, tot de
  /// ruimte op is.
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

    // Wat drie cijfers (samen zo'n twee letterhoogtes breed) erbij nodig
    // hebben door de grotere tekst. Kleinere tekst maakt het veld niet smaller.
    final scaled = MediaQuery.textScalerOf(context).scale(_fontSize);
    final grow = math.max(0.0, 2 * (scaled - _fontSize));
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
        // Cijfers in Archivo Black (regel 4).
        style: DesignType.wide(
          fontSize: _fontSize,
          color: t.ink,
        ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        decoration: InputDecoration(
          isDense: true,
          // Zijmarge 8 in plaats van 14, anders past "105" (verlenging) niet in
          // het smalste veld. De hoogte blijft die van het thema.
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 13,
          ),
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

/// Een meldingsvlak (aftrap voorbij, klok doorgelopen). Perzik met inkrand, met
/// schaduw als je erop kunt tikken.
class LiveNotice extends StatelessWidget {
  const LiveNotice({super.key, required this.text, this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);
    final box = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AssistjeDesign.peach,
        borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
        boxShadow: onTap == null ? const [] : design.shadow(StickerLift.button),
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
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: box,
      ),
    );
  }
}
