import 'package:flutter/material.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../profile/presentation/widgets/settings_group.dart';

/// De tekst bij een mislukte aanroep: Laravels `message` (of de eerste
/// veldfout) als die er is, anders een algemene melding.
String settingsErrorText(AppLocalizations l10n, Object? error) =>
    switch (error) {
      NetworkException() => l10n.errorNetwork,
      ForbiddenException() => l10n.settingsReadOnlyForbidden,
      final ApiException e when e.errors.isNotEmpty =>
        e.errors.values.expand((m) => m).firstOrNull ?? l10n.errorGeneric,
      final ApiException e when e.message != null => e.message!,
      _ => l10n.errorGeneric,
    };

/// De eerste veldfout voor een van [fields] bij een 422, anders `null`.
String? settingsFieldError(Object? error, List<String> fields) {
  if (error is! ValidationException) return null;
  for (final field in fields) {
    final message = error.fieldError(field);
    if (message != null) return message;
  }
  return null;
}

/// Fouttoast (met trilling).
void showSettingsError(BuildContext context, Object? error, {String? title}) {
  final l10n = AppLocalizations.of(context);
  Haptics.error();
  showAppToast(
    context,
    title: title ?? l10n.settingsSaveFailed,
    message: settingsErrorText(l10n, error),
    variant: AppToastVariant.error,
    closeLabel: l10n.close,
  );
}

/// Succestoast (met trilling).
void showSettingsSuccess(BuildContext context, String title) {
  Haptics.success();
  showAppToast(
    context,
    title: title,
    closeLabel: AppLocalizations.of(context).close,
  );
}

/// Vraagt bevestiging — `true` als bevestigd. [destructive] kleurt de knop
/// rood.
Future<bool> confirmSettings(
  BuildContext context, {
  required String message,
  required String confirmLabel,
  String? title,
  bool destructive = false,
}) async {
  final l10n = AppLocalizations.of(context);
  return showConfirmDialog(
    context,
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    cancelLabel: l10n.settingsCancel,
    destructive: destructive,
    cancelKey: const ValueKey('settings-confirm-cancel'),
    confirmKey: const ValueKey('settings-confirm-ok'),
  );
}

/// Kaart met een kopregel in hoofdletters (`CardTitle` in de PWA).
///
/// De kop zoals de sectiekop van het bord Profiel (cond 14 in inkt, 4 van de
/// kant, 4 extra erboven, 7 tot de kaart) en een witte kaart met inkrand zónder
/// schaduw: er staan velden, schakelaars of uitleg in, en alleen wat erin staat
/// is tikbaar (stickervel, regel 2).
class SettingsSection extends StatelessWidget {
  const SettingsSection({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  /// De kop: cond 14 in inkt (`h2.cond` op het bord Profiel).
  static TextStyle boardTitleStyle(BuildContext context) =>
      SectionLabel.style(AssistjeTokens.of(context).ink);

  @override
  Widget build(BuildContext context) {
    final end = trailing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          key: const ValueKey('settings-section-title'),
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 7),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  container: true,
                  header: true,
                  child: Text(
                    title.toUpperCase(),
                    style: boardTitleStyle(context),
                  ),
                ),
              ),
              if (end != null) ...[const SizedBox(width: 8), end],
            ],
          ),
        ),
        AppCard(padding: EdgeInsets.zero, child: child),
      ],
    );
  }
}

/// De ruimte opzij van de instellingenschermen: 18 (zoals de borden).
double settingsSide(BuildContext context) => 18;

/// De ruimte tussen twee blokken: 14.
double settingsGap(BuildContext context) => 14;

/// De hoofdactie van een tab of sheet ([PrimaryButton] in de clubkleur): 52
/// hoog, zoals Opslaan op het bord Profiel.
class SettingsSaveButton extends StatelessWidget {
  const SettingsSaveButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  /// Bijvoorbeeld het plusje: toevoegen als hoofdtaak van het scherm is een
  /// brede groene knop met plus en woord.
  final Widget? icon;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 52),
    child: PrimaryButton(
      label: label,
      expand: true,
      loading: loading,
      icon: icon,
      onPressed: onPressed,
    ),
  );
}

/// Daan met een ballon (stickervel regel 6): de uitleg van een tab
/// of een formulierfout bovenin een sheet. Hooguit één per tab of sheet.
/// In een sheet klein (64) en links; op een tab 80.
class SettingsDaan extends StatelessWidget {
  const SettingsDaan({super.key, this.title, this.text, this.inSheet = false})
    : assert(title != null || text != null);

  final String? title;
  final String? text;
  final bool inSheet;

  @override
  Widget build(BuildContext context) => DaanBubble(
    presenter: Presenter.daanTrainer,
    title: title,
    text: text,
    size: inSheet ? 64 : 80,
    alignment: inSheet ? MainAxisAlignment.start : MainAxisAlignment.center,
  );
}

/// Een labeltje: cond 11 in hoofdletters, inkrand, 1/7, zoals de pil van de
/// Boetepot. Alleen informatie, dus geen schaduw.
class SettingsTag extends StatelessWidget {
  const SettingsTag(
    this.label, {
    super.key,
    this.fill = Colors.white,
    this.ink = AssistjeDesign.ink,
  });

  final String label;
  final Color fill;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
    decoration: BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
      ),
    ),
    child: Text(
      label.toUpperCase(),
      maxLines: 1,
      style: DesignType.cond(
        fontSize: 11,
        color: ink,
        height: 1.2,
        letterSpacing: 11 * 0.06,
      ),
    ),
  );
}

/// Rij met titel, uitleg en schakelaar (`Toggle` in de PWA). [onChanged]
/// `null` = uitgeschakeld (alleen-lezen). Met [inset] in een eigen vlak
/// (een sub-instelling onder een functie).
///
/// Zoals de rijen van het bord Profiel (12/14, titel 700 16, uitleg 13 `muted`,
/// 12 tot de [StickerSwitch]); de [inset]-rij in een crème vlak met inkrand
/// (ronding 14, titel 700 15), zonder schaduw.
class SettingsToggleRow extends StatelessWidget {
  const SettingsToggleRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.inset = false,
    this.switchKey,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool inset;
  final Key? switchKey;

  Widget _board(AssistjeTokens t) {
    final subtitle = this.subtitle;
    final onChanged = this.onChanged;
    // Eén knoop voor VoiceOver: de schakelaar krijgt titel + uitleg als label.
    final row = MergeSemantics(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: inset
                      ? SettingsRow.boardTitleStyle(t).copyWith(fontSize: 15)
                      : SettingsRow.boardTitleStyle(t),
                ),
                if (subtitle != null && subtitle.isNotEmpty)
                  Text(subtitle, style: SettingsRow.boardDetailStyle(t)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          StickerSwitch(key: switchKey, value: value, onChanged: onChanged),
        ],
      ),
    );
    Widget tappable(Widget child) => SwitchRowTap(
      onTap: onChanged == null ? null : () => onChanged(!value),
      child: child,
    );
    if (!inset) {
      return tappable(Padding(padding: SettingsRow.boardPadding, child: row));
    }
    return tappable(
      Container(
        key: const ValueKey('settings-toggle-inset'),
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        decoration: BoxDecoration(
          color: t.raised,
          borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
          border: Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
        ),
        child: row,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return _board(t);
  }
}

/// Een melding in een eigen vlak (alleen-lezen, uitleg).
///
/// Een crème paneel met inkrand zonder schaduw (het informeert alleen); een
/// waarschuwing is perzik in plaats van amber (stickervel, regel 3: nooit
/// rood). Daan praat niet uit dit paneel: de hoofduitleg van een tab staat in
/// [SettingsDaan].
class SettingsNotice extends StatelessWidget {
  const SettingsNotice({
    super.key,
    required this.text,
    this.icon,
    this.title,
    this.warning = false,
  });

  final String text;
  final String? title;
  final IconData? icon;

  /// Perzik in plaats van crème.
  final bool warning;

  Widget _board(AssistjeTokens t) {
    final icon = this.icon;
    final title = this.title;
    return Container(
      key: const ValueKey('settings-notice-panel'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: warning ? AssistjeDesign.peach : t.raised,
        borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            AppIcon(
              icon,
              size: 18,
              color: warning ? AssistjeDesign.ink : t.ink,
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: warning ? AssistjeDesign.ink : t.ink,
                      ),
                    ),
                  ),
                Text(
                  text,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: warning
                        ? warning
                              ? AssistjeDesign.ink
                              : t.ink
                        : t.inkSoft,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.onFill(
      context,
      warning ? AssistjeDesign.peach : null,
    );
    return _board(t);
  }
}

/// Een keuze als kaartje met titel en uitleg (radio in de PWA).
///
/// Een tikbare witte sticker (ronding 14, inkrand) met schaduw 2 die bij
/// indrukken in zijn schaduw schuift; de gekozen is zon-geel zonder schaduw,
/// zoals de app-icoontegels op Profiel. Uitgeschakeld: geen schaduw.
class SettingsOptionTile extends StatefulWidget {
  const SettingsOptionTile({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.description,
  });

  final String title;
  final String? description;
  final bool selected;

  /// `null` = uitgeschakeld.
  final VoidCallback? onTap;

  @override
  State<SettingsOptionTile> createState() => _SettingsOptionTileState();
}

class _SettingsOptionTileState extends State<SettingsOptionTile> {
  bool _pressed = false;

  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  void didUpdateWidget(SettingsOptionTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onTap == null || widget.selected) _pressed = false;
  }

  Widget _board(AssistjeTokens t, AssistjeDesign design) {
    final selected = widget.selected;
    final description = widget.description;
    // Wat je kunt kiezen ligt op de grond; de keuze zelf ligt al plat.
    final lifted = widget.onTap != null && !selected;
    final pressed = _pressed && lifted;
    final offset = design.pressedOffset(StickerLift.dot);
    const ink = AssistjeDesign.ink;

    // Het rondje: wit met inkrand, gekozen met een inkstip.
    final dot = Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        // Empty while not chosen: a white dot looks switched on in dark.
        color: selected ? Colors.white : null,
        border: Border.all(
          color: selected ? ink : AssistjeTokens.of(context).ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      alignment: Alignment.center,
      child: selected
          ? Container(
              key: const ValueKey('settings-option-dot'),
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: ink,
              ),
            )
          : null,
    );

    return Semantics(
      button: true,
      selected: selected,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: lifted ? (_) => _press(true) : null,
        onTapUp: lifted ? (_) => _press(false) : null,
        onTapCancel: lifted ? () => _press(false) : null,
        child: AnimatedContainer(
          key: const ValueKey('settings-option-face'),
          duration: Duration(milliseconds: pressed ? 90 : 160),
          curve: Curves.easeOut,
          transform: pressed
              ? Matrix4.translationValues(offset.dx, offset.dy, 0)
              : Matrix4.identity(),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected
                ? AssistjeDesign.sun
                : AssistjeDesign.of(context).chip,
            borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
            border: Border.all(color: ink, width: AssistjeDesign.stickerBorder),
            boxShadow: lifted && !pressed
                ? design.shadow(StickerLift.dot)
                : const [],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              dot,
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: selected ? AssistjeDesign.ink : t.ink,
                      ),
                    ),
                    if (description != null)
                      Text(
                        description,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          color: selected
                              ? AssistjeTokens.onFill(
                                  context,
                                  AssistjeDesign.sun,
                                ).muted
                              : t.muted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final design = AssistjeDesign.of(context);
    return _board(t, design);
  }
}

/// Een label boven een invoerveld, 6 erboven. Smalle hoofdletters van 12 in
/// inkt (zoals de velden op het bord Profiel).
class SettingsFieldLabel extends StatelessWidget {
  const SettingsFieldLabel(this.text, {super.key, this.field});

  final String text;

  /// The field this label belongs to: it comes right below, and a screen reader
  /// hears [text] there ([NamedField]). `null` = a loose heading.
  final Widget? field;

  /// De letter van het label.
  static TextStyle boardStyle(BuildContext context) => DesignType.cond(
    fontSize: 12,
    color: AssistjeTokens.of(context).ink,
    height: 1.2,
    letterSpacing: 12 * 0.06,
  );

  @override
  Widget build(BuildContext context) {
    final title = Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text.toUpperCase(), style: boardStyle(context)),
    );
    final field = this.field;
    if (field == null) return title;
    return NamedField(name: text, title: title, field: field);
  }
}

/// Kleine uitlegtekst onder een veld. 13 `muted`, een fout 13/600 in
/// `dangerText`.
class SettingsHint extends StatelessWidget {
  const SettingsHint(this.text, {super.key, this.error = false});

  final String text;
  final bool error;

  /// Een veldfout: klein onder het veld, `dangerText` 600.
  static TextStyle boardErrorStyle(BuildContext context) => TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AssistjeDesign.of(context).danger,
  );

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        text,
        style: (error
            ? boardErrorStyle(context)
            : TextStyle(fontSize: 13, height: 1.35, color: t.muted)),
      ),
    );
  }
}

/// Getalkeuze: vaste knoppen plus een eigen getal (`NumberPicker`).
class NumberPicker extends StatefulWidget {
  const NumberPicker({
    super.key,
    required this.label,
    required this.value,
    required this.presets,
    required this.max,
    required this.onChanged,
    required this.keyPrefix,
    required this.labelFor,
    required this.unit,
    this.min = 1,
  });

  /// What the number is about; a screen reader says it at the free field.
  final String label;
  final int value;
  final List<int> presets;
  final int min;
  final int max;

  /// Tekst op een vaste keuze, zoals `24 uur`.
  final String Function(int value) labelFor;

  /// Eenheid achter het vrije veld, zoals `uur`.
  final String unit;

  /// `null` = uitgeschakeld.
  final ValueChanged<int>? onChanged;
  final String keyPrefix;

  @override
  State<NumberPicker> createState() => _NumberPickerState();
}

class _NumberPickerState extends State<NumberPicker> {
  late final TextEditingController _custom = TextEditingController(
    text: '${widget.value}',
  );

  @override
  void didUpdateWidget(NumberPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value &&
        int.tryParse(_custom.text) != widget.value) {
      _custom.text = '${widget.value}';
    }
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  void _submitCustom(String text) {
    final n = int.tryParse(text.trim());
    if (n == null) return;
    final clamped = n.clamp(widget.min, widget.max);
    if (clamped != n) _custom.text = '$clamped';
    if (clamped != widget.value) widget.onChanged?.call(clamped);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final enabled = widget.onChanged != null;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final h in widget.presets)
          StickerChoicePill(
            key: ValueKey('${widget.keyPrefix}-$h'),
            label: widget.labelFor(h),
            selected: widget.value == h,
            onTap: enabled ? () => widget.onChanged!(h) : null,
          ),
        // "of 45 min" stays together on one line.
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              l10n.settingsOr,
              style: TextStyle(fontSize: 14, color: t.muted),
            ),
            SizedBox(
              width: 72,
              child: Semantics(
                label: widget.label,
                child: TextField(
                  key: ValueKey('${widget.keyPrefix}-custom'),
                  controller: _custom,
                  enabled: enabled,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: _submitCustom,
                  onTapOutside: (_) {
                    FocusManager.instance.primaryFocus?.unfocus();
                    _submitCustom(_custom.text);
                  },
                ),
              ),
            ),
            Text(widget.unit, style: TextStyle(fontSize: 14, color: t.muted)),
          ],
        ),
      ],
    );
  }
}
