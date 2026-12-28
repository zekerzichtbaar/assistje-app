import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../agenda/presentation/widgets/duty_icons.dart';
import '../../data/models/settings_models.dart';
import 'duty_glyphs.dart';
import 'settings_ui.dart';

/// De vier standen van "wie kan deze dienst doen" (`DutyPoolField.tsx`).
enum DutyPoolChoice {
  players,
  staff,
  spectators,
  custom;

  static DutyPoolChoice of(List<String> pool) {
    if (pool.contains(DutyPool.custom)) return custom;
    if (pool.contains(DutyPool.spectators)) return spectators;
    if (pool.contains(DutyPool.staff)) return staff;
    return players;
  }

  List<String> get pool => switch (this) {
    custom => const [DutyPool.custom],
    spectators => const [DutyPool.players, DutyPool.staff, DutyPool.spectators],
    staff => const [DutyPool.players, DutyPool.staff],
    players => const [DutyPool.players],
  };
}

/// Opent het formulier voor een nieuw ([initial] `null`) of bestaand
/// diensttype. [onSubmit] slaat op en geeft de fout terug (of `null`); de
/// sheet sluit met `true` als het lukte. Met [onDelete] staat "Verwijderen"
/// onderaan (wit met rode letters, eerst een vraag): tik op de rij = wijzigen,
/// weghalen in het venster, zoals overal.
Future<bool?> showDutyTypeSheet(
  BuildContext context, {
  required DutyTypeSetting? initial,
  required List<DutyPerson> people,
  required bool helpersEnabled,
  required Future<Object?> Function(DutyTypeInput input) onSubmit,
  Future<Object?> Function()? onDelete,
}) {
  final l10n = AppLocalizations.of(context);
  final guard = SheetGuard();
  return showAppSheet<bool>(
    context: context,
    scrollable: true,
    guard: guard,
    title: initial == null ? l10n.settingsDutyNew : l10n.settingsDutyEdit,
    builder: (context) => DutyTypeForm(
      initial: initial == null
          ? const DutyTypeInput(name: '')
          : DutyTypeInput.from(initial),
      isNew: initial == null,
      people: people,
      helpersEnabled: helpersEnabled,
      onSubmit: onSubmit,
      onDelete: onDelete,
      guard: guard,
    ),
  );
}

/// Het diensttype-formulier (`DutyTypeForm` in DutyTypesTab.tsx).
class DutyTypeForm extends StatefulWidget {
  const DutyTypeForm({
    super.key,
    required this.initial,
    required this.isNew,
    required this.people,
    required this.helpersEnabled,
    required this.onSubmit,
    this.onDelete,
    this.guard,
  });

  final SheetGuard? guard;
  final DutyTypeInput initial;
  final bool isNew;
  final List<DutyPerson> people;
  final bool helpersEnabled;
  final Future<Object?> Function(DutyTypeInput input) onSubmit;

  /// Verwijderen (doet het verzoek, geeft de fout terug); `null` = geen knop.
  final Future<Object?> Function()? onDelete;

  @override
  State<DutyTypeForm> createState() => _DutyTypeFormState();
}

class _DutyTypeFormState extends State<DutyTypeForm> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initial.name,
  );
  late String? _icon = widget.initial.icon;
  late DutyMode _mode = widget.initial.mode;
  late DutyScope _scope = widget.initial.scope;
  late bool _awayOnly = widget.initial.awayOnly;
  late bool _autoRotate = widget.initial.autoRotate;
  late DutyOnUnavailable _onUnavailable = widget.initial.onUnavailable;
  late List<String> _pool = [...widget.initial.pool];
  late List<String> _members = [...widget.initial.poolMembers];
  bool _saving = false;
  Object? _error;
  String? _nameError;
  final _nameKey = GlobalKey();

  DutyTypeInput get _input => DutyTypeInput(
    name: _name.text.trim(),
    icon: _icon,
    mode: _mode,
    scope: _scope,
    awayOnly: _awayOnly,
    autoRotate: _autoRotate,
    onUnavailable: _onUnavailable,
    pool: _pool,
    poolMembers: _members,
  );

  @override
  void initState() {
    super.initState();
    final saved = jsonEncode(_input.toJson());
    widget.guard?.unsaved = () => jsonEncode(_input.toJson()) != saved;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _rotates =>
      _mode == DutyMode.individual && _scope == DutyScope.match;

  void _setMode(DutyMode mode) => setState(() {
    _mode = mode;
    if (mode != DutyMode.individual) _autoRotate = false;
    // Een groepsdienst kent geen eigen keuze: daar ís de groep de lijst.
    if (mode == DutyMode.group && _pool.contains(DutyPool.custom)) {
      _pool = [
        DutyPool.players,
        if (_pool.contains(DutyPool.guests)) DutyPool.guests,
      ];
    }
  });

  void _setScope(DutyScope scope) => setState(() {
    _scope = scope;
    if (scope == DutyScope.free) _autoRotate = false;
  });

  void _pickPool(DutyPoolChoice choice) => setState(() {
    _pool = [
      ...choice.pool,
      if (_pool.contains(DutyPool.guests)) DutyPool.guests,
    ];
  });

  void _toggleMember(String key) => setState(() {
    _members = _members.contains(key)
        ? [
            for (final m in _members)
              if (m != key) m,
          ]
        : [..._members, key];
  });

  void _toggleGuests(bool on) => setState(() {
    _pool = on
        ? [..._pool, DutyPool.guests]
        : [
            for (final g in _pool)
              if (g != DutyPool.guests) g,
          ];
  });

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = l10n.settingsDutyNameRequired);
      showFirstFormError(_nameKey);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
      _nameError = null;
    });
    final error = await widget.onSubmit(_input);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _saving = false;
      _error = error;
      _nameError = settingsFieldError(error, ['name']);
    });
    if (_nameError == null) showSettingsError(context, error);
  }

  Future<void> _delete() async {
    final onDelete = widget.onDelete;
    if (onDelete == null) return;
    final l10n = AppLocalizations.of(context);
    if (!await confirmSettings(
      context,
      message: l10n.settingsDutyDeleteConfirm(widget.initial.name),
      confirmLabel: l10n.settingsRemove,
      destructive: true,
    )) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await onDelete();
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _saving = false);
    showSettingsError(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final choice = DutyPoolChoice.of(_pool);
    final choices = _mode == DutyMode.group
        ? DutyPoolChoice.values.where((c) => c != DutyPoolChoice.custom)
        : DutyPoolChoice.values;

    String choiceLabel(DutyPoolChoice c) => switch (c) {
      DutyPoolChoice.players => l10n.settingsDutyPoolPlayers,
      DutyPoolChoice.staff => l10n.settingsDutyPoolStaff,
      DutyPoolChoice.spectators => l10n.settingsDutyPoolSpectators,
      DutyPoolChoice.custom => l10n.settingsDutyPoolCustom,
    };
    String choiceHint(DutyPoolChoice c) => switch (c) {
      DutyPoolChoice.players => l10n.settingsDutyPoolPlayersHint,
      DutyPoolChoice.staff => l10n.settingsDutyPoolStaffHint,
      DutyPoolChoice.spectators => l10n.settingsDutyPoolSpectatorsHint,
      DutyPoolChoice.custom =>
        _members.isEmpty
            ? l10n.settingsDutyPoolCustomEmpty
            : l10n.settingsDutyPoolCustomHint,
    };
    String? groupHeading(String kind) => switch (kind) {
      'staff' => l10n.settingsDutyPeopleStaff,
      'spectator' => l10n.settingsDutyPeopleSpectators,
      _ => null,
    };

    // Tussen de delen: een stippellijn (zoals de boete- en dienstsheets).

    const gap = Padding(
      padding: EdgeInsets.symmetric(vertical: 14),
      child: StickerDivider(),
    );
    final formError = _error != null && _nameError == null
        ? settingsErrorText(l10n, _error)
        : null;

    return Column(
      key: const ValueKey('settings-duty-form'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Een fout die niet bij een veld hoort zegt Daan bovenin.
        if (formError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SettingsDaan(
              key: const ValueKey('settings-duty-form-error'),
              text: formError,
              inSheet: true,
            ),
          ),
        SettingsFieldLabel(
          l10n.settingsDutyName,
          key: _nameKey,
          field: TextField(
            key: const ValueKey('settings-duty-name'),
            controller: _name,
            autofocus: widget.isNew,
            maxLength: 80,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              isDense: true,
              counterText: '',
              hintText: l10n.settingsDutyNameHint,
              errorText: _nameError,
              errorStyle: SettingsHint.boardErrorStyle(context),
            ),
          ),
        ),
        gap,
        SettingsFieldLabel(l10n.settingsDutyIcon),
        Wrap(
          // Ruimte voor de schaduw van 2.
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final key in dutyIconKeys)
              _IconChoice(
                key: ValueKey('settings-duty-icon-$key'),
                // Hetzelfde getekende icoon als in de agenda.
                glyph: dutyGlyphFor(key),
                selected: _icon == key,
                label: dutyIconName(key),
                onTap: () => setState(() => _icon = _icon == key ? null : key),
              ),
          ],
        ),
        gap,
        SettingsFieldLabel(l10n.settingsDutyMode),
        SettingsOptionTile(
          key: const ValueKey('settings-duty-mode-group'),
          title: l10n.settingsDutyModeGroup,
          description: l10n.settingsDutyModeGroupHint,
          selected: _mode == DutyMode.group,
          onTap: () => _setMode(DutyMode.group),
        ),
        const SizedBox(height: 8),
        SettingsOptionTile(
          key: const ValueKey('settings-duty-mode-individual'),
          title: l10n.settingsDutyModeIndividual,
          description: l10n.settingsDutyModeIndividualHint,
          selected: _mode == DutyMode.individual,
          onTap: () => _setMode(DutyMode.individual),
        ),
        const SizedBox(height: 8),
        SettingsOptionTile(
          key: const ValueKey('settings-duty-mode-multi'),
          title: l10n.settingsDutyModeMulti,
          description: l10n.settingsDutyModeMultiHint,
          selected: _mode == DutyMode.multi,
          onTap: () => _setMode(DutyMode.multi),
        ),
        gap,
        SettingsFieldLabel(l10n.settingsDutyScope),
        SettingsOptionTile(
          key: const ValueKey('settings-duty-scope-free'),
          title: l10n.settingsDutyScopeFree,
          description: l10n.settingsDutyScopeFreeHint,
          selected: _scope == DutyScope.free,
          onTap: () => _setScope(DutyScope.free),
        ),
        const SizedBox(height: 8),
        SettingsOptionTile(
          key: const ValueKey('settings-duty-scope-match'),
          title: l10n.settingsDutyScopeMatch,
          description: l10n.settingsDutyScopeMatchHint,
          selected: _scope == DutyScope.match,
          onTap: () => _setScope(DutyScope.match),
        ),
        // Alleen bij een wedstrijd; bij losse datums gaat hij als `false` mee.
        if (_scope == DutyScope.match) ...[
          const SizedBox(height: 8),
          SettingsToggleRow(
            switchKey: const ValueKey('settings-duty-away-only'),
            inset: true,
            title: l10n.settingsDutyAwayOnly,
            subtitle: l10n.settingsDutyAwayOnlyHint,
            value: _awayOnly,
            onChanged: (v) => setState(() => _awayOnly = v),
          ),
        ],
        if (_rotates) ...[
          gap,
          SettingsFieldLabel(l10n.settingsDutyTurn),
          SettingsToggleRow(
            switchKey: const ValueKey('settings-duty-auto-rotate'),
            inset: true,
            title: l10n.settingsDutyAutoRotate,
            subtitle: l10n.settingsDutyAutoRotateHint,
            value: _autoRotate,
            onChanged: (v) => setState(() => _autoRotate = v),
          ),
          const SizedBox(height: 12),
          SettingsFieldLabel(l10n.settingsDutyOnUnavailable),
          SettingsOptionTile(
            key: const ValueKey('settings-duty-unavailable-reassign'),
            title: l10n.settingsDutyReassign,
            description: l10n.settingsDutyReassignHint,
            selected: _onUnavailable == DutyOnUnavailable.reassign,
            onTap: () =>
                setState(() => _onUnavailable = DutyOnUnavailable.reassign),
          ),
          const SizedBox(height: 8),
          SettingsOptionTile(
            key: const ValueKey('settings-duty-unavailable-notify'),
            title: l10n.settingsDutyNotify,
            description: l10n.settingsDutyNotifyHint,
            selected: _onUnavailable == DutyOnUnavailable.notify,
            onTap: () =>
                setState(() => _onUnavailable = DutyOnUnavailable.notify),
          ),
        ],
        if (widget.helpersEnabled) ...[
          gap,
          SettingsFieldLabel(l10n.settingsDutyPool),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in choices)
                StickerChoicePill(
                  key: ValueKey('settings-duty-pool-${c.name}'),
                  label: choiceLabel(c),
                  selected: choice == c,
                  onTap: () => _pickPool(c),
                ),
            ],
          ),
          if (choice == DutyPoolChoice.custom) ...[
            for (final kind in const ['player', 'staff', 'spectator'])
              if (widget.people.where((p) => p.kind == kind).toList()
                  case final list when list.isNotEmpty) ...[
                const SizedBox(height: 10),
                if (groupHeading(kind) case final heading?)
                  SettingsFieldLabel(heading),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final person in list)
                      StickerChoicePill(
                        key: ValueKey('settings-duty-member-${person.key}'),
                        label: person.name,
                        selected: _members.contains(person.key),
                        onTap: () => _toggleMember(person.key),
                      ),
                  ],
                ),
              ],
          ],
          SettingsHint(choiceHint(choice)),
          SettingsHint(l10n.settingsDutyPoolFooter),
        ],
        gap,
        SettingsToggleRow(
          switchKey: const ValueKey('settings-duty-guests'),
          inset: true,
          title: l10n.settingsDutyGuests,
          subtitle: l10n.settingsDutyGuestsHint,
          value: _pool.contains(DutyPool.guests),
          onChanged: _toggleGuests,
        ),

        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('settings-duty-submit'),
          label: widget.isNew ? l10n.settingsDutyAdd : l10n.settingsSave,
          loading: _saving,
          onPressed: _submit,
        ),
        const SizedBox(height: 8),
        if (!widget.isNew && widget.onDelete != null) ...[
          DangerButton(
            key: const ValueKey('settings-duty-form-delete'),
            label: l10n.settingsRemove,
            expand: true,
            onPressed: _saving ? null : _delete,
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

/// Eén icoon om te kiezen. Een witte sticker van 44 (ronding 12, inkrand) met
/// schaduw 2 die bij indrukken in zijn schaduw schuift; het gekozen icoon is
/// zon-geel zonder schaduw.
class _IconChoice extends StatefulWidget {
  const _IconChoice({
    super.key,
    required this.glyph,
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final GlyphName glyph;
  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  State<_IconChoice> createState() => _IconChoiceState();
}

class _IconChoiceState extends State<_IconChoice> {
  bool _pressed = false;

  void _press(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  Widget _board(AssistjeDesign design) {
    final selected = widget.selected;
    final pressed = _pressed && !selected;
    final offset = design.pressedOffset(StickerLift.dot);
    return Semantics(
      button: true,
      selected: selected,
      label: widget.label,
      child: TapArea(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        child: AnimatedContainer(
          key: const ValueKey('settings-duty-icon-face'),
          duration: Duration(milliseconds: pressed ? 90 : 160),
          curve: Curves.easeOut,
          width: 44,
          height: 44,
          alignment: Alignment.center,
          transform: pressed
              ? Matrix4.translationValues(offset.dx, offset.dy, 0)
              : Matrix4.identity(),
          decoration: BoxDecoration(
            color: selected
                ? AssistjeDesign.sun
                : AssistjeDesign.of(context).chip,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AssistjeDesign.ink,
              width: AssistjeDesign.stickerBorder,
            ),
            boxShadow: selected || pressed
                ? const []
                : design.shadow(StickerLift.dot),
          ),
          child: Glyph(widget.glyph, size: 22),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final design = AssistjeDesign.of(context);
    return _board(design);
  }
}
