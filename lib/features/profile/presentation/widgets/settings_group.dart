import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/sticker_chevron.dart';
import '../../../../core/widgets/widgets.dart';

/// Een groep instellingen zoals in de iOS-instellingen (`SettingsGroup.tsx`):
/// een klein label bóven de kaart, rijen met een gestippelde lijn ertussen
/// ([StickerDivider]), en
/// eventueel een uitlegregel eronder.
///
/// Alleen voor instellingenschermen. Werkschermen (stats, boetes, spelers)
/// houden hun kaartkop; zo zie je aan de vorm al of je iets instelt of iets
/// bekijkt.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    super.key,
    this.label,
    this.footer,
    required this.children,
    this.inkDividers = false,
  });

  /// Smal, vet, zwart, in hoofdletters (`h2.cond` op het bord Profiel): 14 met
  /// 7 tot de kaart en 4 extra erboven.
  final String? label;

  /// Onder de kaart, klein en gedempt. Een [String] wordt [SettingsFooter].
  final Object? footer;

  final List<Widget> children;

  /// Een dichte inklijn tussen de rijen in plaats van de stippellijn (bord
  /// Profiel, groep "Afwezig").
  final bool inkDividers;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);

    final radius = BorderRadius.circular(AssistjeDesign.cardRadius);
    final label = this.label;
    final footer = switch (this.footer) {
      final String text => SettingsFooter(text),
      final Widget widget => widget,
      _ => null,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 7),
            child: Semantics(
              container: true,
              header: true,
              child: Text(
                label.toUpperCase(),
                style: SectionLabel.style(t.ink),
              ),
            ),
          ),
        // Een sticker zoals een witte [AppCard]: inkrand, geen schaduw.
        Container(
          foregroundDecoration: BoxDecoration(
            borderRadius: radius,
            border: AppCard.border(context),
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Material(
              color: t.surface,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, row) in children.indexed) ...[
                    // Gestippeld (`.fld`) of een dichte inklijn.
                    if (index > 0)
                      inkDividers ? const _InkLine() : const StickerDivider(),
                    row,
                  ],
                ],
              ),
            ),
          ),
        ),
        ?footer,
      ],
    );
  }
}

/// De dichte scheiding van [SettingsGroup.inkDividers]: inkt, zo dik als
/// de rand van de sticker (het bord zegt 2; randen zijn 1,5 op verzoek).
class _InkLine extends StatelessWidget {
  const _InkLine();

  @override
  Widget build(BuildContext context) => const SizedBox(
    key: ValueKey('settings-ink-line'),
    height: AssistjeDesign.stickerBorder,
    width: double.infinity,
    child: ColoredBox(color: AssistjeDesign.ink),
  );
}

/// De uitlegregel onder een [SettingsGroup] (`px-1 text-xs text-muted`).
class SettingsFooter extends StatelessWidget {
  const SettingsFooter(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        height: 1.35,
        color: color ?? AssistjeTokens.of(context).muted,
      ),
    ),
  );
}

/// Hoe een [SettingsRow] kleurt: gewoon, of als iets je aandacht vraagt (je
/// staat als geblesseerd): een roze rij (afwezig, nooit rood).
enum SettingsRowTone { normal, alert }

/// Eén rij (`SettingsRow`): titel met optioneel een regel eronder, rechts een
/// schakelaar of waarde. Met [onTap] wordt de hele rij een knop met een
/// pijltje; die opent dan een sheet. [child] komt onder de titel (dagknoppen,
/// een uitklapformulier).
///
/// Licht volgt de rijen van het bord Profiel: 12/14, titel Figtree 700 16,
/// uitleg 13 `muted`, 12 tussen de delen, een tekening van 26 als [leading]
/// en een inktpijltje van 14; een rij die iets opent is minstens 54 hoog.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.detail,
    this.trailing,
    this.onTap,
    this.child,
    this.tone = SettingsRowTone.normal,
    this.leading,
  });

  final String title;
  final String? detail;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Widget? child;
  final SettingsRowTone tone;

  /// Links van de titel (een [Glyph] van 26).
  final Widget? leading;

  /// De titel van een rij: Figtree 700 16.
  static TextStyle boardTitleStyle(AssistjeTokens t) => TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    height: 1.25,
    color: t.ink,
  );

  /// De uitleg onder de titel: 13 `muted`.
  static TextStyle boardDetailStyle(AssistjeTokens t) =>
      TextStyle(fontSize: 13, height: 1.35, color: t.muted);

  /// De padding van een rij (`padding: 12px 14px`).
  static const EdgeInsets boardPadding = EdgeInsets.symmetric(
    horizontal: 14,
    vertical: 12,
  );

  /// Het pijltje van een rij die iets opent: inkt, 14.
  static const Widget boardChevron = StickerChevron();

  Widget _board(BuildContext context, AssistjeTokens t) {
    final alert = tone == SettingsRowTone.alert;
    final detail = this.detail;
    // With large text a button next to the name breaks that name in the middle
    // of a word: then the button goes under it. A switch is narrow and stays.
    final under = this.trailing is SettingsButton && largeText(context);
    final trailing = under ? null : this.trailing;
    final leading = this.leading;
    final body = Padding(
      padding: boardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            // 54 met de 12 boven en onder (`min-height: 54px`).
            constraints: BoxConstraints(minHeight: onTap != null ? 30 : 0),
            child: Row(
              children: [
                if (leading != null) ...[leading, const SizedBox(width: 12)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: boardTitleStyle(t)),
                      if (detail != null && detail.isNotEmpty)
                        Text(detail, style: boardDetailStyle(t)),
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 12), trailing],
                if (onTap != null) ...[const SizedBox(width: 12), boardChevron],
              ],
            ),
          ),
          if (under)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: this.trailing,
              ),
            ),
          ?child,
        ],
      ),
    );
    final toned = alert
        ? ColoredBox(color: AssistjeDesign.chosenAbsent, child: body)
        : body;
    if (onTap == null) return toned;
    return TapInk(onTap: onTap, child: toned);
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);

    return _board(context, t);
  }
}

/// Een invulveld als rij (`FieldRow` in `Profile/Edit.tsx`): het label klein
/// in smalle hoofdletters bóven de waarde, geen kader. De hele rij is het
/// label: tikken waar dan ook zet de cursor in het veld (of opent de kiezer
/// met [onTap]).
class SettingsFieldRow extends StatelessWidget {
  const SettingsFieldRow({
    super.key,
    required this.label,
    required this.child,
    this.error,
    this.onTap,
    this.textField = false,
  });

  final String label;
  final Widget child;
  final String? error;
  final VoidCallback? onTap;

  /// [child] is een tekstveld dat de ruimte onder het label en onderaan de
  /// rij zelf meeneemt (zie [settingsFieldPaddingOf]), zodat zijn tikvlak
  /// minstens 44 pt hoog is. Het veld is de hele rij en ligt het
  /// label erbovenop (`<label class="fld">` op het bord).
  final bool textField;

  /// Het label (`.fld span.cond`): cond 12, inkt.
  static TextStyle boardLabelStyle(AssistjeTokens t) => DesignType.cond(
    fontSize: _boardLabelSize,
    color: t.ink,
    height: 1,
    letterSpacing: _boardLabelSize * 0.06,
  );

  /// De invoer (`.fld input`): Figtree 600 17.
  static TextStyle boardValueStyle(AssistjeTokens t) =>
      TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: t.ink);

  /// Licht (bord Profiel, `.fld`): padding 10/16, label cond 12, 3 ertussen,
  /// de invoer Figtree 600 17.
  Widget _board(BuildContext context, AssistjeTokens t) {
    final error = this.error;
    final labelText = Text(
      label.toUpperCase(),
      maxLines: fitLines(context),
      overflow: TextOverflow.ellipsis,
      style: boardLabelStyle(t),
    );
    final errorText = error == null
        ? null
        : Text(
            error,
            // Zoals `SettingsHint.boardErrorStyle(context)`; `settings_ui.dart`
            // importeert dit bestand, dus niet andersom.
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AssistjeDesign.of(context).danger,
            ),
          );

    if (textField) {
      // Het veld neemt de hele rij (zie [settingsFieldPaddingOf]); het label
      // ligt erop en laat tikken door naar het veld.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              Semantics(label: label, child: child),
              Positioned(
                left: _boardInset.left,
                right: _boardInset.right,
                top: _boardInset.top,
                child: ExcludeSemantics(child: IgnorePointer(child: labelText)),
              ),
            ],
          ),
          if (errorText != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                _boardInset.left,
                0,
                _boardInset.right,
                _boardInset.bottom,
              ),
              child: errorText,
            ),
        ],
      );
    }

    final body = Padding(
      padding: _boardInset,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          labelText,
          const SizedBox(height: _boardGap),
          child,
          if (errorText != null)
            Padding(padding: const EdgeInsets.only(top: 4), child: errorText),
        ],
      ),
    );
    if (onTap == null) return body;
    return TapInk(onTap: onTap, child: body);
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return _board(context, t);
  }
}

/// De binnenruimte van een tekstveld in een [SettingsFieldRow] met `textField:
/// true`: de 6 pt onder het label en (bijna) de 12 pt onderaan de rij horen bij
/// het veld, zodat het tikvlak minstens 44 pt hoog is.
const EdgeInsets settingsFieldPadding = EdgeInsets.only(top: 6, bottom: 14);

/// `.fld` op het bord Profiel: 10 boven en onder, 16 opzij, 3 onder het
/// label (cond 12, regelhoogte 1).
const EdgeInsets _boardInset = EdgeInsets.symmetric(
  horizontal: 16,
  vertical: 10,
);
const double _boardGap = 3;
const double _boardLabelSize = 12;

/// De binnenruimte van het tekstveld in een [SettingsFieldRow] met `textField:
/// true`. Het veld is de hele rij (10 boven, het label, 3, de invoer, 10
/// onder), zodat tikken op het label de cursor in het veld zet en het tikvlak
/// ruim 44 pt is; het label groeit mee met grote tekst.
EdgeInsets settingsFieldPaddingOf(BuildContext context) {
  final label = MediaQuery.textScalerOf(context).scale(_boardLabelSize);
  return EdgeInsets.fromLTRB(
    _boardInset.left,
    _boardInset.top + label + _boardGap,
    _boardInset.right,
    _boardInset.bottom,
  );
}

/// De drie knopvarianten van `lib/buttonStyles.ts`.
enum SettingsButtonVariant { primary, secondary, danger }

/// Een kleine stickerknop (`btn(variant, 'sm')`: `h-9 px-3.5`) voor rechts in
/// een rij. Danger is wit met rode letters, nooit vol rood.
class SettingsButton extends StatelessWidget {
  const SettingsButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = SettingsButtonVariant.secondary,
    this.icon,
    this.loading = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final SettingsButtonVariant variant;
  final Widget? icon;
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);

    final (background, foreground) = switch (variant) {
      SettingsButtonVariant.primary => (t.primary, t.primaryContrast),
      SettingsButtonVariant.secondary => (
        AssistjeDesign.of(context).chip,
        t.ink,
      ),
      SettingsButtonVariant.danger => (
        AssistjeDesign.of(context).chip,
        AssistjeDesign.of(context).danger,
      ),
    };
    return AppButtonBase(
      label: label,
      onPressed: onPressed,
      icon: icon,
      loading: loading,
      expand: expand,
      background: background,
      foreground: foreground,
      horizontalPadding: 14,
      height: 36,
    );
  }
}
