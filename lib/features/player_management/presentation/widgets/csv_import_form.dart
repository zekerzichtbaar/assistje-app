import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../data/csv_file_picker.dart';
import '../../data/models/player_import_result.dart';
import 'pm_ui.dart';

/// Kiest een CSV (of `null`).
typedef PickCsv = Future<CsvFile?> Function();

/// Importeert een CSV; geeft de samenvatting of de fout terug.
typedef ImportCsv =
    Future<({PlayerImportResult? result, Object? error})> Function(
      CsvFile file, {
      required bool sendInvites,
    });

/// Het voorbeeld uit de PWA (`ImportCsvForm.tsx`).
const _csvExample =
    'naam,email,positie,rugnummer,geboortedatum\n'
    'Bram Visser,bram@example.nl,ST,9,1995-06-15\n'
    'Joris Peters,,CM,8,1998-11-02\n'
    'Test Speler,test@example.nl,GK,1,';

/// Spelers uit een CSV: het CSV-tabblad van "Teamleden toevoegen"
/// (`ImportCsvForm.tsx`). Kies een bestand, eventueel uitnodigingen
/// versturen, importeren; daarna de samenvatting (aangemaakt, overgeslagen,
/// per rij de fout).
///
/// Kiezen als witte stickerknop, vinkjes als stickervakjes, de uitleg en de
/// overgeslagen rijen als crème paneel met inkrand, een fout uit Daans ballon
/// bovenin, Importeren 52 en Annuleren als witte stickerknop.
class CsvImportForm extends StatefulWidget {
  const CsvImportForm({
    super.key,
    required this.positions,
    required this.pickCsv,
    required this.importCsv,
    required this.onBusyChanged,
  });

  /// De positiecodes van de sport, voor de uitleg.
  final Map<String, String> positions;
  final PickCsv pickCsv;
  final ImportCsv importCsv;
  final ValueChanged<bool> onBusyChanged;

  @override
  State<CsvImportForm> createState() => _CsvImportFormState();
}

class _CsvImportFormState extends State<CsvImportForm> {
  CsvFile? _file;
  bool _sendInvites = false;

  /// "Ik heb toestemming": zonder vinkje geen import. De server legt het
  /// vast met het aantal spelers (`consent_records`).
  bool _consent = false;
  bool _helpOpen = false;
  bool _busy = false;
  String? _error;
  PlayerImportResult? _result;

  void _setBusy(bool busy) {
    setState(() => _busy = busy);
    widget.onBusyChanged(busy);
  }

  Future<void> _pick() async {
    if (_busy) return;
    final file = await widget.pickCsv();
    if (!mounted || file == null) return;
    setState(() {
      _file = file;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final file = _file;
    if (_busy || file == null || !_consent) return;
    _setBusy(true);
    setState(() => _error = null);
    final outcome = await widget.importCsv(file, sendInvites: _sendInvites);
    if (!mounted) return;
    _setBusy(false);
    final l10n = AppLocalizations.of(context);
    setState(() {
      if (outcome.result != null) {
        _result = outcome.result;
        _file = null;
      } else {
        _error =
            pmFieldError(outcome.error, 'file') ??
            pmErrorText(l10n, outcome.error);
      }
    });
    if (outcome.result != null) {
      await Haptics.success();
    } else {
      await Haptics.error();
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;

    return result == null
        ? _boardForm(context)
        : _boardSummary(context, result);
  }

  Widget _boardForm(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final file = _file;
    final error = _error;
    final label = TextStyle(
      fontSize: 15,
      height: 1.35,
      fontWeight: FontWeight.w600,
      color: t.ink,
    );
    return Column(
      key: const ValueKey('pm-csv-form'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null)
          pmFormError(context, error, key: const ValueKey('pm-csv-error')),
        Text(
          l10n.pmCsvIntro,
          style: TextStyle(fontSize: 14, height: 1.4, color: t.inkSoft),
        ),
        const SizedBox(height: 14),
        SecondaryButton(
          key: const ValueKey('pm-csv-pick'),
          label: file?.name ?? l10n.pmCsvPick,
          expand: true,
          icon: const PhosphorIcon(PhosphorIconsBold.uploadSimple, size: 18),
          onPressed: _busy ? null : _pick,
        ),
        pmPart(),
        StickerCheckTile(
          key: const ValueKey('pm-csv-invites'),
          value: _sendInvites,
          titleText: l10n.pmCsvSendInvites,
          onChanged: _busy ? null : (v) => setState(() => _sendInvites = v),
          title: Text(l10n.pmCsvSendInvites, style: label),
        ),
        StickerCheckTile(
          key: const ValueKey('pm-csv-consent'),
          value: _consent,
          titleText: l10n.pmConsentImport,
          onChanged: _busy ? null : (v) => setState(() => _consent = v),
          title: Text(l10n.pmConsentImport, style: label),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: SecondaryButton(
            key: const ValueKey('pm-csv-help-toggle'),
            label: l10n.pmCsvHelpToggle,
            size: AppButtonSize.sm,
            icon: PhosphorIcon(
              _helpOpen
                  ? PhosphorIconsBold.caretUp
                  : PhosphorIconsBold.caretDown,
              size: 14,
            ),
            onPressed: () => setState(() => _helpOpen = !_helpOpen),
          ),
        ),
        if (_helpOpen) ...[
          const SizedBox(height: 10),
          _Help(positions: widget.positions),
        ],
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('pm-csv-submit'),
          label: l10n.pmCsvSubmit,
          loading: _busy,
          onPressed: file == null || _busy || !_consent ? null : _submit,
        ),
        const SizedBox(height: 10),
        SecondaryButton(
          key: const ValueKey('pm-csv-cancel'),
          label: l10n.pmCancel,
          expand: true,
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _boardSummary(BuildContext context, PlayerImportResult result) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final line = TextStyle(
      fontSize: 15,
      height: 1.35,
      fontWeight: FontWeight.w600,
      color: t.ink,
    );
    return Column(
      key: const ValueKey('pm-csv-result'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.pmCsvResultTitle,
          style: DesignType.wide(fontSize: 22, color: t.ink, height: 1.15),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.pmCsvResultCreated(result.created),
          key: const ValueKey('pm-csv-created'),
          style: line,
        ),
        if (result.skipped > 0)
          Text(
            l10n.pmCsvResultSkipped(result.skipped),
            key: const ValueKey('pm-csv-skipped'),
            style: line,
          ),
        if (result.errors.isNotEmpty) ...[
          const SizedBox(height: 14),
          // Alleen informatie: crème met inkrand, geen schaduw.
          Container(
            key: const ValueKey('pm-csv-row-errors'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: t.raised,
              borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
              border: Border.all(
                color: AssistjeDesign.ink,
                width: AssistjeDesign.stickerBorder,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.pmCsvResultErrorsTitle,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: t.ink,
                  ),
                ),
                const SizedBox(height: 4),
                for (final (i, error) in result.errors.indexed)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      error,
                      key: ValueKey('pm-csv-row-error-$i'),
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: t.inkSoft,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('pm-csv-done'),
          label: l10n.pmCsvDone,
          onPressed: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: 10),
        SecondaryButton(
          key: const ValueKey('pm-csv-again'),
          label: l10n.pmCsvAnother,
          expand: true,
          onPressed: () => setState(() {
            _result = null;
            _error = null;
          }),
        ),
      ],
    );
  }
}

/// "Hoe maak ik een geldige CSV?" (uitklapbaar, PWA-tekst).
class _Help extends StatelessWidget {
  const _Help({required this.positions});

  final Map<String, String> positions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    // Een crème paneel met inkrand zonder schaduw (het informeert alleen),
    // koppen 700 13 in inkt, tekst 13; het voorbeeld wit met inkrand.

    final body = TextStyle(fontSize: 13, height: 1.35, color: t.inkSoft);
    final mono = body.copyWith(fontFamily: 'monospace', height: 1.4);

    Widget block(String title, Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: t.ink,
            ),
          ),
          const SizedBox(height: 2),
          child,
        ],
      ),
    );

    return Container(
      key: const ValueKey('pm-csv-help'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          block(
            l10n.pmCsvHelpColumnsTitle,
            Text(l10n.pmCsvHelpColumns, style: body),
          ),
          if (positions.isNotEmpty)
            block(
              l10n.pmCsvHelpPositionsTitle,
              Text(positions.keys.join(', '), style: mono),
            ),
          block(l10n.pmCsvHelpDateTitle, Text(l10n.pmCsvHelpDate, style: body)),
          block(
            l10n.pmCsvHelpSeparatorTitle,
            Text(l10n.pmCsvHelpSeparator, style: body),
          ),
          block(
            l10n.pmCsvHelpExampleTitle,
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AssistjeDesign.ink,
                  width: AssistjeDesign.stickerBorder,
                ),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Text(_csvExample, style: mono.copyWith(fontSize: 11)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              l10n.pmCsvHelpTip,
              style: TextStyle(fontSize: 13, color: t.muted),
            ),
          ),
        ],
      ),
    );
  }
}
