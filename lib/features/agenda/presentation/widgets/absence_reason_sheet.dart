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
/// In licht volgens het bord Afmelden: Daan boven de sheet ("Balen! Wat is
/// er?"), een grote titel met [subtitle] eronder, de redenen als raster van
/// stickers. In donker de oude vorm.
Future<String?> showAbsenceReasonSheet(
  BuildContext context, {
  required AttendanceStatus status,
  String? error,
  String? subtitle,
}) {
  final l10n = AppLocalizations.of(context);
  final dark = AssistjeDesign.of(context).dark;
  final title = status == AttendanceStatus.nonplay
      ? l10n.reasonTitleNonplay
      : l10n.reasonTitleAbsent;
  return showAppSheet<String>(
    context: context,
    // Licht: de titel staat groot in de sheet zelf (en scrolt mee).
    title: dark ? title : null,
    scrollable: true,
    above: Padding(
      padding: const EdgeInsets.only(left: 22, right: 22),
      child: DaanBubble(
        key: const ValueKey('reason-daan'),
        title: l10n.reasonDaanSays,
        size: 104,
        alignment: MainAxisAlignment.end,
      ),
    ),
    builder: (context) => _AbsenceReasonForm(
      error: error,
      title: dark ? null : title,
      subtitle: dark ? null : subtitle,
    ),
  );
}

class _AbsenceReasonForm extends StatefulWidget {
  const _AbsenceReasonForm({this.error, this.title, this.subtitle});

  final String? error;

  /// De titel in de sheet (licht); in donker staat hij in de kop.
  final String? title;
  final String? subtitle;

  @override
  State<_AbsenceReasonForm> createState() => _AbsenceReasonFormState();
}

class _AbsenceReasonFormState extends State<_AbsenceReasonForm> {
  final _controller = TextEditingController();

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
    final dark = AssistjeDesign.of(context).dark;
    final quick = [
      (l10n.reasonQuickInjury, GlyphName.injury),
      (l10n.reasonQuickWork, GlyphName.clipboard),
      (l10n.reasonQuickSick, GlyphName.thermometer),
      (l10n.reasonQuickVacation, GlyphName.vacation),
    ];
    final title = widget.title;
    final subtitle = widget.subtitle;
    final error = widget.error;

    Widget chip((String, GlyphName) q) => _ReasonChip(
      key: ValueKey('reason-quick-${q.$1}'),
      label: q.$1,
      glyph: q.$2,
      chosen: _chosen == q.$1,
      onTap: () => _choose(q.$1),
    );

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
              style: const TextStyle(fontSize: 14, color: StatusColors.red600),
            ),
          ),
        if (dark)
          Wrap(
            // Geen runSpacing: het tikvlak van elke chip loopt 4 pt boven en
            // onder door (samen 44 pt), zichtbaar blijft er 8 pt tussen de rijen.
            spacing: 8,
            children: [for (final q in quick) chip(q)],
          )
        else
          // Twee kolommen, gelijke hoogte per rij (ook als een woord bij
          // grote tekst doorloopt).
          for (var row = 0; row < quick.length; row += 2)
            Padding(
              padding: EdgeInsets.only(top: row == 0 ? 0 : 10),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: chip(quick[row])),
                    const SizedBox(width: 10),
                    Expanded(
                      child: row + 1 < quick.length
                          ? chip(quick[row + 1])
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
        const SizedBox(height: 16),
        Text(
          dark ? l10n.reasonOwnLabel : l10n.reasonOwnLabel.toUpperCase(),
          style: dark
              ? TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: t.inkSoft,
                )
              : DesignType.cond(
                  fontSize: 13,
                  color: t.ink,
                  letterSpacing: 13 * 0.06,
                ),
        ),
        SizedBox(height: dark ? 4 : 6),
        TextField(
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
        const SizedBox(height: 16),
        if (dark)
          PrimaryButton(
            key: const ValueKey('reason-submit'),
            label: l10n.reasonSubmit,
            expand: true,
            onPressed: _reason == null ? null : _submit,
          )
        else
          // Bord: de hoofdactie in de clubkleur, 52 hoog.
          AppButtonBase(
            key: const ValueKey('reason-submit'),
            label: l10n.reasonSubmit,
            background: t.primary,
            foreground: t.primaryContrast,
            variant: AppButtonVariant.primary,
            height: 52,
            expand: true,
            onPressed: _reason == null ? null : _submit,
          ),
      ],
    );
  }
}

/// Eén snelle reden. Licht (bord Afmelden): witte sticker van 56 hoog met
/// tekening en naam; gekozen = roze met een schaduw van 3. Donker: de oude
/// platte chip, gekozen met een rand in de clubkleur.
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
    if (design.dark) {
      face = Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: t.raised,
            borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
            border: Border.all(
              color: chosen ? t.primary : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: chosen ? t.ink : t.inkSoft,
            ),
          ),
        ),
      );
    } else {
      face = AnimatedContainer(
        key: const ValueKey('reason-chip-face'),
        duration: const Duration(milliseconds: 120),
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: chosen ? AssistjeDesign.chosenAbsent : Colors.white,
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
    }
    return Semantics(
      button: true,
      selected: chosen,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: face,
      ),
    );
  }
}
