import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../data/models/player_management_models.dart';
import 'add_person_sheet.dart';
import 'pm_ui.dart';

/// "Speler bewerken" (`Trainer/Players/Edit.tsx`): naam, rugnummer, positie,
/// sterkte, geboortedatum, gast en e-mail. 422-fouten komen onder het veld.
/// Geeft `true` terug als er is opgeslagen.
///
/// Licht: labels in de smalle letter, delen gescheiden door een
/// stippellijn, sterkte als zon-gele sterren met inkrand, de geboortedatum
/// als crème veld met inkrand, gast als stickervakje, een formulierfout uit
/// Daans ballon bovenin en Opslaan 52 hoog.
Future<bool?> showPlayerEditSheet(
  BuildContext context, {
  required ManagedPlayer player,
  required Map<String, String> positions,
  required Future<Object?> Function(PlayerUpdate update) onSave,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppSheet<bool>(
    context: context,
    title: l10n.pmEditTitle,
    scrollable: true,
    builder: (context) =>
        _PlayerEditForm(player: player, positions: positions, onSave: onSave),
  );
}

class _PlayerEditForm extends StatefulWidget {
  const _PlayerEditForm({
    required this.player,
    required this.positions,
    required this.onSave,
  });

  final ManagedPlayer player;
  final Map<String, String> positions;
  final Future<Object?> Function(PlayerUpdate update) onSave;

  @override
  State<_PlayerEditForm> createState() => _PlayerEditFormState();
}

class _PlayerEditFormState extends State<_PlayerEditForm> {
  late final _name = TextEditingController(text: widget.player.name);
  late final _shirt = TextEditingController(
    text: widget.player.shirtNumber?.toString() ?? '',
  );
  late final _email = TextEditingController(text: widget.player.email ?? '');
  late String? _position = widget.player.position;
  late int? _strength = widget.player.strength;
  late bool _isGuest = widget.player.isGuest;
  late DateTime? _birthdate = DateTime.tryParse(widget.player.birthdate ?? '');
  bool _busy = false;
  Map<String, String> _fieldErrors = const {};
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _shirt.dispose();
    _email.dispose();
    super.dispose();
  }

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<void> _pickBirthdate() async {
    final now = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _birthdate ?? DateTime(now.year - 25),
      firstDate: DateTime(1920),
      lastDate: now.subtract(const Duration(days: 1)),
    );
    if (picked != null && mounted) setState(() => _birthdate = picked);
  }

  Future<void> _save() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    final email = _email.text.trim();
    final errors = <String, String>{
      if (name.isEmpty) 'name': l10n.pmNameRequired,
      if (email.isNotEmpty && !looksLikeEmail(email))
        'email': l10n.pmEmailInvalid,
    };
    if (errors.isNotEmpty) {
      setState(() => _fieldErrors = errors);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = const {};
    });
    final error = await widget.onSave(
      PlayerUpdate(
        name: name,
        shirtNumber: int.tryParse(_shirt.text.trim()),
        position: _position,
        birthdate: _birthdate == null ? null : _dateOnly(_birthdate!),
        email: email,
        strength: _strength,
        isGuest: _isGuest,
      ),
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      if (error is ValidationException) {
        _fieldErrors = {
          for (final field in const [
            'name',
            'shirt_number',
            'position',
            'strength',
            'birthdate',
            'email',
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
    if (!AssistjeDesign.of(context).dark) return _board(l10n, t);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _error!,
              key: const ValueKey('pm-edit-error'),
              style: const TextStyle(fontSize: 14, color: StatusColors.red600),
            ),
          ),
        PmFieldLabel(l10n.pmFieldName),
        TextField(
          key: const ValueKey('pm-edit-name'),
          controller: _name,
          enabled: !_busy,
          maxLength: 120,
          textCapitalization: TextCapitalization.words,
          autocorrect: false,
          decoration: InputDecoration(
            counterText: '',
            errorText: _fieldErrors['name'],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PmFieldLabel(l10n.pmFieldShirt),
                  TextField(
                    key: const ValueKey('pm-edit-shirt'),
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
            if (widget.positions.isNotEmpty || _position != null) ...[
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PmFieldLabel(l10n.pmFieldPosition),
                    PositionDropdown(
                      key: const ValueKey('pm-edit-position'),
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
        const SizedBox(height: 12),
        PmFieldLabel(l10n.pmFieldStrength),
        Row(
          key: const ValueKey('pm-edit-strength'),
          children: [
            for (var level = 1; level <= 5; level++)
              IconButton(
                key: ValueKey('pm-edit-strength-$level'),
                tooltip: '$level',
                onPressed: _busy
                    ? null
                    : () => setState(() => _strength = level),
                icon: Icon(
                  (_strength ?? 0) >= level
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  color: (_strength ?? 0) >= level
                      ? StatusColors.amber500
                      : t.muted,
                ),
              ),
          ],
        ),
        if (_fieldErrors['strength'] != null)
          Text(
            _fieldErrors['strength']!,
            style: const TextStyle(fontSize: 12, color: StatusColors.red600),
          ),
        const SizedBox(height: 8),
        PmFieldLabel(l10n.pmFieldBirthdate),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const ValueKey('pm-edit-birthdate'),
                onPressed: _busy ? null : _pickBirthdate,
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(
                  _birthdate == null
                      ? l10n.pmBirthdatePick
                      : DateFormat('d MMMM y', 'nl').format(_birthdate!),
                  style: TextStyle(color: _birthdate == null ? t.muted : t.ink),
                ),
              ),
            ),
            if (_birthdate != null)
              TextButton(
                key: const ValueKey('pm-edit-birthdate-clear'),
                onPressed: _busy
                    ? null
                    : () => setState(() => _birthdate = null),
                child: Text(l10n.pmClear),
              ),
          ],
        ),
        if (_fieldErrors['birthdate'] != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _fieldErrors['birthdate']!,
              style: const TextStyle(fontSize: 12, color: StatusColors.red600),
            ),
          ),
        const SizedBox(height: 4),
        CheckboxListTile.adaptive(
          key: const ValueKey('pm-edit-guest'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _isGuest,
          onChanged: _busy
              ? null
              : (v) => setState(() => _isGuest = v ?? false),
          title: Text(l10n.pmFieldGuest, style: const TextStyle(fontSize: 14)),
        ),
        PmFieldLabel(l10n.pmFieldEmail),
        TextField(
          key: const ValueKey('pm-edit-email'),
          controller: _email,
          enabled: !_busy,
          maxLength: 255,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: InputDecoration(
            counterText: '',
            hintText: l10n.pmOptional,
            errorText: _fieldErrors['email'],
          ),
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          key: const ValueKey('pm-edit-save'),
          label: l10n.pmSave,
          expand: true,
          loading: _busy,
          onPressed: _busy ? null : _save,
        ),
      ],
    );
  }

  /// Licht: naam, rugnummer en positie | sterkte en geboortedatum | gast
  /// en e-mail, met stippellijnen ertussen.
  Widget _board(AppLocalizations l10n, AssistjeTokens t) {
    final error = _error;
    final errorStyle = pmErrorStyle(context);
    final strength = _strength ?? 0;
    final strengthError = _fieldErrors['strength'];
    final birthdateError = _fieldErrors['birthdate'];
    return Column(
      key: const ValueKey('pm-edit-form'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null)
          pmFormError(context, error, key: const ValueKey('pm-edit-error')),
        PmFieldLabel(l10n.pmFieldName),
        TextField(
          key: const ValueKey('pm-edit-name'),
          controller: _name,
          enabled: !_busy,
          maxLength: 120,
          textCapitalization: TextCapitalization.words,
          autocorrect: false,
          decoration: InputDecoration(
            counterText: '',
            errorText: _fieldErrors['name'],
            errorStyle: errorStyle,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PmFieldLabel(l10n.pmFieldShirt),
                  TextField(
                    key: const ValueKey('pm-edit-shirt'),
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
            if (widget.positions.isNotEmpty || _position != null) ...[
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PmFieldLabel(l10n.pmFieldPosition),
                    PositionDropdown(
                      key: const ValueKey('pm-edit-position'),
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
        pmPart(context, dark: 12),
        PmFieldLabel(l10n.pmFieldStrength),
        Row(
          key: const ValueKey('pm-edit-strength'),
          children: [
            for (var level = 1; level <= 5; level++)
              IconButton(
                key: ValueKey('pm-edit-strength-$level'),
                tooltip: '$level',
                onPressed: _busy
                    ? null
                    : () => setState(() => _strength = level),
                icon: _BoardStar(filled: strength >= level),
              ),
          ],
        ),
        if (strengthError != null) pmFieldHint(context, strengthError),
        const SizedBox(height: 14),
        PmFieldLabel(l10n.pmFieldBirthdate),
        _BirthdateField(
          value: _birthdate,
          placeholder: l10n.pmBirthdatePick,
          label: l10n.pmFieldBirthdate,
          clearLabel: l10n.pmClear,
          onTap: _busy ? null : _pickBirthdate,
          onClear: _busy ? null : () => setState(() => _birthdate = null),
        ),
        if (birthdateError != null) pmFieldHint(context, birthdateError),
        pmPart(context, dark: 4),
        StickerCheckTile(
          key: const ValueKey('pm-edit-guest'),
          value: _isGuest,
          titleText: l10n.pmFieldGuest,
          onChanged: _busy ? null : (v) => setState(() => _isGuest = v),
          title: Text(
            l10n.pmFieldGuest,
            style: const TextStyle(
              fontSize: 15,
              height: 1.35,
              fontWeight: FontWeight.w600,
              color: AssistjeDesign.ink,
            ),
          ),
        ),
        const SizedBox(height: 12),
        PmFieldLabel(l10n.pmFieldEmail),
        TextField(
          key: const ValueKey('pm-edit-email'),
          controller: _email,
          enabled: !_busy,
          maxLength: 255,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: InputDecoration(
            counterText: '',
            hintText: l10n.pmOptional,
            errorText: _fieldErrors['email'],
            errorStyle: errorStyle,
          ),
        ),
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('pm-edit-save'),
          label: l10n.pmSave,
          loading: _busy,
          onPressed: _busy ? null : _save,
        ),
      ],
    );
  }
}

/// Een ster van de sterkte (licht): gevuld zon-geel met een inkrand, leeg
/// alleen de inkrand op de helft.
class _BoardStar extends StatelessWidget {
  const _BoardStar({required this.filled});

  final bool filled;

  @override
  Widget build(BuildContext context) {
    const size = 28.0;
    if (!filled) {
      return Icon(
        Icons.star_outline_rounded,
        size: size,
        color: AssistjeDesign.ink.withValues(alpha: 0.45),
      );
    }
    return const Stack(
      alignment: Alignment.center,
      children: [
        Icon(Icons.star_rounded, size: size, color: AssistjeDesign.sun),
        Icon(Icons.star_outline_rounded, size: size, color: AssistjeDesign.ink),
      ],
    );
  }
}

/// De geboortedatum als veld (licht): crème met inkrand en ronding 14,
/// zoals de datumvelden van een seizoen; geen schaduw (het is een veld).
/// Met een datum staat er een kruisje in om hem te wissen.
class _BirthdateField extends StatelessWidget {
  const _BirthdateField({
    required this.value,
    required this.placeholder,
    required this.label,
    required this.clearLabel,
    required this.onTap,
    required this.onClear,
  });

  final DateTime? value;
  final String placeholder;
  final String label;
  final String clearLabel;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final value = this.value;
    final text = value == null
        ? placeholder
        : DateFormat('d MMMM y', 'nl').format(value);
    return Semantics(
      button: true,
      label: label,
      value: value == null ? null : text,
      child: Material(
        key: const ValueKey('pm-edit-birthdate'),
        color: t.raised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
          side: const BorderSide(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: EdgeInsets.only(left: 14, right: value != null ? 2 : 14),
              child: Row(
                children: [
                  const Glyph(GlyphName.agenda, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: ExcludeSemantics(
                        child: Text(
                          text,
                          style: value == null
                              ? TextStyle(fontSize: 15, color: t.muted)
                              : TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: t.ink,
                                ),
                        ),
                      ),
                    ),
                  ),
                  if (value != null)
                    IconButton(
                      key: const ValueKey('pm-edit-birthdate-clear'),
                      tooltip: clearLabel,
                      onPressed: onClear,
                      icon: const Icon(
                        PhosphorIconsBold.x,
                        size: 16,
                        color: AssistjeDesign.ink,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
