import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../event/application/event_detail_controller.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../application/attendance_controller.dart';
import '../../data/models/attendance_models.dart';
import 'attendance_ui.dart';

/// "Gast toevoegen" (`GuestModal.tsx`): kies een bestaande gast van het team
/// of maak een nieuwe aan (naam, rugnummer, positie uit het sportprofiel).
/// Geeft `true` terug als er een gast is toegevoegd.
///
/// In de taal van de sheets: een formulierfout zegt Daan bovenin, veldfouten
/// staan klein onder het veld; koppen en labels in cond, de twee delen
/// gescheiden door een stippellijn, bestaande gasten als tikbare stickers en
/// Toevoegen van 52.
Future<bool?> showGuestSheet(
  BuildContext context, {
  required EventKey eventKey,
  required Map<String, String> positions,
  required Future<Object?> Function(int playerId) onAddExisting,
  required Future<Object?> Function(NewGuest guest) onCreate,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppSheet<bool>(
    context: context,
    title: l10n.attendanceAddGuest,
    scrollable: true,
    builder: (context) => _GuestForm(
      eventKey: eventKey,
      positions: positions,
      onAddExisting: onAddExisting,
      onCreate: onCreate,
    ),
  );
}

class _GuestForm extends ConsumerStatefulWidget {
  const _GuestForm({
    required this.eventKey,
    required this.positions,
    required this.onAddExisting,
    required this.onCreate,
  });

  final EventKey eventKey;
  final Map<String, String> positions;
  final Future<Object?> Function(int playerId) onAddExisting;
  final Future<Object?> Function(NewGuest guest) onCreate;

  @override
  ConsumerState<_GuestForm> createState() => _GuestFormState();
}

class _GuestFormState extends ConsumerState<_GuestForm> {
  final _name = TextEditingController();
  final _shirt = TextEditingController();
  String? _position;
  bool _busy = false;
  Map<String, String> _fieldErrors = const {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _shirt.dispose();
    super.dispose();
  }

  Future<void> _run(Future<Object?> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = const {};
    });
    final error = await action();
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = false;
      if (error is ValidationException) {
        _fieldErrors = {
          for (final field in const [
            'name',
            'shirt_number',
            'position',
            'existing_player_id',
          ])
            field: ?error.fieldError(field),
        };
      }
      if (_fieldErrors.isEmpty) _error = attendanceErrorText(l10n, error);
    });
  }

  void _create() {
    final name = _name.text.trim();
    if (name.isEmpty || _busy) return;
    _run(
      () => widget.onCreate(
        NewGuest(
          name: name,
          shirtNumber: int.tryParse(_shirt.text.trim()),
          position: _position,
        ),
      ),
    );
  }

  /// Zie [showGuestSheet].
  Widget _board(BuildContext context, AsyncValue<List<GuestOption>> options) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final errorStyle = SettingsHint.boardErrorStyle(context);
    final error = _error;
    final positionError = _fieldErrors['position'];

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        container: true,
        header: true,
        child: Text(
          text.toUpperCase(),
          style: SettingsSection.boardTitleStyle(context),
        ),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: SettingsDaan(
              key: const ValueKey('guest-error'),
              text: error,
              inSheet: true,
            ),
          ),
        heading(l10n.attendanceExistingGuests),
        options.when(
          data: (list) => list.isEmpty
              ? Text(
                  l10n.attendanceExistingGuestsEmpty,
                  key: const ValueKey('guest-options-empty'),
                  style: TextStyle(fontSize: 13, height: 1.35, color: t.muted),
                )
              : Reveal(
                  child: Column(
                    key: const ValueKey('guest-options'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < list.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        _OptionTile(
                          option: list[i],
                          enabled: !_busy,
                          onTap: () =>
                              _run(() => widget.onAddExisting(list[i].id)),
                        ),
                      ],
                    ],
                  ),
                ),
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: SkeletonList(count: 2),
          ),
          error: (error, _) => Text(
            l10n.attendanceOptionsError,
            key: const ValueKey('guest-options-error'),
            style: TextStyle(fontSize: 13, height: 1.35, color: t.muted),
          ),
        ),
        const SizedBox(height: 18),
        const StickerDivider(),
        const SizedBox(height: 16),
        heading(l10n.attendanceNewGuest),
        SettingsFieldLabel(
          l10n.attendanceGuestName,
          field: TextField(
            key: const ValueKey('guest-name'),
            controller: _name,
            maxLength: 120,
            textCapitalization: TextCapitalization.words,
            autocorrect: false,
            enabled: !_busy,
            decoration: InputDecoration(
              counterText: '',
              errorText: _fieldErrors['name'],
              errorStyle: errorStyle,
            ),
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
                  SettingsFieldLabel(
                    l10n.attendanceGuestShirt,
                    field: TextField(
                      key: const ValueKey('guest-shirt'),
                      controller: _shirt,
                      enabled: !_busy,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(2),
                      ],
                      decoration: InputDecoration(
                        hintText: l10n.attendanceOptional,
                        errorText: _fieldErrors['shirt_number'],
                        errorStyle: errorStyle,
                        errorMaxLines: 3,
                      ),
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
                    SettingsFieldLabel(
                      l10n.attendanceGuestPosition,
                      field: AppSelectField<String?>(
                        key: const ValueKey('guest-position'),
                        value: _position,
                        sheetTitle: l10n.attendanceGuestPosition,
                        options: [
                          AppSelectOption(
                            value: null,
                            label: l10n.attendanceGuestPositionNone,
                          ),
                          for (final entry in widget.positions.entries)
                            AppSelectOption(
                              value: entry.key,
                              label: '${entry.key} · ${entry.value}',
                            ),
                        ],
                        onChanged: _busy
                            ? null
                            : (value) => setState(() => _position = value),
                      ),
                    ),
                    // De veldfout klein eronder, in dangerText (nooit het
                    // rood van het thema).
                    if (positionError != null)
                      SettingsHint(
                        positionError,
                        key: const ValueKey('guest-position-error'),
                        error: true,
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('guest-submit'),
          label: l10n.attendanceAdd,
          loading: _busy,
          onPressed: _name.text.trim().isEmpty || _busy ? null : _create,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final options = ref.watch(guestOptionsProvider(widget.eventKey));

    return _board(context, options);
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.option,
    required this.enabled,
    required this.onTap,
  });

  final GuestOption option;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final position = option.position?.trim() ?? '';
    // Een bestaande gast kies je met één tik, dus een sticker.
    return Semantics(
      button: true,
      child: EventChoiceSticker(
        key: ValueKey('guest-option-${option.id}'),
        onTap: enabled ? onTap : null,
        padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
        child: Row(
          children: [
            AppAvatar(
              name: option.name,
              size: 32,
              shirtNumber: option.shirtNumber,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    option.name,
                    maxLines: fitLines(context),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: t.ink,
                    ),
                  ),
                  if (position.isNotEmpty)
                    Text(
                      position,
                      style: TextStyle(fontSize: 12, color: t.muted),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PhosphorIcon(PhosphorIconsBold.plusCircle, size: 22, color: t.ink),
          ],
        ),
      ),
    );
  }
}
