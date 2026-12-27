import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../data/models/seasons_models.dart';
import 'seasons_ui.dart';

/// Max. lengte van het seizoenslabel (zoals de API).
const int seasonLabelMaxLength = 16;

/// Opent "Seizoen bewerken": naam en grenzen van het lopende seizoen
/// (`SeasonForm` in SeasonTab.tsx). [onSubmit] geeft de fout terug of
/// `null`; de sheet sluit met `true` na een gelukte aanroep.
Future<bool?> showSeasonFormSheet(
  BuildContext context, {
  required Season season,
  required Future<Object?> Function(SeasonUpdate update) onSubmit,
}) {
  final guard = SheetGuard();
  return showAppSheet<bool>(
    context: context,
    title: AppLocalizations.of(context).seasonsSeasonFormTitle,
    scrollable: true,
    guard: guard,
    builder: (context) =>
        _SeasonForm(season: season, onSubmit: onSubmit, guard: guard),
  );
}

class _SeasonForm extends StatefulWidget {
  const _SeasonForm({
    required this.season,
    required this.onSubmit,
    required this.guard,
  });

  final Season season;
  final Future<Object?> Function(SeasonUpdate update) onSubmit;
  final SheetGuard guard;

  @override
  State<_SeasonForm> createState() => _SeasonFormState();
}

class _SeasonFormState extends State<_SeasonForm> {
  late final TextEditingController _label = TextEditingController(
    text: widget.season.label,
  );
  late DateTime? _from = parseSeasonDate(widget.season.startsOn);
  late DateTime? _to = parseSeasonDate(widget.season.endsOn);
  String? _labelError;
  String? _datesError;
  Object? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final season = widget.season;
    widget.guard.unsaved = () =>
        _label.text != season.label ||
        _from != parseSeasonDate(season.startsOn) ||
        _to != parseSeasonDate(season.endsOn);
  }

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  Future<void> _pick({required bool from}) async {
    unawaited(Haptics.selection());
    final picked = await pickSeasonDate(
      context,
      initial: from ? _from : (_to ?? _from),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _datesError = null;
      if (from) {
        _from = picked;
      } else {
        _to = picked;
      }
    });
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final label = _label.text.trim();
    final from = _from;
    final to = _to;
    final labelError = label.isEmpty ? l10n.seasonsLabelRequired : null;
    final datesError = from == null || to == null
        ? l10n.seasonsDatesRequired
        : (!to.isAfter(from) ? l10n.seasonsEndBeforeStart : null);
    if (labelError != null || datesError != null) {
      unawaited(Haptics.error());
      setState(() {
        _labelError = labelError;
        _datesError = datesError;
      });
      return;
    }
    setState(() {
      _busy = true;
      _labelError = null;
      _datesError = null;
      _error = null;
    });
    final error = await widget.onSubmit(
      SeasonUpdate(
        label: label,
        startsOn: isoSeasonDate(from!),
        endsOn: isoSeasonDate(to!),
      ),
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
    if (_inline(error)) {
      unawaited(Haptics.error());
    } else {
      showSeasonsError(context, error);
    }
  }

  static bool _inline(Object? error) =>
      seasonsFieldError(error, ['label', 'starts_on', 'ends_on']) != null ||
      isSeasonsFormLevel(error);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final labelError = _labelError ?? seasonsFieldError(_error, ['label']);
    final fromError = seasonsFieldError(_error, ['starts_on']);
    final toError = seasonsFieldError(_error, ['ends_on']);
    final formError = isSeasonsFormLevel(_error)
        ? seasonsErrorText(l10n, _error)
        : null;
    final datesError = _datesError;
    // Naam | datums | uitleg, gescheiden door een stippellijn.
    final gap = seasonsSheetGap(context);

    return Padding(
      key: const ValueKey('season-form'),
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (formError != null)
            SeasonsFormError(
              formError,
              key: const ValueKey('season-form-error'),
            ),
          SettingsFieldLabel(
            l10n.seasonsLabel,
            field: TextField(
              key: const ValueKey('season-label'),
              controller: _label,
              enabled: !_busy,
              inputFormatters: [
                LengthLimitingTextInputFormatter(seasonLabelMaxLength),
              ],
              decoration: InputDecoration(
                hintText: l10n.seasonsLabelHint,
                errorText: labelError,
                errorStyle: SettingsHint.boardErrorStyle(context),
              ),
            ),
          ),
          gap,
          SeasonDateField(
            key: const ValueKey('season-from'),
            label: l10n.seasonsStartsOn,
            value: _from,
            placeholder: l10n.seasonsPickDate,
            error: fromError,
            onTap: _busy ? null : () => _pick(from: true),
          ),
          const SizedBox(height: 12),
          SeasonDateField(
            key: const ValueKey('season-to'),
            label: l10n.seasonsEndsOn,
            value: _to,
            placeholder: l10n.seasonsPickDate,
            error: toError,
            onTap: _busy ? null : () => _pick(from: false),
          ),
          if (datesError != null)
            SettingsHint(
              datesError,
              key: const ValueKey('season-dates-error'),
              error: true,
            ),
          gap,
          // Een crème paneel met inkrand zonder schaduw (het informeert
          // alleen).
          SettingsNotice(
            key: const ValueKey('season-form-note'),
            text: l10n.seasonsSeasonFormNote,
          ),
          const SizedBox(height: 20),
          SettingsSaveButton(
            key: const ValueKey('season-save'),
            label: l10n.seasonsSave,
            loading: _busy,
            onPressed: _busy ? null : _submit,
          ),
        ],
      ),
    );
  }
}
