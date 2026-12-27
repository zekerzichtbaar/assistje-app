import 'package:flutter/material.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/widgets/close_keyboard.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import 'report_ui.dart';

/// De cijfers van één speler invullen: de hoofdcijfers en daaronder de
/// tellingen per groep, met de kolommen uit het verslag (`stat_columns`).
/// Sluit met `true` als het opgeslagen is.
Future<bool?> showPlayerStatsSheet(
  BuildContext context, {
  required String playerName,
  required List<String> columns,
  required Map<String, int> values,
  required Future<Object?> Function(Map<String, int> values) onSave,
}) {
  final guard = SheetGuard();
  return showAppSheet<bool>(
    context: context,
    title: playerName,
    scrollable: true,
    guard: guard,
    builder: (context) => PlayerStatsForm(
      columns: columns,
      values: values,
      onSave: onSave,
      guard: guard,
    ),
  );
}

class PlayerStatsForm extends StatefulWidget {
  const PlayerStatsForm({
    super.key,
    required this.columns,
    required this.values,
    required this.onSave,
    required this.guard,
  });

  final List<String> columns;
  final Map<String, int> values;
  final Future<Object?> Function(Map<String, int> values) onSave;
  final SheetGuard guard;

  @override
  State<PlayerStatsForm> createState() => _PlayerStatsFormState();
}

class _PlayerStatsFormState extends State<PlayerStatsForm> {
  late final Map<String, TextEditingController> _fields = {
    for (final column in widget.columns)
      column: TextEditingController(
        text: (widget.values[column] ?? 0) == 0
            ? ''
            : '${widget.values[column]}',
      ),
  };
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    widget.guard.unsaved = () => _fields.entries.any(
      (field) =>
          (parseReportNumber(field.value.text) ?? 0) !=
          (widget.values[field.key] ?? 0),
    );
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    closeKeyboard();
    setState(() {
      _busy = true;
      _error = null;
    });
    final values = {
      for (final MapEntry(:key, :value) in _fields.entries)
        key: parseReportNumber(value.text) ?? 0,
    };
    final error = await widget.onSave(values);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = error is ValidationException ? error : null;
    });
    reportSheetFailure(context, error);
  }

  /// De 422-melding voor [column] (`stats.0.<kolom>`).
  String? _fieldError(String column) =>
      reportFieldError(_error, 'stats.0.$column');

  /// Een eventuele formulierfout zegt Daan bovenin; per groep een kop in cond,
  /// de vakken met hun label erboven, de groepen gescheiden door een
  /// stippellijn; Opslaan 52 hoog.
  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final error = _error;
    final groups = groupStatColumns(widget.columns);
    final fieldErrors =
        error != null &&
        widget.columns.any((column) => _fieldError(column) != null);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null && !fieldErrors)
          ReportFormError(
            reportErrorText(l10n, error),
            key: const ValueKey('report-stats-error'),
          ),
        for (final (i, MapEntry(key: group, value: columns))
            in groups.entries.indexed) ...[
          if (i > 0) ...[
            const SizedBox(height: 16),
            const StickerDivider(),
            const SizedBox(height: 14),
          ],
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Semantics(
              container: true,
              header: true,
              child: Text(
                statGroupLabel(l10n, group).toUpperCase(),
                style: SettingsSection.boardTitleStyle(context),
              ),
            ),
          ),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final column in columns)
                SizedBox(
                  width: largeText(context) ? 132 : 72,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Het veld draagt dit label al voor VoiceOver.
                      ExcludeSemantics(
                        child: SettingsFieldLabel(statLabel(l10n, column)),
                      ),
                      ReportNumberField(
                        key: ValueKey('report-stat-$column'),
                        controller: _fields[column]!,
                        digits: 3,
                        width: 72,
                        fontSize: 16,
                        semanticLabel: statLabel(l10n, column),
                        invalid: _fieldError(column) != null,
                      ),
                    ],
                  ),
                ),
            ],
          ),
          // Over the full width: a number field is too narrow for a sentence.
          for (final column in columns)
            if (_fieldError(column) case final text?)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  text,
                  key: ValueKey('report-stat-error-$column'),
                  style: reportFieldErrorStyle(context),
                ),
              ),
        ],
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('report-stats-save'),
          label: l10n.reportSave,
          loading: _busy,
          onPressed: _busy ? null : _save,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _board(context);
  }
}
