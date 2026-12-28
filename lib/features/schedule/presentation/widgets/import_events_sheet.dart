import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/close_keyboard.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../agenda/application/agenda_controller.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../application/schedule_import_controller.dart';
import '../../data/models/schedule_import_models.dart';
import '../../data/schedule_file_picker.dart';
import 'schedule_fields.dart';

/// Opent "Wedstrijdprogramma" (`ImportEventsSheet.tsx`) voor de trainer van
/// [teamId]. Wat de sheet toont (ophalen, agendalink, aanvragen) leest hij
/// live uit de agenda van dat team. [onPlan] opent het wedstrijdformulier;
/// zonder blijft dat blok weg.
Future<void> showImportEventsSheet(
  BuildContext context, {
  required int teamId,
  FederationImport? federation,
  VoidCallback? onPlan,
}) => showAppSheet<void>(
  context: context,
  title: AppLocalizations.of(context).scheduleImportTitle,
  scrollable: true,
  builder: (_) =>
      ImportEventsSheet(teamId: teamId, federation: federation, onPlan: onPlan),
);

/// Het programma in de agenda krijgen, in de volgorde van de PWA: ophalen
/// (of de agendalink, of de uitleg waarom dat niet lukt), zelf inplannen,
/// het ons laten doen, en pas daarna het bestand. Dat laatste staat dicht
/// achter de regel "Ik heb een bestand"; "Importeren" verschijnt pas als er
/// een bestand gekozen is.
///
/// Daan legt bovenin de eerste weg uit, daaronder de delen zonder kaders,
/// gescheiden door stippellijnen. De voorgestelde weg is de clubknop van 52, de
/// andere wegen zijn witte knoppen; een fout staat klein bij het deel waar hij
/// hoort.
class ImportEventsSheet extends ConsumerStatefulWidget {
  const ImportEventsSheet({
    super.key,
    required this.teamId,
    this.federation,
    this.onPlan,
  });

  final int teamId;
  final FederationImport? federation;
  final VoidCallback? onPlan;

  @override
  ConsumerState<ImportEventsSheet> createState() => _ImportEventsSheetState();
}

class _ImportEventsSheetState extends ConsumerState<ImportEventsSheet> {
  late final TextEditingController _feedUrl;
  String _initialFeedUrl = '';

  bool _fetching = false;
  bool _requesting = false;
  bool _savingFeed = false;
  bool _importing = false;

  String? _fetchError;
  String? _requestError;
  String? _feedError;
  String? _fileError;

  ScheduleFile? _file;

  /// Het bestandsdeel staat open (een tik op "Ik heb een bestand").
  bool _fileOpen = false;
  bool _dryRun = false;
  String? _dryRunMessage;

  @override
  void initState() {
    super.initState();
    final data = ref.read(agendaControllerProvider(widget.teamId)).value?.data;
    _initialFeedUrl = ScheduleFeedState.fromJson(data?.scheduleFeed)?.url ?? '';
    _feedUrl = TextEditingController(text: _initialFeedUrl)
      ..addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _feedUrl.dispose();
    super.dispose();
  }

  ScheduleImportController get _controller =>
      ref.read(scheduleImportControllerProvider);

  /// Gelukt: melding als toast, sheet dicht (zoals de flash op de agenda).
  void _done(ScheduleImportDone done) {
    final l10n = AppLocalizations.of(context);
    unawaited(Haptics.success());
    showAppToast(
      context,
      title: done.message.isEmpty ? l10n.scheduleImportTitle : done.message,
      closeLabel: l10n.close,
    );
    Navigator.of(context).pop();
  }

  String _failText(ScheduleImportFailed failed) =>
      failed.message ??
      scheduleErrorText(AppLocalizations.of(context), failed.error);

  Future<void> _fetch() async {
    setState(() {
      _fetching = true;
      _fetchError = null;
    });
    final outcome = await _controller.fetch(widget.teamId);
    if (!mounted) return;
    setState(() => _fetching = false);
    switch (outcome) {
      case final ScheduleImportDone done:
        _done(done);
      case final ScheduleImportFailed failed:
        unawaited(Haptics.error());
        setState(() => _fetchError = _failText(failed));
    }
  }

  Future<void> _request() async {
    setState(() {
      _requesting = true;
      _requestError = null;
    });
    final outcome = await _controller.request(widget.teamId);
    if (!mounted) return;
    setState(() => _requesting = false);
    switch (outcome) {
      case final ScheduleImportDone done:
        _done(done);
      case final ScheduleImportFailed failed:
        unawaited(Haptics.error());
        setState(() => _requestError = _failText(failed));
    }
  }

  Future<void> _saveFeed() async {
    final url = _feedUrl.text.trim();
    if (url.isEmpty) return;
    closeKeyboard();
    setState(() {
      _savingFeed = true;
      _feedError = null;
    });
    final outcome = await _controller.setFeed(widget.teamId, url);
    if (!mounted) return;
    setState(() => _savingFeed = false);
    switch (outcome) {
      case final ScheduleImportDone done:
        _done(done);
      case final ScheduleImportFailed failed:
        unawaited(Haptics.error());
        setState(() => _feedError = _failText(failed));
    }
  }

  Future<void> _pickFile() async {
    final file = await ref.read(scheduleFilePickerProvider).pick();
    if (!mounted || file == null) return;
    setState(() {
      _file = file;
      _fileError = null;
      _dryRunMessage = null;
    });
  }

  Future<void> _import() async {
    final file = _file;
    if (file == null) return;
    setState(() {
      _importing = true;
      _fileError = null;
      _dryRunMessage = null;
    });
    final outcome = await _controller.importFile(
      widget.teamId,
      file,
      dryRun: _dryRun,
    );
    if (!mounted) return;
    setState(() => _importing = false);
    switch (outcome) {
      case ScheduleImportDone(dryRun: true, :final message):
        // Proefimport: niets opgeslagen, dus de sheet blijft open met de
        // telling, zodat de trainer het daarna echt kan importeren.
        unawaited(Haptics.light());
        setState(() => _dryRunMessage = message);
      case final ScheduleImportDone done:
        _done(done);
      case final ScheduleImportFailed failed:
        unawaited(Haptics.error());
        setState(() => _fileError = _failText(failed));
    }
  }

  void _plan() {
    final onPlan = widget.onPlan;
    Navigator.of(context).pop();
    onPlan?.call();
  }

  void _sendProgramme() {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    unawaited(router.push(AppRoutes.feedback));
  }

  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final data = ref.watch(agendaControllerProvider(widget.teamId)).value?.data;
    final canFetch = data?.canFetchSchedule ?? false;
    final request = ScheduleRequestState.parse(data?.scheduleRequest);
    final feed = ScheduleFeedState.fromJson(data?.scheduleFeed);
    final source = widget.federation?.name;
    final hint = widget.federation?.hint;
    // Zonder ophalen en zonder agendalink is zelf inplannen de eerste weg.
    final loginOnly = !canFetch && feed == null;

    final String intro;
    if (canFetch) {
      intro = source == null
          ? l10n.scheduleImportFetchBody
          : l10n.scheduleImportFetchBodySource(source);
    } else if (feed != null) {
      intro = hint == null
          ? l10n.scheduleImportFeedBody
          : '${l10n.scheduleImportFeedBody} $hint';
    } else {
      intro = source == null
          ? l10n.scheduleImportLoginNote
          : l10n.scheduleImportLoginNoteSource(source);
    }

    final sections = <Widget>[
      if (canFetch)
        _BoardSection(
          key: const ValueKey('schedule-import-fetch'),
          title: l10n.scheduleImportFetchTitle,
          children: [
            SettingsSaveButton(
              key: const ValueKey('schedule-import-fetch-button'),
              label: _fetching
                  ? l10n.scheduleImportBusy
                  : l10n.scheduleImportFetchButton,
              onPressed: _fetching ? null : _fetch,
            ),
            ScheduleFieldError(_fetchError),
          ],
        )
      else if (feed != null)
        _BoardSection(
          key: const ValueKey('schedule-import-feed'),
          title: feed.url != null
              ? l10n.scheduleImportFeedTitleSet
              : l10n.scheduleImportFeedTitleEmpty,
          children: [
            Semantics(
              label: feed.url != null
                  ? l10n.scheduleImportFeedTitleSet
                  : l10n.scheduleImportFeedTitleEmpty,
              child: TextField(
                key: const ValueKey('schedule-import-feed-url'),
                controller: _feedUrl,
                enabled: !_savingFeed,
                keyboardType: TextInputType.url,
                autocorrect: false,
                textInputAction: TextInputAction.go,
                onSubmitted: (_) => _saveFeed(),
                decoration: InputDecoration(
                  hintText:
                      widget.federation?.example ??
                      l10n.scheduleImportFeedPlaceholder,
                ),
              ),
            ),
            if (_feedError != null)
              ScheduleFieldError(_feedError)
            else if (feed.failed && _feedUrl.text == (feed.url ?? ''))
              ScheduleFieldError(
                l10n.scheduleImportFeedFailed,
                key: const ValueKey('schedule-import-feed-failed'),
              ),
            const SizedBox(height: 14),
            SettingsSaveButton(
              key: const ValueKey('schedule-import-feed-button'),
              label: _savingFeed
                  ? l10n.scheduleImportFeedBusy
                  : l10n.scheduleImportFeedButton,
              onPressed: _savingFeed || _feedUrl.text.trim().isEmpty
                  ? null
                  : _saveFeed,
            ),
          ],
        ),
      if (widget.onPlan != null)
        _BoardSection(
          key: const ValueKey('schedule-import-plan'),
          title: l10n.scheduleImportPlanTitle,
          body: l10n.scheduleImportPlanBody,
          children: [
            if (loginOnly)
              SettingsSaveButton(
                key: const ValueKey('schedule-import-plan-button'),
                label: l10n.scheduleImportPlanButton,
                onPressed: _plan,
              )
            else
              SecondaryButton(
                key: const ValueKey('schedule-import-plan-button'),
                label: l10n.scheduleImportPlanButton,
                expand: true,
                onPressed: _plan,
              ),
          ],
        ),
      if (request != null)
        _BoardSection(
          key: const ValueKey('schedule-import-request'),
          title: l10n.scheduleRequestTitle,
          body: l10n.scheduleRequestBody,
          children: [
            if (request == ScheduleRequestState.pending)
              SettingsNotice(
                key: const ValueKey('schedule-import-request-pending'),
                icon: PhosphorIconsBold.clock,
                text: l10n.scheduleRequestPending,
              )
            else
              SecondaryButton(
                key: const ValueKey('schedule-import-request-button'),
                label: _requesting
                    ? l10n.scheduleImportBusy
                    : l10n.scheduleRequestButton,
                expand: true,
                onPressed: _requesting ? null : _request,
              ),
            ScheduleFieldError(_requestError),
          ],
        )
      else
        _BoardSection(
          key: const ValueKey('schedule-import-send'),
          title: l10n.scheduleRequestTitle,
          body: feed != null
              ? l10n.scheduleSendBodyFeed
              : l10n.scheduleSendBody,
          children: [
            SecondaryButton(
              key: const ValueKey('schedule-import-send-link'),
              label: l10n.scheduleSendLink,
              expand: true,
              onPressed: _sendProgramme,
            ),
          ],
        ),
      _boardFile(l10n, t, source),
    ];

    return Column(
      key: const ValueKey('schedule-import-sheet'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsDaan(
          key: ValueKey(
            loginOnly ? 'schedule-import-login-note' : 'schedule-import-daan',
          ),
          text: intro,
          inSheet: true,
        ),
        const SizedBox(height: 14),
        for (final (i, section) in sections.indexed) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: StickerDivider(),
            ),
          section,
        ],
      ],
    );
  }

  /// Een crème paneel met inkrand, zonder schaduw: het gekozen bestand en de
  /// uitkomst van de proefimport informeren alleen.
  BoxDecoration _panel(AssistjeTokens t) => BoxDecoration(
    color: t.raised,
    borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
    border: Border.all(
      color: AssistjeDesign.ink,
      width: AssistjeDesign.stickerBorder,
    ),
  );

  void _toggleFile() {
    unawaited(Haptics.selection());
    setState(() => _fileOpen = !_fileOpen);
  }

  Widget _boardFile(AppLocalizations l10n, AssistjeTokens t, String? source) {
    final file = _file;
    final dryRun = _dryRunMessage;
    final bold = TextStyle(fontWeight: FontWeight.w700, color: t.ink);
    final toggle = _FileToggle(
      title: l10n.scheduleFileTitle,
      open: _fileOpen,
      onTap: _importing ? null : _toggleFile,
    );
    if (!_fileOpen) {
      return KeyedSubtree(
        key: const ValueKey('schedule-import-file'),
        child: toggle,
      );
    }
    return _BoardSection(
      key: const ValueKey('schedule-import-file'),
      header: toggle,
      title: l10n.scheduleFileTitle,
      bodyWidget: Text.rich(
        TextSpan(
          style: _BoardSection.bodyStyle(t),
          children: [
            TextSpan(
              text: source == null
                  ? l10n.scheduleFileIntro
                  : l10n.scheduleFileIntroSource(source),
            ),
            for (final (ext, text) in [
              ('.ics', l10n.scheduleFileIcs),
              ('.xlsx', l10n.scheduleFileXlsx),
              ('.csv', l10n.scheduleFileCsv),
            ]) ...[
              const TextSpan(text: '\n• '),
              TextSpan(text: ext, style: bold),
              TextSpan(text: ': $text'),
            ],
            TextSpan(text: '\n${l10n.scheduleFileHomeAway}'),
          ],
        ),
      ),
      children: [
        ScheduleFieldLabel(l10n.scheduleFileLabel),
        if (file != null) ...[
          Container(
            key: const ValueKey('schedule-import-file-panel'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: _panel(t),
            child: Row(
              children: [
                AppIcon(PhosphorIconsBold.file, size: 18, color: t.ink),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    file.name,
                    key: const ValueKey('schedule-import-file-name'),
                    maxLines: fitLines(context, 2),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      color: t.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        SecondaryButton(
          key: const ValueKey('schedule-import-pick'),
          label: file == null ? l10n.scheduleFilePick : l10n.scheduleFileChange,
          expand: true,
          onPressed: _importing ? null : _pickFile,
        ),
        ScheduleFieldError(_fileError),
        const SizedBox(height: 10),
        StickerCheckTile(
          key: const ValueKey('schedule-import-dry-run'),
          value: _dryRun,
          contentPadding: EdgeInsets.zero,
          titleText: l10n.scheduleFileDryRun,
          onChanged: _importing
              ? null
              : (v) {
                  Haptics.selection();
                  setState(() => _dryRun = v);
                },
          title: Text(
            l10n.scheduleFileDryRun,
            style: TextStyle(fontSize: 15, height: 1.3, color: t.ink),
          ),
        ),
        if (dryRun != null)
          Container(
            key: const ValueKey('schedule-import-dry-run-result'),
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(12),
            decoration: _panel(t),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SettingsFieldLabel(l10n.scheduleFileDryRunResult),
                Text(
                  dryRun,
                  style: TextStyle(fontSize: 14, height: 1.4, color: t.ink),
                ),
              ],
            ),
          ),
        if (file != null) ...[
          const SizedBox(height: 16),
          SettingsSaveButton(
            key: const ValueKey('schedule-import-submit'),
            label: _importing
                ? l10n.scheduleImportBusy
                : l10n.scheduleFileSubmit,
            onPressed: _importing ? null : _import,
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _board(context);
  }
}

/// Eén deel van de sheet: een kop in Archivo Black, uitleg en de handeling.
/// Geen kader: stippellijnen scheiden de delen.
class _BoardSection extends StatelessWidget {
  const _BoardSection({
    super.key,
    required this.title,
    this.header,
    this.body,
    this.bodyWidget,
    required this.children,
  });

  final String title;

  /// In plaats van de kop [title]: een eigen kopregel (het bestandsdeel).
  final Widget? header;

  /// Zonder uitleg staat die bij Daan.
  final String? body;
  final Widget? bodyWidget;
  final List<Widget> children;

  static TextStyle bodyStyle(AssistjeTokens t) =>
      TextStyle(fontSize: 14, height: 1.45, color: t.inkSoft);

  static TextStyle titleStyle(AssistjeTokens t) =>
      DesignType.wide(fontSize: 17, height: 1.2, color: t.ink);

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final body = this.body;
    final text =
        bodyWidget ?? (body == null ? null : Text(body, style: bodyStyle(t)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header ??
            Semantics(
              container: true,
              header: true,
              child: Text(title, style: titleStyle(t)),
            ),
        if (text != null) ...[const SizedBox(height: 6), text],
        const SizedBox(height: 12),
        ...children,
      ],
    );
  }
}

/// "Ik heb een bestand": een kopregel die het bestandsdeel open- en dichtklapt,
/// met een pijltje dat zegt welke kant het op gaat.
class _FileToggle extends StatelessWidget {
  const _FileToggle({
    required this.title,
    required this.open,
    required this.onTap,
  });

  final String title;
  final bool open;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return TapInk(
      key: const ValueKey('schedule-import-file-toggle'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
      // TapInk zegt al "knop"; hier alleen kop en open/dicht.
      child: Semantics(
        header: true,
        expanded: open,
        label: title,
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Expanded(child: Text(title, style: _BoardSection.titleStyle(t))),
              const SizedBox(width: 12),
              PhosphorIcon(
                open ? PhosphorIconsBold.caretUp : PhosphorIconsBold.caretDown,
                size: 18,
                color: t.ink,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
