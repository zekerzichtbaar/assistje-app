import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/agenda_models.dart';
import 'event_card.dart';

/// De regel onder de titel van de afmeld-sheet: soort · dag · tijd
/// ("Training · donderdag 12 december · 20:00").
String absenceReasonSubtitle(
  AppLocalizations l10n, {
  required EventType type,
  String? competition,
  required DateTime startsAt,
}) {
  final local = startsAt.toLocal();
  return [
    eventKindLabel(l10n, type, competition),
    DateFormat('EEEE d MMMM', 'nl').format(local),
    DateFormat('HH:mm', 'nl').format(local),
  ].join(' · ');
}

/// Vraagt waarom je er niet bent (`AbsenceReasonSheet` in de PWA): vier
/// snelle redenen om uit te kiezen, of zelf typen, en dan "Afmelden". Geeft
/// de reden terug, of `null` als de sheet weggeveegd is.
///
/// Volgens het bord Afmelden: Daan boven de sheet ("Balen! Wat is er?"), een
/// grote titel met [subtitle] eronder, de redenen als raster van stickers.
///
/// [forName]: de trainer meldt iemand anders af. Dan is de reden optioneel
/// ("Zonder reden afmelden" geeft een lege tekst terug), en staan "Te laat
/// afgemeld" en "Niet komen opdagen" erbij.
///
/// [initial]: the reason given just before, when saving it failed.
Future<String?> showAbsenceReasonSheet(
  BuildContext context, {
  required AttendanceStatus status,
  String? error,
  String? subtitle,
  String? forName,
  String? initial,
}) {
  final l10n = AppLocalizations.of(context);

  final title = forName != null
      ? l10n.reasonTitleOther(forName)
      : status == AttendanceStatus.nonplay
      ? l10n.reasonTitleNonplay
      : l10n.reasonTitleAbsent;
  return showAppSheet<String>(
    context: context,
    scrollable: true,
    above: Padding(
      padding: const EdgeInsets.only(left: 22, right: 22),
      child: DaanBubble(
        key: const ValueKey('reason-daan'),
        title: forName != null
            ? l10n.reasonDaanSaysOther
            : status == AttendanceStatus.nonplay
            ? l10n.reasonDaanSaysNonplay
            : l10n.reasonDaanSays,
        size: 104,
        alignment: MainAxisAlignment.end,
      ),
    ),
    builder: (context) => _AbsenceReasonForm(
      error: error,
      title: title,
      subtitle: subtitle,
      optional: forName != null,
      submitLabel: status == AttendanceStatus.nonplay
          ? l10n.reasonSubmitNonplay
          : l10n.reasonSubmit,
      initial: initial,
    ),
  );
}

class _AbsenceReasonForm extends StatefulWidget {
  const _AbsenceReasonForm({
    required this.submitLabel,
    this.initial,
    this.error,
    this.title,
    this.subtitle,
    this.optional = false,
  });

  final String? error;
  final String submitLabel;
  final String? initial;

  /// De trainer voor een ander: de reden mag leeg blijven.
  final bool optional;

  /// De titel in de sheet.
  final String? title;
  final String? subtitle;

  @override
  State<_AbsenceReasonForm> createState() => _AbsenceReasonFormState();
}

class _AbsenceReasonFormState extends State<_AbsenceReasonForm> {
  late final _controller = TextEditingController(text: widget.initial);

  /// De gekozen snelle reden; zelf typen haalt hem weg.
  String? _chosen;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      setState(() {
        if (_controller.text.trim().isNotEmpty) _chosen = null;
      });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? get _reason {
    final typed = _controller.text.trim();
    return typed.isNotEmpty ? typed : _chosen;
  }

  /// Kiezen of (nog een tik) weer loslaten. Kiezen wist wat er getypt was:
  /// er gaat één reden mee.
  void _choose(String reason) {
    setState(() => _chosen = _chosen == reason ? null : reason);
    if (_chosen != null && _controller.text.isNotEmpty) _controller.clear();
  }

  void _submit() {
    final value = _reason;
    if (value == null) return;
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    final perRow = largeText(context) ? 1 : 2;
    final quick = [
      (l10n.reasonQuickInjury, GlyphName.injury),
      (l10n.reasonQuickWork, GlyphName.clipboard),
      (l10n.reasonQuickSick, GlyphName.thermometer),
      (l10n.reasonQuickVacation, GlyphName.vacation),
      if (widget.optional) ...[
        (l10n.reasonQuickLate, GlyphName.timer),
        (l10n.reasonQuickNoShow, GlyphName.ghost),
      ],
    ];
    final title = widget.title;
    final subtitle = widget.subtitle;
    final error = widget.error;

    Widget chip((String, GlyphName) q) => _ReasonChip(
      key: ValueKey('reason-quick-${q.$1}'),
      label: q.$1,
      glyph: q.$2,
      chosen: _reason == q.$1,
      onTap: () => _choose(q.$1),
    );

    // One button that says what it does: a second one under it fell off a
    // small screen.
    final skip = widget.optional && _reason == null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) ...[
          Text(
            title,
            key: const ValueKey('reason-title'),
            style: DesignType.wide(fontSize: 26, height: 1.1, color: t.ink),
          ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                subtitle.toUpperCase(),
                key: const ValueKey('reason-subtitle'),
                style: DesignType.cond(
                  fontSize: 14,
                  color: t.muted,
                  letterSpacing: 14 * 0.06,
                ),
              ),
            ),
          const SizedBox(height: 16),
        ],
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              error,
              key: const ValueKey('reason-error'),
              style: TextStyle(
                fontSize: 14,
                color: AssistjeDesign.of(context).dangerRed,
              ),
            ),
          ),
        for (var row = 0; row < quick.length; row += perRow)
          Padding(
            padding: EdgeInsets.only(top: row == 0 ? 0 : 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: chip(quick[row])),
                  if (perRow == 2) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: row + 1 < quick.length
                          ? chip(quick[row + 1])
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
        NamedField(
          name: l10n.reasonOwnLabel,
          title: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              l10n.reasonOwnLabel.toUpperCase(),
              style: DesignType.cond(
                fontSize: 13,
                color: t.ink,
                letterSpacing: 13 * 0.06,
              ),
            ),
          ),
          field: TextField(
            key: const ValueKey('reason-input'),
            controller: _controller,
            maxLength: 120,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: l10n.reasonOwnHint,
              counterText: '',
            ),
          ),
        ),
        const SizedBox(height: 16),
        AppButtonBase(
          key: const ValueKey('reason-submit'),
          label: skip ? l10n.reasonSkip : widget.submitLabel,
          background: t.primary,
          foreground: t.primaryContrast,
          variant: AppButtonVariant.primary,
          height: 52,
          expand: true,
          onPressed: skip
              ? () => Navigator.of(context).pop('')
              : _reason == null
              ? null
              : _submit,
        ),
      ],
    );
  }
}

/// Eén snelle reden. Bord afmelden: witte sticker van 56 hoog met tekening en
/// naam; gekozen = roze met een schaduw van 3.
class _ReasonChip extends StatelessWidget {
  const _ReasonChip({
    super.key,
    required this.label,
    required this.glyph,
    required this.chosen,
    required this.onTap,
  });

  final String label;
  final GlyphName glyph;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    final Widget face;
    face = AnimatedContainer(
      key: const ValueKey('reason-chip-face'),
      duration: const Duration(milliseconds: 120),
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: chosen
            ? AssistjeDesign.chosenAbsent
            : AssistjeDesign.of(context).chip,
        borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
        boxShadow: chosen ? design.shadow(StickerLift.button) : const [],
      ),
      child: Row(
        children: [
          Glyph(glyph, size: 26),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 16,
                height: 1.2,
                fontWeight: FontWeight.w700,
                color: t.ink,
              ),
            ),
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      selected: chosen,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: face,
      ),
    );
  }
}
