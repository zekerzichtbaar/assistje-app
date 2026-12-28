import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/theme/team_color.dart';
import '../../../../core/widgets/close_keyboard.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../profile/presentation/widgets/settings_group.dart';
import '../../data/models/settings_models.dart';
import 'color_picker.dart';
import 'settings_ui.dart';

/// Wat de Team-tab kan doen; elke actie geeft de fout terug of `null`.
class TeamTabActions {
  const TeamTabActions({
    required this.save,
    required this.pickLogo,
    required this.removeLogo,
    required this.copyLink,
    required this.shareLink,
    required this.rotateIcal,
    this.setMatchDuration,
  });

  final Future<Object?> Function(TeamBranding branding) save;

  /// Kiest en uploadt een logo; `null` als het lukte of werd afgebroken.
  final Future<Object?> Function() pickLogo;
  final Future<Object?> Function() removeLogo;
  final Future<void> Function(String url) copyLink;
  final Future<void> Function(String url, Rect? origin) shareLink;
  final Future<Object?> Function() rotateIcal;

  /// Minuten per speeldeel (`null` = die van de sport).
  final Future<Object?> Function(int? minutes)? setMatchDuration;
}

/// De formaties voor 8 tegen 8 (pupillen): daar hoort meestal een kortere
/// speelduur bij.
const Set<String> _eightASide = {'3-3-1', '2-3-2', '3-2-2'};

/// And for 6 against 6 (O8 to O10). Playing time: KNVB, season 2026/'27.
const Set<String> _sixASide = {'2-1-2', '2-2-1'};

/// Vaste keuzes voor de duur van een helft (of kwart).
const List<int> _durationPresets = [20, 25, 30, 35, 40, 45];

final RegExp _hex = RegExp(r'^#[0-9A-Fa-f]{6}$');

/// `#RRGGBB` van een kleur (hoofdletters, zonder alfa).
String _hexOf(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Teamnaam, logo, clubkleur en vaste opstelling (`TeamTab.tsx`), plus de
/// agenda-abonnementen (iCal).
class SettingsTeamTab extends StatefulWidget {
  const SettingsTeamTab({
    super.key,
    required this.settings,
    required this.readOnly,
    required this.actions,
    this.webUrl,
    this.guard,
  });

  /// Asks before unsaved changes get lost.
  final SheetGuard? guard;

  /// Het webadres van het team (`team.url`): om ook op de laptop te werken.
  final String? webUrl;

  final TeamSettings settings;
  final bool readOnly;
  final TeamTabActions actions;

  @override
  State<SettingsTeamTab> createState() => _SettingsTeamTabState();
}

class _SettingsTeamTabState extends State<SettingsTeamTab> {
  late final TextEditingController _name;
  late final TextEditingController _color;
  late String? _formation;
  late bool _logoFills;
  bool _saving = false;
  bool _logoBusy = false;
  bool _rotating = false;
  Object? _error;

  /// De kleurkiezer staat dicht tot je op de kleur tikt: hij is groot, en
  /// bij het vegen raak je hem anders per ongeluk.
  bool _colorOpen = false;

  SettingsTeam get _team => widget.settings.team;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: _team.name);
    _color = TextEditingController(text: _team.primaryColor.toUpperCase());
    _formation = _team.formation;
    _logoFills = _team.logoFills;
    _name.addListener(_typed);
    _guard.unsaved = () => _changed;
  }

  late final SheetGuard _guard = widget.guard ?? SheetGuard();

  bool get _changed =>
      !widget.readOnly &&
      (_name.text.trim() != _team.name ||
          _colorValue.toUpperCase() != _team.primaryColor.toUpperCase() ||
          _formation != _team.formation ||
          _logoFills != _team.logoFills);

  void _typed() => setState(() {});

  @override
  void didUpdateWidget(SettingsTeamTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.settings.team;
    // Een nieuw logo zet de kleur op de server: die overnemen.
    if (before.primaryColor != _team.primaryColor) {
      _color.text = _team.primaryColor.toUpperCase();
    }
    if (before.name != _team.name) _name.text = _team.name;
    if (before.formation != _team.formation) _formation = _team.formation;
    if (before.logoFills != _team.logoFills) _logoFills = _team.logoFills;
  }

  @override
  void dispose() {
    _name.dispose();
    _color.dispose();
    super.dispose();
  }

  String get _colorValue {
    final raw = _color.text.trim();
    return raw.startsWith('#') ? raw : '#$raw';
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    closeKeyboard();
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(
        () => _error = _LocalError('name', l10n.settingsTeamNameRequired),
      );
      return;
    }
    if (!_hex.hasMatch(_colorValue)) {
      setState(() {
        _error = _LocalError('primary_color', l10n.settingsColorInvalid);
        _colorOpen = true;
      });
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.actions.save(
      TeamBranding(
        name: name,
        primaryColor: _colorValue.toUpperCase(),
        formation: _formation,
        logoFills: _team.logoUrl == null ? null : _logoFills,
      ),
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = error;
      // Keurt de server de kleur af, dan moet je hem kunnen zien en wijzigen.
      if (_fieldError('primary_color') != null) _colorOpen = true;
    });
    if (error == null) {
      showSettingsSuccess(context, l10n.settingsSaved);
    } else {
      showSettingsError(context, error);
    }
  }

  Future<void> _pickLogo() async {
    setState(() => _logoBusy = true);
    final error = await widget.actions.pickLogo();
    if (!mounted) return;
    setState(() => _logoBusy = false);
    if (error != null) showSettingsError(context, error);
  }

  Future<void> _removeLogo() async {
    final l10n = AppLocalizations.of(context);
    if (!await confirmSettings(
      context,
      message: l10n.settingsLogoRemoveConfirm,
      confirmLabel: l10n.settingsRemove,
      destructive: true,
    )) {
      return;
    }
    setState(() => _logoBusy = true);
    final error = await widget.actions.removeLogo();
    if (!mounted) return;
    setState(() => _logoBusy = false);
    if (error != null) showSettingsError(context, error);
  }

  Future<void> _rotate() async {
    final l10n = AppLocalizations.of(context);
    if (!await confirmSettings(
      context,
      title: l10n.settingsIcalRotateTitle,
      message: l10n.settingsIcalRotateConfirm,
      confirmLabel: l10n.settingsIcalRotate,
      destructive: true,
    )) {
      return;
    }
    setState(() => _rotating = true);
    final error = await widget.actions.rotateIcal();
    if (!mounted) return;
    setState(() => _rotating = false);
    if (error == null) {
      showSettingsSuccess(context, l10n.settingsIcalRotated);
    } else {
      showSettingsError(context, error);
    }
  }

  String? _fieldError(String field) {
    final error = _error;
    if (error is _LocalError) return error.field == field ? error.text : null;
    return settingsFieldError(error, [field]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    final readOnly = widget.readOnly;
    final previewHex = _hex.hasMatch(_colorValue)
        ? _colorValue
        : _team.primaryColor;
    final formations = widget.settings.formations;
    // Tussen de delen van het formulier: een stippellijn (zoals in de sheets).
    const part = Padding(
      padding: EdgeInsets.symmetric(vertical: 14),
      child: StickerDivider(),
    );
    // Een veldfout klein onder het veld in `dangerText` 600.
    final errorStyle = SettingsHint.boardErrorStyle(context);
    final form = SettingsSection(
      key: const ValueKey('settings-team-card'),
      title: l10n.settingsTabTeam,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsFieldLabel(l10n.settingsLogo),
            _LogoRow(
              logoUrl: _team.logoUrl,
              busy: _logoBusy,
              onUpload: readOnly ? null : _pickLogo,
              onRemove: readOnly || _team.logoUrl == null ? null : _removeLogo,
            ),
            SettingsHint(l10n.settingsLogoHint),
            if (_team.logoUrl != null) ...[
              const SizedBox(height: 10),
              SettingsToggleRow(
                switchKey: const ValueKey('settings-logo-fills'),
                inset: true,
                title: l10n.settingsLogoFills,
                subtitle: l10n.settingsLogoFillsHint,
                value: _logoFills,
                onChanged: readOnly
                    ? null
                    : (v) => setState(() => _logoFills = v),
              ),
            ],
            part,
            SettingsFieldLabel(
              l10n.settingsTeamName,
              field: TextField(
                key: const ValueKey('settings-team-name'),
                controller: _name,
                enabled: !readOnly,
                maxLength: 120,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  isDense: true,
                  counterText: '',
                  errorText: _fieldError('name'),
                  errorStyle: errorStyle,
                ),
              ),
            ),
            part,
            SettingsFieldLabel(l10n.settingsColor),
            // Eén rij met de kleur; een tik klapt de kiezer open.
            _ColorRow(
              hex: previewHex,
              open: _colorOpen,
              onTap: readOnly
                  ? null
                  : () => setState(() => _colorOpen = !_colorOpen),
            ),
            if (_colorOpen) ...[
              const SizedBox(height: 12),
              // Een echte kleurkiezer, beginnend bij de clubkleur van het team.
              TeamColorPicker(
                key: const ValueKey('settings-color-picker'),
                color: TeamColor.toColor(previewHex),
                onChanged: readOnly
                    ? null
                    : (color) => setState(() => _color.text = _hexOf(color)),
              ),
              const SizedBox(height: 10),
              // Veld en voorbeeld even hoog, ook met grote tekst.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 120,
                      child: Semantics(
                        label: l10n.settingsColor,
                        child: TextField(
                          key: const ValueKey('settings-team-color'),
                          controller: _color,
                          enabled: !readOnly,
                          maxLength: 7,
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp('[#0-9A-Fa-f]'),
                            ),
                          ],
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            isDense: true,
                            counterText: '',
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StickerPreview(
                        hex: previewHex,
                        label: l10n.settingsColorPreview,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_fieldError('primary_color') case final error?)
              SettingsHint(error, error: true),
            SettingsHint(l10n.settingsColorHint),
            if (formations.isNotEmpty) ...[
              part,
              SettingsFieldLabel(l10n.settingsFormation),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final f in formations)
                    StickerChoicePill(
                      key: ValueKey('settings-formation-$f'),
                      label: '1-$f',
                      selected: _formation == f,
                      onTap: readOnly
                          ? null
                          : () => setState(() => _formation = f),
                    ),
                ],
              ),
              if (_fieldError('formation') case final error?)
                SettingsHint(error, error: true),
              SettingsHint(l10n.settingsFormationHint),
            ],
            if (!readOnly) ...[
              const SizedBox(height: 20),
              SettingsSaveButton(
                key: const ValueKey('settings-team-save'),
                label: l10n.settingsTeamSave,
                loading: _saving,
                onPressed: _save,
              ),
            ],
          ],
        ),
      ),
    );

    final ical = widget.settings.ical;
    final links = [
      if (ical.eventsUrl case final url?)
        (key: 'events', label: l10n.settingsIcalMatches, url: url),
      if (ical.trainingsUrl case final url?)
        (key: 'trainings', label: l10n.settingsIcalTrainings, url: url),
    ];

    final icalCard = SettingsSection(
      key: const ValueKey('settings-ical-card'),
      title: l10n.settingsIcalTitle,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.settingsIcalIntro,
              style: TextStyle(fontSize: 14, color: t.inkSoft),
            ),
            if (links.isEmpty)
              SettingsHint(l10n.settingsIcalNone)
            else
              for (final link in links) ...[
                // Een stippellijn boven elke link, van rand tot rand door de
                // binnenmarge (16) heen.
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: StickerDivider(bleed: 16),
                ),
                _IcalRow(
                  key: ValueKey('settings-ical-${link.key}'),
                  keyName: link.key,
                  label: link.label,
                  url: link.url,
                  onCopy: () async {
                    await widget.actions.copyLink(link.url);
                    if (context.mounted) {
                      showSettingsSuccess(context, l10n.settingsIcalCopied);
                    }
                  },
                  onShare: (origin) =>
                      widget.actions.shareLink(link.url, origin),
                ),
              ],
            if (!readOnly) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: SecondaryButton(
                  key: const ValueKey('settings-ical-rotate'),
                  label: l10n.settingsIcalRotate,
                  loading: _rotating,
                  icon: const PhosphorIcon(
                    PhosphorIconsBold.arrowsClockwise,
                    size: 16,
                  ),
                  onPressed: _rotate,
                ),
              ),
              SettingsHint(l10n.settingsIcalRotateHint),
            ],
          ],
        ),
      ),
    );

    final web = widget.webUrl;
    final webCard = web == null || web.isEmpty
        ? null
        : SettingsSection(
            key: const ValueKey('settings-web-card'),
            title: l10n.settingsWebTitle,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: _IcalRow(
                key: const ValueKey('settings-web'),
                keyName: 'web',
                label: l10n.settingsWebLabel,
                url: web.replaceFirst(RegExp('^https?://'), ''),
                icon: PhosphorIconsDuotone.laptop,
                onCopy: () async {
                  await widget.actions.copyLink(web);
                  if (context.mounted) {
                    showSettingsSuccess(context, l10n.settingsWebCopied);
                  }
                },
                onShare: (origin) => widget.actions.shareLink(web, origin),
              ),
            ),
          );

    final duration = widget.settings.matchDuration;
    final setDuration = widget.actions.setMatchDuration;
    final durationCard = duration == null
        ? null
        : SettingsSection(
            key: const ValueKey('settings-match-duration'),
            title: l10n.settingsMatchDurationTitle,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.settingsMatchDurationIntro(
                      duration.periodCount,
                      duration.periodLabel.toLowerCase(),
                      duration.defaultPeriodMinutes,
                    ),
                    style: TextStyle(fontSize: 14, color: t.inkSoft),
                  ),
                  // Een 8-tegen-8-formatie maar nog de volle speelduur: vaak
                  // spelen pupillen korter.
                  if (duration.periodMinutes == null)
                    for (final (formations, hint) in [
                      (_eightASide, l10n.settingsMatchDurationEightHint),
                      (_sixASide, l10n.settingsMatchDurationSixHint),
                    ])
                      if (formations.contains(_formation))
                        SettingsHint(
                          hint,
                          key: const ValueKey('settings-match-duration-hint'),
                        ),
                  const SizedBox(height: 10),
                  NumberPicker(
                    label: l10n.settingsMatchDurationTitle,
                    labelFor: l10n.settingsMatchDurationPreset,
                    unit: l10n.settingsMinuteUnit,
                    keyPrefix: 'settings-match-duration',
                    value: duration.effective,
                    presets: {
                      ..._durationPresets,
                      duration.defaultPeriodMinutes,
                    }.toList()..sort(),
                    min: 5,
                    max: 60,
                    onChanged: readOnly || setDuration == null
                        ? null
                        : (m) async {
                            final error = await setDuration(m);
                            if (error != null && context.mounted) {
                              showSettingsError(context, error);
                            }
                          },
                  ),
                  if (!readOnly) SettingsHint(l10n.settingsSavedAtOnce),
                ],
              ),
            ),
          );

    final gap = SizedBox(height: settingsGap(context));
    return LeaveGuard(
      guard: _guard,
      unsaved: _changed,
      fallback: AppRoutes.settings,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          form,
          if (durationCard != null) ...[gap, durationCard],
          if (webCard != null) ...[gap, webCard],
          gap,
          icalCard,
        ],
      ),
    );
  }
}

/// Een fout uit de eigen invoercheck (vóór de server).
class _LocalError {
  const _LocalError(this.field, this.text);

  final String field;
  final String text;
}

class _LogoRow extends StatelessWidget {
  const _LogoRow({
    required this.logoUrl,
    required this.busy,
    required this.onUpload,
    required this.onRemove,
  });

  final String? logoUrl;
  final bool busy;
  final VoidCallback? onUpload;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final url = logoUrl;
    return Row(
      children: [
        Container(
          key: const ValueKey('settings-logo-preview'),
          width: 64,
          height: 64,
          alignment: Alignment.center,
          clipBehavior: Clip.antiAlias,
          // Een wit vak met inkrand (alleen kijken, dus geen schaduw).
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
            border: Border.all(
              color: AssistjeDesign.ink,
              width: AssistjeDesign.stickerBorder,
            ),
          ),
          child: busy
              ? const AppSpinner()
              : url == null
              ? Text(
                  l10n.settingsLogoNone,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: AssistjeTokens.onFill(context, Colors.white).muted,
                  ),
                )
              : NetworkLogo(
                  url,
                  fallback: PhosphorIcon(
                    PhosphorIconsDuotone.imageBroken,
                    color: AssistjeTokens.onFill(context, Colors.white).muted,
                  ),
                ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              // `btn('secondary', 'sm')` en `btn('danger', 'sm')` (TeamTab.tsx).
              if (onUpload != null)
                SettingsButton(
                  key: const ValueKey('settings-logo-upload'),
                  label: l10n.settingsLogoUpload,
                  icon: const PhosphorIcon(
                    PhosphorIconsBold.uploadSimple,
                    size: 16,
                  ),
                  onPressed: busy ? null : onUpload,
                ),
              if (onRemove != null)
                SettingsButton(
                  key: const ValueKey('settings-logo-remove'),
                  label: l10n.settingsRemove,
                  variant: SettingsButtonVariant.danger,
                  icon: const PhosphorIcon(PhosphorIconsBold.trash, size: 16),
                  onPressed: busy ? null : onRemove,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Het voorbeeld als stickerknop in de gekozen kleur (inkrand, contrastletter),
/// zoals een primaire knop er straks uitziet. Je kunt er niet op tikken, dus
/// zonder schaduw (stickervel, regel 2).
/// De clubkleur dichtgeklapt: een vlakje in de kleur met de code, en
/// "Aanpassen" (open: "Klaar"). De hele rij is één knop.
class _ColorRow extends StatelessWidget {
  const _ColorRow({required this.hex, required this.open, required this.onTap});

  final String hex;
  final bool open;

  /// `null` = alleen kijken (demoteam of geen rechten).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final action = open ? l10n.settingsColorDone : l10n.settingsColorEdit;
    final under = largeText(context);
    final code = Text(hex.toUpperCase(), style: SettingsRow.boardTitleStyle(t));
    final actionRow = onTap == null
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  action,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: t.primaryText,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              PhosphorIcon(
                open ? PhosphorIconsBold.caretUp : PhosphorIconsBold.caretDown,
                size: 14,
                color: t.primaryText,
              ),
            ],
          );
    return TapInk(
      key: const ValueKey('settings-color-row'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
      child: Semantics(
        label: l10n.settingsColorRow(hex.toUpperCase()),
        value: onTap == null ? null : action,
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Container(
                key: const ValueKey('settings-color-swatch'),
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: TeamColor.toColor(hex),
                  borderRadius: BorderRadius.circular(
                    AssistjeDesign.buttonRadius,
                  ),
                  border: Border.all(
                    color: AssistjeDesign.ink,
                    width: AssistjeDesign.stickerBorder,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // With large text the action goes under the code, so the code
              // never breaks in the middle.
              Expanded(
                child: under
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [code, ?actionRow],
                      )
                    : Row(
                        children: [
                          Expanded(child: code),
                          if (actionRow != null) ...[
                            const SizedBox(width: 12),
                            actionRow,
                          ],
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StickerPreview extends StatelessWidget {
  const _StickerPreview({required this.hex, required this.label});

  final String hex;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('settings-color-preview'),
      constraints: const BoxConstraints(minHeight: 44),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: TeamColor.toColor(hex),
        borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: TeamColor.toColor(TeamColor.luminanceContrast(hex)),
        ),
      ),
    );
  }
}

class _IcalRow extends StatelessWidget {
  const _IcalRow({
    super.key,
    required this.keyName,
    required this.label,
    required this.url,
    required this.onCopy,
    required this.onShare,
    this.icon = PhosphorIconsDuotone.calendarBlank,
  });

  final IconData icon;
  final String keyName;
  final String label;
  final String url;
  final VoidCallback onCopy;
  final void Function(Rect? origin) onShare;

  /// Icoon in inkt, label 700 15, adres 13 `muted`, en kopiëren en delen als
  /// witte stickerknoppen van 44 met schaduw.
  Widget _board(BuildContext context, AppLocalizations l10n, AssistjeTokens t) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          AppIcon(icon, size: 22, color: t.ink),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: t.ink,
                  ),
                ),
                Text(
                  url,
                  maxLines: fitLines(context),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, height: 1.35, color: t.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StickerIconButton(
            tapKey: ValueKey('settings-ical-copy-$keyName'),
            label: l10n.settingsIcalCopy,
            icon: PhosphorIcon(PhosphorIconsBold.copy, size: 18, color: t.ink),
            onTap: onCopy,
          ),
          const SizedBox(width: 8),
          Builder(
            builder: (buttonContext) => StickerIconButton(
              tapKey: ValueKey('settings-ical-share-$keyName'),
              label: l10n.settingsIcalShare,
              icon: PhosphorIcon(
                PhosphorIconsBold.shareNetwork,
                size: 18,
                color: t.ink,
              ),
              onTap: () {
                final box = buttonContext.findRenderObject() as RenderBox?;
                onShare(
                  box == null
                      ? null
                      : box.localToGlobal(Offset.zero) & box.size,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return _board(context, l10n, t);
  }
}
