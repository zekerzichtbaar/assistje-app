import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../profile/presentation/widgets/settings_group.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../data/models/player_management_models.dart';
import 'csv_import_form.dart';
import 'pm_ui.dart';

/// Wie er toegevoegd wordt; [csv] is het tabblad met de spelersimport.
enum AddPersonKind { player, trainer, spectator, csv }

/// Wat "Teamleden toevoegen" doet, losgekoppeld van de controller.
class AddPersonActions {
  const AddPersonActions({
    required this.createPlayer,
    required this.addTrainer,
    required this.addSpectator,
    required this.openTeamLink,
    required this.pickCsv,
    required this.importCsv,
  });

  final Future<Object?> Function(NewPlayer player) createPlayer;
  final Future<Object?> Function({required String name, required String email})
  addTrainer;
  final Future<Object?> Function({required String name, required String email})
  addSpectator;
  final VoidCallback openTeamLink;

  /// Kiest een CSV voor de import.
  final PickCsv pickCsv;

  /// `POST players/import`; ververst het overzicht.
  final ImportCsv importCsv;
}

/// "Teamleden toevoegen" (`CreatePersonSheet.tsx`): bovenaan de teamlink
/// (de snelste weg), daaronder één voor één een speler, trainer of
/// toeschouwer, of in bulk uit een CSV (tabblad "CSV", `ImportCsvForm.tsx`).
/// Geeft het soort terug dat is toegevoegd (niet bij de CSV: die toont zelf
/// de samenvatting).
///
/// Licht: de teamlink als tikbare sticker, labels in de smalle letter,
/// delen gescheiden door een stippellijn, vinkjes als stickervakjes, een
/// formulierfout uit Daans ballon bovenin het formulier en de hoofdknop
/// 52 hoog.
Future<AddPersonKind?> showAddPersonSheet(
  BuildContext context, {
  required Map<String, String> positions,
  required AddPersonActions actions,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppSheet<AddPersonKind>(
    context: context,
    title: l10n.pmAddTitle,
    scrollable: true,
    builder: (context) =>
        _AddPersonForm(positions: positions, actions: actions),
  );
}

class _AddPersonForm extends StatefulWidget {
  const _AddPersonForm({required this.positions, required this.actions});

  final Map<String, String> positions;
  final AddPersonActions actions;

  @override
  State<_AddPersonForm> createState() => _AddPersonFormState();
}

class _AddPersonFormState extends State<_AddPersonForm> {
  AddPersonKind _kind = AddPersonKind.player;
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _shirt = TextEditingController();
  String? _position;
  bool _isGuest = false;
  bool _sendInvite = false;

  /// "Ik heb toestemming" (verplicht voor een speler; een gast speelt bij
  /// zijn eigen team). De server legt het vast (`consent_records`).
  bool _consent = false;
  bool _busy = false;
  Map<String, String> _fieldErrors = const {};
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _shirt.dispose();
    super.dispose();
  }

  bool get _needsEmail => _kind != AddPersonKind.player || _sendInvite;

  Future<void> _submit() async {
    if (_busy || _kind == AddPersonKind.csv) return;
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    final email = _email.text.trim();
    final errors = <String, String>{
      if (name.isEmpty) 'name': l10n.pmNameRequired,
      if (_needsEmail && email.isEmpty) 'email': l10n.pmEmailRequired,
      if (_needsEmail && email.isNotEmpty && !looksLikeEmail(email))
        'email': l10n.pmEmailInvalid,
      if (_kind == AddPersonKind.player && !_isGuest && !_consent)
        'consent': l10n.pmConsentRequired,
    };
    if (errors.isNotEmpty) {
      setState(() {
        _fieldErrors = errors;
        _error = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = const {};
    });
    final kind = _kind;
    final error = switch (kind) {
      AddPersonKind.player => await widget.actions.createPlayer(
        NewPlayer(
          name: name,
          shirtNumber: int.tryParse(_shirt.text.trim()),
          position: _position,
          isGuest: _isGuest,
          sendInvite: _sendInvite,
          email: _sendInvite ? email : null,
          consent: !_isGuest && _consent,
        ),
      ),
      AddPersonKind.trainer => await widget.actions.addTrainer(
        name: name,
        email: email,
      ),
      AddPersonKind.spectator => await widget.actions.addSpectator(
        name: name,
        email: email,
      ),
      AddPersonKind.csv => null,
    };
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(kind);
      return;
    }
    setState(() {
      _busy = false;
      if (error is ValidationException) {
        _fieldErrors = {
          for (final field in const [
            'name',
            'email',
            'shirt_number',
            'position',
            'is_guest',
          ])
            field: ?error.fieldError(field),
        };
      }
      if (_fieldErrors.isEmpty) _error = pmErrorText(l10n, error);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TeamLinkHint(onOpen: widget.actions.openTeamLink),
        SizedBox(height: dark ? 16 : 18),
        Center(
          child: AppTabPills<AddPersonKind>(
            key: const ValueKey('pm-add-tabs'),
            tabs: [
              AppTabPill(
                value: AddPersonKind.player,
                label: l10n.pmAddTabPlayer,
              ),
              AppTabPill(
                value: AddPersonKind.trainer,
                label: l10n.pmAddTabTrainer,
              ),
              AppTabPill(
                value: AddPersonKind.spectator,
                label: l10n.pmAddTabSpectator,
              ),
              AppTabPill(value: AddPersonKind.csv, label: l10n.pmAddTabCsv),
            ],
            selected: _kind,
            onChanged: _busy
                ? (_) {}
                : (kind) => setState(() {
                    _kind = kind;
                    _fieldErrors = const {};
                    _error = null;
                  }),
          ),
        ),
        SizedBox(height: dark ? 16 : 18),
        if (_kind == AddPersonKind.csv)
          CsvImportForm(
            positions: widget.positions,
            pickCsv: widget.actions.pickCsv,
            importCsv: widget.actions.importCsv,
            onBusyChanged: (busy) => setState(() => _busy = busy),
          )
        else if (dark)
          ..._personFields(l10n, t)
        else
          ..._boardPersonFields(l10n, t),
      ],
    );
  }

  String get _submitLabel {
    final l10n = AppLocalizations.of(context);
    return switch (_kind) {
      AddPersonKind.player => l10n.pmAddPlayerSubmit,
      AddPersonKind.trainer => l10n.pmAddTrainerSubmit,
      AddPersonKind.spectator => l10n.pmAddSpectatorSubmit,
      // Het CSV-tabblad heeft een eigen formulier.
      AddPersonKind.csv => l10n.pmCsvSubmit,
    };
  }

  /// Licht: naam | (speler) rugnummer en positie | vinkjes | e-mail, met
  /// stippellijnen ertussen; een formulierfout zegt Daan bovenin.
  List<Widget> _boardPersonFields(AppLocalizations l10n, AssistjeTokens t) {
    final error = _error;
    final errorStyle = pmErrorStyle(context);
    return [
      if (error != null)
        pmFormError(context, error, key: const ValueKey('pm-add-error')),
      PmFieldLabel(l10n.pmFieldName),
      TextField(
        key: const ValueKey('pm-add-name'),
        controller: _name,
        maxLength: 120,
        enabled: !_busy,
        textCapitalization: TextCapitalization.words,
        autocorrect: false,
        decoration: InputDecoration(
          counterText: '',
          errorText: _fieldErrors['name'],
          errorStyle: errorStyle,
        ),
      ),
      pmPart(context, dark: 12),
      if (_kind == AddPersonKind.player)
        ..._boardPlayerFields(l10n, t)
      else
        Text(
          _kind == AddPersonKind.trainer
              ? l10n.pmTrainerHint
              : l10n.pmSpectatorHint,
          key: const ValueKey('pm-add-kind-hint'),
          style: TextStyle(fontSize: 13, height: 1.35, color: t.muted),
        ),
      if (_needsEmail) ...[
        const SizedBox(height: 14),
        PmFieldLabel(l10n.pmFieldEmail),
        TextField(
          key: const ValueKey('pm-add-email'),
          controller: _email,
          enabled: !_busy,
          maxLength: 255,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: InputDecoration(
            counterText: '',
            errorText: _fieldErrors['email'],
            errorStyle: errorStyle,
          ),
        ),
      ],
      const SizedBox(height: 20),
      SettingsSaveButton(
        key: const ValueKey('pm-add-submit'),
        label: _submitLabel,
        loading: _busy,
        onPressed: _busy ? null : _submit,
      ),
    ];
  }

  /// Licht: rugnummer en positie naast elkaar, dan de vinkjes als
  /// stickervakjes (gast, uitnodiging, toestemming).
  List<Widget> _boardPlayerFields(AppLocalizations l10n, AssistjeTokens t) {
    final errorStyle = pmErrorStyle(context);
    final consentError = _fieldErrors['consent'];
    const label = TextStyle(
      fontSize: 15,
      height: 1.35,
      fontWeight: FontWeight.w600,
      color: AssistjeDesign.ink,
    );
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PmFieldLabel(l10n.pmFieldShirt),
                TextField(
                  key: const ValueKey('pm-add-shirt'),
                  controller: _shirt,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                  ],
                  decoration: InputDecoration(
                    hintText: l10n.pmOptional,
                    errorText: _fieldErrors['shirt_number'],
                    errorStyle: errorStyle,
                    errorMaxLines: 3,
                  ),
                ),
              ],
            ),
          ),
          if (widget.positions.isNotEmpty) ...[
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PmFieldLabel(l10n.pmFieldPosition),
                  PositionDropdown(
                    key: const ValueKey('pm-add-position'),
                    positions: widget.positions,
                    value: _position,
                    errorText: _fieldErrors['position'],
                    onChanged: _busy
                        ? null
                        : (value) => setState(() => _position = value),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      pmPart(context, dark: 8),
      StickerCheckTile(
        key: const ValueKey('pm-add-guest'),
        value: _isGuest,
        titleText: l10n.pmFieldGuest,
        onChanged: _busy ? null : (v) => setState(() => _isGuest = v),
        title: Text(l10n.pmFieldGuest, style: label),
      ),
      StickerCheckTile(
        key: const ValueKey('pm-add-invite'),
        value: _sendInvite,
        titleText: '${l10n.pmSendInvite}. ${l10n.pmSendInviteHint}',
        onChanged: _busy ? null : (v) => setState(() => _sendInvite = v),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.pmSendInvite, style: label),
            Text(
              l10n.pmSendInviteHint,
              style: TextStyle(fontSize: 13, height: 1.35, color: t.muted),
            ),
          ],
        ),
      ),
      if (!_isGuest) ...[
        StickerCheckTile(
          key: const ValueKey('pm-add-consent'),
          value: _consent,
          titleText: l10n.pmConsent,
          onChanged: _busy ? null : (v) => setState(() => _consent = v),
          title: Text(l10n.pmConsent, style: label),
        ),
        if (consentError != null)
          Padding(
            key: const ValueKey('pm-add-consent-error'),
            padding: const EdgeInsets.only(left: 42),
            child: pmFieldHint(context, consentError),
          ),
      ],
    ];
  }

  List<Widget> _personFields(AppLocalizations l10n, AssistjeTokens t) => [
    if (_error != null)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          _error!,
          key: const ValueKey('pm-add-error'),
          style: const TextStyle(fontSize: 14, color: StatusColors.red600),
        ),
      ),
    PmFieldLabel(l10n.pmFieldName),
    TextField(
      key: const ValueKey('pm-add-name'),
      controller: _name,
      maxLength: 120,
      enabled: !_busy,
      textCapitalization: TextCapitalization.words,
      autocorrect: false,
      decoration: InputDecoration(
        counterText: '',
        errorText: _fieldErrors['name'],
      ),
    ),
    const SizedBox(height: 12),
    if (_kind == AddPersonKind.player) ..._playerFields(l10n, t),
    if (_kind != AddPersonKind.player)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          _kind == AddPersonKind.trainer
              ? l10n.pmTrainerHint
              : l10n.pmSpectatorHint,
          style: TextStyle(fontSize: 13, color: t.muted),
        ),
      ),
    if (_needsEmail) ...[
      PmFieldLabel(l10n.pmFieldEmail),
      TextField(
        key: const ValueKey('pm-add-email'),
        controller: _email,
        enabled: !_busy,
        maxLength: 255,
        keyboardType: TextInputType.emailAddress,
        autocorrect: false,
        decoration: InputDecoration(
          counterText: '',
          errorText: _fieldErrors['email'],
        ),
      ),
      const SizedBox(height: 12),
    ],
    const SizedBox(height: 8),
    PrimaryButton(
      key: const ValueKey('pm-add-submit'),
      label: switch (_kind) {
        AddPersonKind.player => l10n.pmAddPlayerSubmit,
        AddPersonKind.trainer => l10n.pmAddTrainerSubmit,
        AddPersonKind.spectator => l10n.pmAddSpectatorSubmit,
        // Het CSV-tabblad heeft een eigen formulier.
        AddPersonKind.csv => l10n.pmCsvSubmit,
      },
      expand: true,
      loading: _busy,
      onPressed: _busy ? null : _submit,
    ),
  ];

  List<Widget> _playerFields(AppLocalizations l10n, AssistjeTokens t) => [
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PmFieldLabel(l10n.pmFieldShirt),
              TextField(
                key: const ValueKey('pm-add-shirt'),
                controller: _shirt,
                enabled: !_busy,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(2),
                ],
                decoration: InputDecoration(
                  hintText: l10n.pmOptional,
                  errorText: _fieldErrors['shirt_number'],
                ),
              ),
            ],
          ),
        ),
        if (widget.positions.isNotEmpty) ...[
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PmFieldLabel(l10n.pmFieldPosition),
                PositionDropdown(
                  key: const ValueKey('pm-add-position'),
                  positions: widget.positions,
                  value: _position,
                  errorText: _fieldErrors['position'],
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _position = value),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
    const SizedBox(height: 8),
    CheckboxListTile.adaptive(
      key: const ValueKey('pm-add-guest'),
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: _isGuest,
      onChanged: _busy ? null : (v) => setState(() => _isGuest = v ?? false),
      title: Text(l10n.pmFieldGuest, style: const TextStyle(fontSize: 14)),
    ),
    CheckboxListTile.adaptive(
      key: const ValueKey('pm-add-invite'),
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: _sendInvite,
      onChanged: _busy ? null : (v) => setState(() => _sendInvite = v ?? false),
      title: Text(
        l10n.pmSendInvite,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        l10n.pmSendInviteHint,
        style: TextStyle(fontSize: 12, color: t.muted),
      ),
    ),
    if (!_isGuest)
      CheckboxListTile.adaptive(
        key: const ValueKey('pm-add-consent'),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _consent,
        onChanged: _busy ? null : (v) => setState(() => _consent = v ?? false),
        title: Text(l10n.pmConsent, style: const TextStyle(fontSize: 14)),
        subtitle: _fieldErrors['consent'] == null
            ? null
            : Text(
                _fieldErrors['consent']!,
                style: const TextStyle(
                  fontSize: 12,
                  color: StatusColors.red600,
                ),
              ),
      ),
    const SizedBox(height: 4),
  ];
}

/// Kiest een positiecode uit het sportprofiel (of geen).
class PositionDropdown extends StatelessWidget {
  const PositionDropdown({
    super.key,
    required this.positions,
    required this.value,
    required this.onChanged,
    this.errorText,
  });

  final Map<String, String> positions;
  final String? value;
  final ValueChanged<String?>? onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Een positie die de sport niet (meer) kent blijft kiesbaar.
    final options = {
      ...positions,
      if (value != null && !positions.containsKey(value)) value!: value!,
    };
    return AppSelectField<String?>(
      value: value,
      errorText: errorText,
      options: [
        AppSelectOption(value: null, label: l10n.pmPositionNone),
        for (final entry in options.entries)
          AppSelectOption(
            value: entry.key,
            label: entry.key == entry.value
                ? entry.key
                : '${entry.key} · ${entry.value}',
          ),
      ],
      onChanged: onChanged,
    );
  }
}

/// De snelste weg bovenin. Licht: een tikbare sticker (schaduw 4) met een
/// veldgroen rondje, "Teamlink openen" 700 15 en de uitleg 13; donker een
/// grijs vlak met een tekstknop.
class _TeamLinkHint extends StatelessWidget {
  const _TeamLinkHint({required this.onOpen});

  final VoidCallback onOpen;

  Widget _board(AppLocalizations l10n, AssistjeTokens t) => AppCard(
    key: const ValueKey('pm-add-open-teamlink'),
    onTap: onOpen,
    padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
    child: Semantics(
      button: true,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AssistjeDesign.grass,
              shape: BoxShape.circle,
              border: Border.all(
                color: AssistjeDesign.ink,
                width: AssistjeDesign.stickerBorder,
              ),
            ),
            alignment: Alignment.center,
            child: const PhosphorIcon(
              PhosphorIconsBold.linkSimple,
              size: 18,
              color: AssistjeDesign.ink,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.pmOpenTeamlink,
                  style: SettingsRow.boardTitleStyle(t).copyWith(fontSize: 15),
                ),
                Text(
                  l10n.pmAddTeamlinkHint,
                  style: SettingsRow.boardDetailStyle(t),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SettingsRow.boardChevron,
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    if (!AssistjeDesign.of(context).dark) return _board(l10n, t);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
      ),
      child: Row(
        children: [
          PhosphorIcon(
            PhosphorIconsDuotone.linkSimple,
            size: 22,
            color: t.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.pmAddTeamlinkHint,
              style: TextStyle(fontSize: 13, color: t.inkSoft),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            key: const ValueKey('pm-add-open-teamlink'),
            onPressed: onOpen,
            child: Text(l10n.pmOpenTeamlink),
          ),
        ],
      ),
    );
  }
}
