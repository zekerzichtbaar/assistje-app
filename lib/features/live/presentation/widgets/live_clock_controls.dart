import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/shell/shell_bar.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../application/live_controller.dart';
import '../../data/models/live_models.dart';
import 'live_board.dart';
import 'live_ui.dart';

/// Hoeveel minuten voorbij het einde van een deel nog als blessuretijd leest;
/// daarboven is de rust vergeten (zelfde grens als de PWA).
const int liveStoppageGrace = 10;

/// Voert een klok- of tijdlijnactie uit (bezig-staat, toast bij een fout).
typedef LiveRun =
    Future<void> Function(
      Future<Object?> Function() action, {
      required String errorTitle,
    });

/// Delen van de reguliere speeltijd (van de server, anders de sport).
int _regular(LiveClock clock, LivePeriodNames names) =>
    clock.regularPeriods > 0 ? clock.regularPeriods : names.count;

/// Delen van déze wedstrijd: bij een verlenging meer dan de sport kent.
int _totalParts(LiveClock clock, LivePeriodNames names) =>
    clock.periodEnds.isNotEmpty ? clock.periodEnds.length : names.count;

/// Volgt er na dit deel een verlengingsdeel (of loopt de verlenging al)?
bool _inExtraTime(LiveClock clock, LivePeriodNames names) =>
    clock.extraTime && clock.currentPeriod >= _regular(clock, names);

/// Volle speeltijd: het einde van het laatste deel (ook na verlenging).
int? _fullTime(LiveClock clock, LivePeriodNames names) =>
    clock.periodEnds.isNotEmpty ? clock.periodEnds.last : names.fullTime;

/// Komt er na dit deel nog een deel?
bool _hasNextPart(LiveClock clock, LivePeriodNames names) =>
    clock.currentPeriod < _totalParts(clock, names);

/// Hoe de knop naar het volgende deel heet ("Start 2e helft").
String _nextLabel(
  AppLocalizations l10n,
  LiveClock clock,
  LivePeriodNames names,
) {
  if (names.part.isEmpty) return l10n.liveResume;
  // In de verlenging heet het naar de verlenging (zoals de PWA).
  if (_inExtraTime(clock, names)) {
    return clock.currentPeriod == _regular(clock, names)
        ? l10n.liveStartExtraTime
        : l10n.liveStartExtraNext(names.part);
  }
  return l10n.liveStartNext(clock.currentPeriod + 1, names.part);
}

/// Wat er achter de ⋯ in de bovenbalk zit voor wie de klok bedient: alles wat
/// je niet bij elke wedstrijd nodig hebt (wedstrijddag §2).
enum LiveClockItem {
  /// Pauze in het laatste deel (de rust zelf staat in beeld).
  pause,
  clockSet,

  /// Beëindigen; in het laatste deel staat die in beeld.
  stop,
  duration,
  reopen,
  reset,
  restore,
}

/// De klokacties achter ⋯ voor [match], in de volgorde van het menu.
List<LiveClockItem> liveClockMenu(AppLocalizations l10n, LiveMatch match) {
  final clock = match.clock;
  if (!clock.hasStarted) return const [];
  final names = LivePeriodNames.of(l10n, match.rules, period: clock.period);
  if (clock.isEnded) {
    return [
      LiveClockItem.duration,
      // Niet tijdens de strafschoppen: die hebben hun eigen knoppen.
      if (clock.shootout == null) LiveClockItem.reopen,
      if (match.hasEntries) LiveClockItem.reset else LiveClockItem.restore,
    ];
  }
  if (_hasNextPart(clock, names)) {
    return const [LiveClockItem.clockSet, LiveClockItem.stop];
  }
  return [if (clock.running) LiveClockItem.pause, LiveClockItem.clockSet];
}

/// Staat er voor wie de klok bedient iets in beeld? Na de eindfluit alleen
/// de bekerkeuze; de rest zit dan achter ⋯.
bool liveClockShowsControls(LiveMatch match, {required bool isCup}) =>
    !match.clock.isEnded || match.canDecide(isCup: isCup);

/// De klokhandelingen die zowel in beeld als achter ⋯ kunnen staan: elke
/// handeling die de klok verzet vraagt eerst bevestiging (die blijft, ook
/// achter ⋯: volgers krijgen bericht en er kunnen boetes uitgaan).
class LiveClockFlows {
  const LiveClockFlows({
    required this.context,
    required this.match,
    required this.now,
    required this.controller,
    required this.run,
    required this.busy,
    this.stopFines,
    this.onAsking,
  });

  final BuildContext context;
  final LiveMatch match;
  final DateTime now;
  final LiveController controller;
  final LiveRun run;
  final bool busy;

  /// Zie [LiveClockControls.stopFines].
  final Future<String?> Function()? stopFines;

  /// Het opzoeken van de boetes vóór de vraag bij Beëindigen loopt (`true`)
  /// of is klaar.
  final ValueChanged<bool>? onAsking;

  LiveClock get _clock => match.clock;
  LiveController get _c => controller;
  AppLocalizations get _l10n => AppLocalizations.of(context);

  LivePeriodNames get names =>
      LivePeriodNames.of(_l10n, match.rules, period: _clock.period);

  Future<void> _run(Future<Object?> Function() action) =>
      run(action, errorTitle: _l10n.liveClockError);

  /// Een ⋯-regel per [LiveClockItem].
  ShellAction action(LiveClockItem item, {bool enabled = true}) {
    final l10n = _l10n;
    final on = enabled && !busy;
    return switch (item) {
      LiveClockItem.pause => ShellAction(
        key: const ValueKey('live-menu-pause'),
        icon: PhosphorIconsBold.pause,
        label: names.breakLabel,
        onTap: on ? () => pause(overdue: false) : null,
      ),
      LiveClockItem.clockSet => ShellAction(
        key: const ValueKey('live-clock-set'),
        icon: PhosphorIconsDuotone.clockClockwise,
        label: l10n.liveClockSet,
        onTap: on ? setClock : null,
      ),
      LiveClockItem.stop => ShellAction(
        key: const ValueKey('live-menu-stop'),
        icon: PhosphorIconsDuotone.stop,
        label: l10n.liveStop,
        destructive: true,
        onTap: on ? stop : null,
      ),
      LiveClockItem.duration => ShellAction(
        key: const ValueKey('live-duration'),
        icon: PhosphorIconsDuotone.timer,
        label: l10n.liveDurationMenu(_clock.mmssAt(now)),
        onTap: on ? duration : null,
      ),
      LiveClockItem.reopen => ShellAction(
        key: const ValueKey('live-reopen'),
        icon: PhosphorIconsBold.arrowCounterClockwise,
        label: l10n.liveReopen,
        onTap: on ? reopen : null,
      ),
      LiveClockItem.reset => ShellAction(
        key: const ValueKey('live-reset'),
        icon: PhosphorIconsDuotone.trash,
        label: l10n.liveResetLabel,
        destructive: true,
        onTap: on ? resetReport : null,
      ),
      LiveClockItem.restore => ShellAction(
        key: const ValueKey('live-restore'),
        icon: PhosphorIconsBold.arrowsClockwise,
        label: l10n.liveRestoreTitle,
        onTap: on ? restore : null,
      ),
    };
  }

  Future<void> pause({required bool overdue}) async {
    final l10n = _l10n;
    if (busy) return;
    final names = this.names;
    final boundary = _clock.periodEnd;
    if (overdue && boundary != null) {
      await overrun(boundary);
      return;
    }
    final ok = await confirmLive(
      context,
      title: l10n.liveConfirmBreakTitle(names.breakLabel),
      message: l10n.liveConfirmBreakBody(_clock.labelAt(now)),
      confirmLabel: names.breakLabel,
    );
    if (!ok || !context.mounted) return;
    // Rusten op de grens van het deel, niet op de klokstand: blessuretijd
    // hoort niet in de nummering (anders begint de tweede helft op 48).
    await _run(() => _c.pause(minute: boundary));
  }

  /// A tied cup match: extra time or a shootout may follow the whistle.
  bool get _mayContinue =>
      match.event.competition == 'cup' &&
      (match.event.homeScore ?? 0) == (match.event.awayScore ?? 0) &&
      match.rules.hasShootout;

  Future<void> stop() async {
    final l10n = _l10n;
    if (busy) return;
    onAsking?.call(true);
    final fines = await stopFines?.call();
    if (!context.mounted) return;
    onAsking?.call(false);
    final ok = await confirmLive(
      context,
      title: l10n.liveConfirmStopTitle,
      message: [
        _mayContinue ? l10n.liveConfirmStopBodyTied : l10n.liveConfirmStopBody,
        ?fines,
      ].join('\n\n'),
      confirmLabel: l10n.liveConfirmStopLabel,
    );
    if (!ok || !context.mounted) return;
    await _run(_c.stop);
  }

  /// De eindfluit terugdraaien: net zo goed een knop die de klok verzet. Wat
  /// er met de stemming en de boetes gebeurt bepaalt de server
  /// (`ReopenLiveMatch`): een open stemming blijft open, de uitslagboetes
  /// blijven staan en worden bij de volgende eindfluit opnieuw berekend.
  Future<void> reopen() async {
    final l10n = _l10n;
    if (busy) return;
    final ok = await confirmLive(
      context,
      title: l10n.liveReopenTitle,
      message: [
        l10n.liveReopenBody,
        // Alleen met de boetepot aan (zie [LiveClockControls.stopFines]).
        if (stopFines != null) l10n.liveReopenFines,
      ].join('\n\n'),
      confirmLabel: l10n.liveReopen,
    );
    if (!ok || !context.mounted) return;
    await _run(_c.reopen);
  }

  Future<void> restore() async {
    final l10n = _l10n;
    if (busy) return;
    final ok = await confirmLive(
      context,
      title: l10n.liveRestoreTitle,
      message: l10n.liveRestoreBody,
      confirmLabel: l10n.liveRestoreLabel,
    );
    if (!ok || !context.mounted) return;
    await _run(_c.reset);
  }

  Future<void> resetReport() async {
    final l10n = _l10n;
    if (busy) return;
    final ok = await confirmLive(
      context,
      title: l10n.liveResetTitle,
      message: l10n.liveResetBody,
      confirmLabel: l10n.liveResetConfirm,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await _run(_c.reset);
  }

  Future<void> duration() async {
    final l10n = _l10n;
    if (busy) return;
    final minutes = await showAppSheet<int>(
      context: context,
      title: l10n.liveDurationTitle,
      // Met Daan erbij past hij bij grote tekst niet meer in beeld.
      scrollable: true,
      builder: (_) => _DurationSheet(
        current: _clock.minuteAt(now),
        suggestion: _fullTime(_clock, names),
      ),
    );
    if (minutes == null || !context.mounted) return;
    await _run(() => _c.setDuration(minutes));
  }

  Future<void> overrun(int boundary) async {
    final l10n = _l10n;
    final names = this.names;
    final trimCount = match.entryMinutes.where((m) => m > boundary).length;
    final choice = await showAppSheet<_OverrunChoice>(
      context: context,
      title: l10n.liveOverrunTitle,
      scrollable: true,
      builder: (_) => _OverrunSheet(
        clock: _clock.labelAt(now),
        boundary: boundary,
        part: names.part,
        breakLabel: names.breakLabel,
        nextLabel: _nextLabel(l10n, _clock, names),
        trimCount: trimCount,
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice.nextMinute == null) {
      await _run(() => _c.pause(minute: boundary, trim: choice.trim));
    } else {
      await _run(
        () => _c.nextPeriod(minute: choice.nextMinute, trim: choice.trim),
      );
    }
  }

  /// De klok gelijkzetten (`ClockSheet` in de PWA): minuut en seconde van
  /// de scheidsrechter overnemen.
  Future<void> setClock() async {
    final l10n = _l10n;
    if (busy) return;
    final picked = await showAppSheet<({int minute, int second})>(
      context: context,
      title: l10n.liveClockSet,
      scrollable: true,
      builder: (_) =>
          _ClockSheet(seconds: _clock.secondsAt(now), running: _clock.running),
    );
    if (picked == null || !context.mounted) return;
    await _run(() => _c.setClock(minute: picked.minute, second: picked.second));
  }
}

/// Trainer-bediening van de wedstrijdklok (`MatchClockControls.tsx`):
/// Start → rust/hervat → volgend deel → einde. Alleen wat je nu nodig hebt
/// staat hier; klok gelijkzetten, beëindigen (behalve in het laatste deel),
/// pauze in het laatste deel en alles na de eindfluit zitten achter ⋯ (zie
/// [liveClockMenu] en [LiveClockFlows]). Elke knop die de klok verzet vraagt
/// eerst bevestiging. Hoe de delen heten komt uit `rules.periods`.
///
/// Na de eindfluit van een gelijke beker volgen verlenging en/of
/// strafschoppen.
///
/// Stickervel: correcties zijn kleine witte stickers in plaats van
/// onderstreepte tekst, een te lang doorgelopen rust is perzik, het volgende
/// deel staat in een crème paneel en de bekerkeuze onder een stippellijn.
class LiveClockControls extends StatefulWidget {
  const LiveClockControls({
    super.key,
    required this.match,
    required this.now,
    required this.controller,
    required this.run,
    required this.busy,
    this.isCup = false,
    this.stopFines,
    this.onAsking,
  });

  /// Meldt aan het scherm dat de vraag voor het fluitsignaal wordt opgezocht,
  /// zodat ook het ⋯-menu zolang dicht blijft.
  final ValueChanged<bool>? onAsking;

  /// What to say about the automatic fines for this score, asked right before
  /// the whistle; `null` = there are none.
  final Future<String?> Function()? stopFines;

  final LiveMatch match;
  final DateTime now;
  final LiveController controller;
  final LiveRun run;
  final bool busy;

  /// Is dit een bekerwedstrijd? Alleen dan valt een gelijke stand te
  /// beslissen (komt uit het event-detail; de live-stand kent de competitie
  /// niet).
  final bool isCup;

  @override
  State<LiveClockControls> createState() => _LiveClockControlsState();
}

class _LiveClockControlsState extends State<LiveClockControls> {
  /// Looking up [LiveClockControls.stopFines] before the question appears.
  bool _asking = false;
  bool _lateStart = false;
  int _startMinute = 0;
  int? _nextMinute;

  LiveMatch get _match => widget.match;
  LiveClock get _clock => _match.clock;
  LiveController get _c => widget.controller;

  LiveClockFlows get _flows => LiveClockFlows(
    context: context,
    match: _match,
    now: widget.now,
    controller: _c,
    run: widget.run,
    busy: widget.busy || _asking,
    stopFines: widget.stopFines,
    onAsking: (asking) {
      if (mounted) setState(() => _asking = asking);
      widget.onAsking?.call(asking);
    },
  );

  /// Waar het volgende deel standaard begint: het einde van dit deel.
  int _defaultNext(LivePeriodNames names) =>
      _clock.periodEnd ?? (names.minutes ?? 0) * _clock.currentPeriod;

  Future<void> _run(Future<Object?> Function() action) {
    final l10n = AppLocalizations.of(context);
    return widget.run(action, errorTitle: l10n.liveClockError);
  }

  Future<void> _start() async {
    final l10n = AppLocalizations.of(context);
    if (widget.busy) return;
    final minute = _startMinute;
    final ok = await confirmLive(
      context,
      title: l10n.liveConfirmStartTitle(_match.sport),
      message: minute > 0
          ? l10n.liveConfirmStartFrom(minute)
          : l10n.liveConfirmStartBody,
      confirmLabel: l10n.liveConfirmStartLabel,
    );
    if (!ok || !mounted) return;
    await _run(() => _c.start(minute: minute));
  }

  Future<void> _next(LivePeriodNames names) async {
    final l10n = AppLocalizations.of(context);
    if (widget.busy) return;
    final minute = _nextMinute ?? _defaultNext(names);
    final ok = await confirmLive(
      context,
      title: '${_nextLabel(l10n, _clock, names)}?',
      message: l10n.liveConfirmNextBody(minute),
      confirmLabel: l10n.liveConfirmStartLabel,
    );
    if (!ok || !mounted) return;
    await _run(() => _c.nextPeriod(minute: minute));
    if (mounted) setState(() => _nextMinute = null);
  }

  Future<void> _extraTime(LivePeriodNames names) async {
    final l10n = AppLocalizations.of(context);
    final extra = _match.rules.extraTime;
    if (widget.busy || extra == null) return;
    final ok = await confirmLive(
      context,
      title: l10n.liveConfirmExtraTimeTitle,
      message: l10n.liveConfirmExtraTimeBody(
        extra.count,
        extra.minutes,
        _fullTime(_clock, names) ?? 0,
      ),
      confirmLabel: l10n.liveExtraTime,
    );
    if (!ok || !mounted) return;
    await _run(_c.startExtraTime);
  }

  Future<void> _shootout() async {
    final l10n = AppLocalizations.of(context);
    if (widget.busy) return;
    final ok = await confirmLive(
      context,
      title: l10n.liveConfirmShootoutTitle(_match.sport),
      message: l10n.liveConfirmShootoutBody,
      confirmLabel: l10n.liveConfirmShootoutLabel,
    );
    if (!ok || !mounted) return;
    await widget.run(
      _c.startShootout,
      errorTitle: l10n.liveShootoutError(_match.sport),
    );
  }

  /// Op rust: vanaf welke minuut het volgende deel begint, met de knop.
  Widget _nextPart(LivePeriodNames names) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    final label = names.part.isEmpty
        ? l10n.liveFromMinute
        : _inExtraTime(_clock, names)
        ? l10n.liveExtraTimeFrom
        : l10n.liveNextFrom(_clock.currentPeriod + 1, names.part);
    final minute = LiveMinuteField(
      key: const ValueKey('live-next-minute'),
      value: _nextMinute ?? _defaultNext(names),
      width: 64,
      onChanged: (v) => setState(() => _nextMinute = v),
    );
    final button = LiveButton(
      key: const ValueKey('live-next'),
      label: _nextLabel(l10n, _clock, names),
      icon: const Icon(PhosphorIconsFill.play, size: 16),
      background: t.primary,
      foreground: t.primaryContrast,
      tone: LiveTone.primary,
      onPressed: widget.busy ? null : () => _next(names),
    );
    // Wrap: bij grote tekst (of een lange knop als "Start 2e helft
    // verlenging") zakt de knop onder het minuutveld.
    return LivePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(child: SettingsFieldLabel(label)),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              Semantics(label: label, child: minute),
              button,
            ],
          ),
        ],
      ),
    );
  }

  /// Een correctie, geen handeling die bij elke wedstrijd hoort: geen volle
  /// knop: een kleine sticker.
  Widget _correction({
    required Key key,
    required String label,
    required VoidCallback? onTap,
  }) {
    return Center(
      child: LiveQuietSticker(key: key, label: label, onTap: onTap),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    final names = LivePeriodNames.of(
      l10n,
      _match.rules,
      period: _match.clock.period,
    );
    final clock = _clock;
    final now = widget.now;
    final busy = widget.busy;
    final minute = clock.minuteAt(now);
    final stoppage = clock.stoppageAt(now);
    final boundary = clock.periodEnd;
    final hasNextPart = _hasNextPart(clock, names);
    final overrun = clock.running && hasNextPart && stoppage > 0;
    final overdue = overrun && stoppage > liveStoppageGrace;
    final fullTime = _fullTime(clock, names);
    final overtime = clock.inPlay && fullTime != null && minute > fullTime + 30;
    final startsAt = _match.event.startsAt;
    final kickoffPassed =
        !clock.hasStarted && startsAt != null && startsAt.isBefore(now);
    final misfire =
        !_match.hasEntries && startsAt != null && startsAt.isAfter(now);

    final sections = <Widget>[];

    if (!clock.hasStarted) {
      sections.addAll([
        if (kickoffPassed)
          LiveNotice(
            key: const ValueKey('live-kickoff-passed'),
            text: l10n.liveKickoffPassed(
              _match.sport,
              DateFormat('HH:mm', 'nl').format(startsAt.toLocal()),
            ),
          ),
        _MainButton(
          key: const ValueKey('live-start'),
          label: names.part.isEmpty
              ? l10n.liveStartMatch(_match.sport)
              : l10n.liveStartFirst(names.part),
          icon: PhosphorIconsFill.play,
          background: t.primary,
          foreground: t.primaryContrast,
          tone: LiveTone.primary,
          onPressed: busy ? null : _start,
        ),
        if (_lateStart)
          // Wrap: bij grote tekst zakt het veld onder het label.
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: [
              ExcludeSemantics(
                child: Text(
                  l10n.liveFromMinute.toUpperCase(),
                  style: SettingsFieldLabel.boardStyle(context),
                ),
              ),
              Semantics(
                label: l10n.liveFromMinute,
                child: LiveMinuteField(
                  key: const ValueKey('live-start-minute'),
                  value: _startMinute,
                  onChanged: (v) => setState(() => _startMinute = v),
                ),
              ),
            ],
          )
        else
          _correction(
            key: const ValueKey('live-late-start'),
            label: l10n.liveLateStart,
            onTap: () => setState(() => _lateStart = true),
          ),
      ]);
    } else if (!clock.isEnded) {
      sections.addAll([
        if (overdue && boundary != null)
          LiveNotice(
            key: const ValueKey('live-overdue'),
            text: l10n.liveOverdue(clock.labelAt(now), names.part),
            onTap: () => _flows.overrun(boundary),
          ),
        // In het laatste deel zit de pauze achter ⋯: dan staat Beëindigen
        // in beeld.
        if (clock.running && hasNextPart)
          _MainButton(
            key: const ValueKey('live-pause'),
            label: names.breakLabel,
            icon: PhosphorIconsFill.pause,
            // Te laat: perzik met inkt; doorgelopen wordt primary. De andere
            // kleuren kiest [LiveTone].
            background: AssistjeDesign.peach,
            foreground: AssistjeDesign.ink,
            tone: overdue
                ? null
                : overrun
                ? LiveTone.primary
                : LiveTone.secondary,
            onPressed: busy ? null : () => _flows.pause(overdue: overdue),
          )
        else if (clock.isPaused && hasNextPart) ...[
          // The next part is what you came for; resuming this one is only for
          // a break tapped too early.
          _nextPart(names),
          // Not between regular time and extra time: that half is over.
          if (!_inExtraTime(clock, names) ||
              clock.currentPeriod > _regular(clock, names))
            _correction(
              key: const ValueKey('live-resume'),
              label: l10n.liveNotBreakYet(names.breakLabel.toLowerCase()),
              onTap: busy ? null : () => _run(_c.resume),
            ),
        ] else if (clock.isPaused)
          _MainButton(
            key: const ValueKey('live-resume'),
            label: l10n.liveResume,
            icon: PhosphorIconsFill.play,
            background: t.sunken,
            foreground: t.inkSoft,
            tone: LiveTone.secondary,
            onPressed: busy ? null : () => _run(_c.resume),
          ),
        if (overtime)
          LiveNotice(
            key: const ValueKey('live-overtime'),
            text: l10n.liveOvertime(minute),
          ),
        if (!hasNextPart)
          _MainButton(
            key: const ValueKey('live-stop'),
            label: l10n.liveStop,
            icon: PhosphorIconsFill.stop,
            background: AssistjeDesign.of(context).chip,
            foreground: AssistjeDesign.of(context).danger,
            // Danger is nooit vol rood; na een half uur te lang draagt de
            // melding erboven de urgentie.
            tone: LiveTone.danger,
            onPressed: busy || _asking ? null : _flows.stop,
          ),
        if (misfire)
          _correction(
            key: const ValueKey('live-misfire'),
            label: l10n.liveMisfire,
            onTap: busy ? null : _flows.restore,
          ),
      ]);
    } else if (_match.canDecide(isCup: widget.isCup)) {
      // Na de eindfluit staat alleen de bekerkeuze in beeld; speelduur,
      // heropenen en wissen zitten achter ⋯.
      sections.add(
        Column(
          key: const ValueKey('live-decide'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.liveDecidePrompt,
              style: TextStyle(fontSize: 14, height: 1.35, color: t.inkSoft),
            ),
            const SizedBox(height: 10),
            // Under each other: side by side "Strafschoppen" does not fit on
            // a phone.
            if (_match.canStartExtraTime(isCup: widget.isCup)) ...[
              LiveButton(
                key: const ValueKey('live-extra-time'),
                label: l10n.liveExtraTime,
                icon: const Glyph(GlyphName.timer, size: 18),
                background: t.sunken,
                foreground: t.inkSoft,
                tone: LiveTone.secondary,
                expand: true,
                onPressed: busy ? null : () => _extraTime(names),
              ),
              const SizedBox(height: 10),
            ],
            LiveButton(
              key: const ValueKey('live-shootout-start'),
              label: l10n.liveShootout(_match.sport),
              background: t.primary,
              foreground: t.primaryContrast,
              tone: LiveTone.primary,
              expand: true,
              onPressed: busy ? null : _shootout,
            ),
          ],
        ),
      );
    }

    if (sections.isEmpty) return const SizedBox.shrink();
    return Padding(
      key: const ValueKey('live-controls'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < sections.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            sections[i],
          ],
        ],
      ),
    );
  }
}

/// Volle-breedte knop voor starten, rusten en affluiten (allemaal even hoog).
class _MainButton extends StatelessWidget {
  const _MainButton({
    super.key,
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onPressed,
    this.tone,
  });

  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback? onPressed;

  /// Vulling van de stickerknop; zonder houdt hij [background].
  final LiveTone? tone;

  @override
  Widget build(BuildContext context) => LiveButton(
    label: label,
    icon: Icon(icon, size: 16),
    background: background,
    foreground: foreground,
    tone: tone,
    expand: true,
    onPressed: onPressed,
  );
}

/// Uitkomst van de correctie-sheet: rust op de grens ([nextMinute] `null`)
/// of het volgende deel vanaf [nextMinute].
class _OverrunChoice {
  const _OverrunChoice({required this.trim, this.nextMinute});

  final bool trim;
  final int? nextMinute;
}

/// Daan legt boven in een sheet uit wat er gebeurt (regel 6).
class _SheetDaan extends StatelessWidget {
  const _SheetDaan(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: SettingsDaan(
      key: const ValueKey('live-sheet-daan'),
      text: text,
      inSheet: true,
    ),
  );
}

/// Een getalveld onder een smal label; VoiceOver leest het label bij het veld.
class _LabeledMinute extends StatelessWidget {
  const _LabeledMinute({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ExcludeSemantics(child: SettingsFieldLabel(label)),
      Semantics(label: label, child: child),
    ],
  );
}

/// De klok is door de rust heen gelopen: begint de rust nu, of is die al
/// geweest? De app raadt dat niet (zie `OverrunSheet` in de PWA).
class _OverrunSheet extends StatefulWidget {
  const _OverrunSheet({
    required this.clock,
    required this.boundary,
    required this.part,
    required this.breakLabel,
    required this.nextLabel,
    required this.trimCount,
  });

  final String clock;
  final int boundary;
  final String part;
  final String breakLabel;
  final String nextLabel;
  final int trimCount;

  @override
  State<_OverrunSheet> createState() => _OverrunSheetState();
}

class _OverrunSheetState extends State<_OverrunSheet> {
  bool _trim = true;
  late int _resumeAt = widget.boundary;

  void _break() => Navigator.of(context).pop(_OverrunChoice(trim: _trim));

  void _next() => Navigator.of(
    context,
  ).pop(_OverrunChoice(trim: _trim, nextMinute: _resumeAt));

  /// Daan vraagt wat er aan de hand is; de twee antwoorden elk in een crème
  /// paneel, even zwaar (de app raadt niet).
  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    Widget answer({
      required Key key,
      required String title,
      required String body,
      required Widget button,
      Widget? field,
    }) => LivePanel(
      key: key,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: DesignType.wide(fontSize: 16, height: 1.2, color: t.ink),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: TextStyle(fontSize: 13, height: 1.4, color: t.inkSoft),
          ),
          if (field != null) ...[const SizedBox(height: 12), field],
          const SizedBox(height: 12),
          button,
        ],
      ),
    );

    return Column(
      key: const ValueKey('live-overrun-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetDaan(
          l10n.liveOverrunBody(widget.clock, widget.part, widget.boundary),
        ),
        answer(
          key: const ValueKey('live-overrun-panel-break'),
          title: l10n.liveOverrunBreakTitle,
          body: l10n.liveOverrunBreakBody(widget.boundary, widget.part),
          button: SettingsSaveButton(
            key: const ValueKey('live-overrun-break'),
            label: l10n.liveOverrunBreakButton(
              widget.breakLabel,
              widget.boundary,
            ),
            onPressed: _break,
          ),
        ),
        const SizedBox(height: 14),
        answer(
          key: const ValueKey('live-overrun-panel-next'),
          title: l10n.liveOverrunNextTitle,
          body: l10n.liveOverrunNextBody,
          field: _LabeledMinute(
            label: l10n.liveFromMinute,
            child: LiveMinuteField(
              key: const ValueKey('live-overrun-minute'),
              value: _resumeAt,
              onChanged: (v) => setState(() => _resumeAt = v),
            ),
          ),
          button: SettingsSaveButton(
            key: const ValueKey('live-overrun-next'),
            label: widget.nextLabel,
            onPressed: _next,
          ),
        ),
        if (widget.trimCount > 0) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: StickerDivider(),
          ),
          StickerCheckTile(
            key: const ValueKey('live-overrun-trim'),
            value: _trim,
            onChanged: (v) => setState(() => _trim = v),
            contentPadding: EdgeInsets.zero,
            title: Text(
              l10n.liveOverrunTrim(widget.trimCount, widget.boundary),
              style: TextStyle(fontSize: 13, height: 1.4, color: t.ink),
            ),
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _board(context);
  }
}

/// De gelopen speeltijd rechtzetten na de eindfluit.
class _DurationSheet extends StatefulWidget {
  const _DurationSheet({required this.current, required this.suggestion});

  final int current;
  final int? suggestion;

  @override
  State<_DurationSheet> createState() => _DurationSheetState();
}

class _DurationSheetState extends State<_DurationSheet> {
  late int _minutes = widget.current.clamp(1, 300);
  int _version = 0;

  void _suggest(int minutes) => setState(() {
    _minutes = minutes;
    _version++;
  });

  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final suggestion = widget.suggestion;
    return Column(
      key: const ValueKey('live-duration-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetDaan(l10n.liveDurationBody),
        _LabeledMinute(
          label: l10n.liveDurationMinutes,
          child: LiveMinuteField(
            key: ValueKey('live-duration-minutes-$_version'),
            value: _minutes,
            min: 1,
            max: 300,
            width: 112,
            onChanged: (v) => setState(() => _minutes = v),
          ),
        ),
        if (suggestion != null && suggestion != _minutes) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: LiveQuietSticker(
              key: const ValueKey('live-duration-suggest'),
              label: l10n.liveDurationSuggest(suggestion),
              onTap: () => _suggest(suggestion),
            ),
          ),
        ],
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('live-duration-save'),
          label: l10n.liveSave,
          onPressed: () => Navigator.of(context).pop(_minutes),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _board(context);
  }
}

/// De klok gelijkzetten tijdens de wedstrijd, op minuut én seconde
/// (`ClockSheet` in de PWA). Voorgevuld met waar de klok nu staat, zodat
/// een kleine correctie één getal is; daarna tikt het veld niet mee.
class _ClockSheet extends StatefulWidget {
  const _ClockSheet({required this.seconds, required this.running});

  /// Waar de klok nu staat, in seconden.
  final int seconds;
  final bool running;

  @override
  State<_ClockSheet> createState() => _ClockSheetState();
}

class _ClockSheetState extends State<_ClockSheet> {
  late int _minute = (widget.seconds ~/ 60).clamp(0, 120);
  late int _second = widget.seconds % 60;

  String get _time => '$_minute:${_second.toString().padLeft(2, '0')}';

  void _save() => Navigator.of(context).pop((minute: _minute, second: _second));

  Widget _board(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final minute = _LabeledMinute(
      label: l10n.liveClockMinutes,
      child: LiveMinuteField(
        key: const ValueKey('live-clock-minute'),
        value: _minute,
        width: 96,
        onChanged: (v) => setState(() => _minute = v),
      ),
    );
    final second = _LabeledMinute(
      label: l10n.liveClockSeconds,
      child: LiveMinuteField(
        key: const ValueKey('live-clock-second'),
        value: _second,
        max: 59,
        width: 96,
        onChanged: (v) => setState(() => _second = v),
      ),
    );
    return Column(
      key: const ValueKey('live-clock-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetDaan(
          widget.running
              ? l10n.liveClockSetBodyRunning
              : l10n.liveClockSetBodyPaused,
        ),
        // Bij grote tekst onder elkaar: de labels passen niet naast elkaar.
        if (liveStacked(context)) ...[
          minute,
          const SizedBox(height: 12),
          second,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              minute,
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                child: Text(
                  ':',
                  style: DesignType.wide(fontSize: 20, color: t.ink),
                ),
              ),
              second,
            ],
          ),
        const SizedBox(height: 20),
        SettingsSaveButton(
          key: const ValueKey('live-clock-save'),
          label: l10n.liveClockSetTo(_time),
          onPressed: _save,
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return _board(context);
  }
}
