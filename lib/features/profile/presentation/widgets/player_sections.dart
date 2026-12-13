import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart'
    show SettingsHint;
import 'profile_ui.dart';
import 'settings_group.dart';

/// Wat het aanmaakformulier oplevert.
typedef PlayerDraft = ({String position, int? shirtNumber});

/// Opent de sheet "Speler-profiel aanmaken": positie (uit het sportprofiel;
/// zonder lijst een vrij veld) en een optioneel rugnummer. [onSubmit] geeft
/// de fout terug of `null`; de sheet sluit met `true` na een gelukte
/// aanroep.
Future<bool?> showAttachPlayerSheet(
  BuildContext context, {
  required Map<String, String> positions,
  required Future<Object?> Function(PlayerDraft draft) onSubmit,
}) => showAppSheet<bool>(
  context: context,
  title: AppLocalizations.of(context).profilePlayerCreateTitle,
  scrollable: true,
  builder: (context) =>
      _AttachPlayerForm(positions: positions, onSubmit: onSubmit),
);

class _AttachPlayerForm extends StatefulWidget {
  const _AttachPlayerForm({required this.positions, required this.onSubmit});

  final Map<String, String> positions;
  final Future<Object?> Function(PlayerDraft draft) onSubmit;

  @override
  State<_AttachPlayerForm> createState() => _AttachPlayerFormState();
}

class _AttachPlayerFormState extends State<_AttachPlayerForm> {
  final _shirt = TextEditingController();
  final _freePosition = TextEditingController();
  String? _position;
  String? _positionError;
  String? _shirtError;
  Object? _error;
  bool _busy = false;

  @override
  void dispose() {
    _shirt.dispose();
    _freePosition.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final position = widget.positions.isEmpty
        ? _freePosition.text.trim().toUpperCase()
        : _position;
    final shirtText = _shirt.text.trim();
    final shirt = shirtText.isEmpty ? null : int.tryParse(shirtText);
    final positionError = position == null || position.isEmpty
        ? l10n.profilePlayerPositionRequired
        : null;
    final shirtError =
        shirtText.isNotEmpty && (shirt == null || shirt < 1 || shirt > 99)
        ? l10n.profilePlayerShirtInvalid
        : null;
    if (positionError != null || shirtError != null) {
      unawaited(Haptics.error());
      setState(() {
        _positionError = positionError;
        _shirtError = shirtError;
      });
      return;
    }
    setState(() {
      _busy = true;
      _positionError = null;
      _shirtError = null;
      _error = null;
    });
    final error = await widget.onSubmit((
      position: position!,
      shirtNumber: shirt,
    ));
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
    // Veldfouten staan al bij het veld; al het andere als toast.
    if (profileFieldError(error, 'position') == null &&
        profileFieldError(error, 'shirt_number') == null) {
      showProfileError(context, l10n.profileSaveFailed, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final positionError =
        _positionError ?? profileFieldError(_error, 'position');
    final shirtError = _shirtError ?? profileFieldError(_error, 'shirt_number');

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Licht: een label zoals in de velden van het profiel (cond 12).
          if (dark)
            Text(
              l10n.profilePlayerPosition,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: t.inkSoft,
              ),
            )
          else
            Text(
              l10n.profilePlayerPosition.toUpperCase(),
              style: SettingsFieldRow.boardLabelStyle(t),
            ),
          const SizedBox(height: 8),
          if (widget.positions.isEmpty)
            TextField(
              key: const ValueKey('profile-player-position-free'),
              controller: _freePosition,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                hintText: l10n.profilePlayerPositionHint,
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final MapEntry(key: code, value: label)
                    in widget.positions.entries)
                  StickerChoicePill(
                    key: ValueKey('profile-player-position-$code'),
                    label: '$label ($code)',
                    selected: _position == code,
                    onTap: () {
                      unawaited(Haptics.selection());
                      setState(() => _position = code);
                    },
                  ),
              ],
            ),
          if (positionError != null) ...[
            const SizedBox(height: 4),
            Text(
              positionError,
              style: dark
                  ? const TextStyle(fontSize: 13, color: StatusColors.red600)
                  : SettingsHint.boardErrorStyle,
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('profile-player-shirt'),
            controller: _shirt,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(2),
            ],
            decoration: InputDecoration(
              hintText: l10n.profilePlayerShirt,
              errorText: shirtError,
              errorStyle: dark ? null : SettingsHint.boardErrorStyle,
            ),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            key: const ValueKey('profile-player-save'),
            label: l10n.profileSave,
            expand: true,
            loading: _busy,
            onPressed: _busy ? null : _submit,
          ),
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            child: Text(l10n.profileCancel),
          ),
        ],
      ),
    );
  }
}
