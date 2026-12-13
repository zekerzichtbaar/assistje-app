import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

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

/// Trainer-bediening van de wedstrijdklok (`MatchClockControls.tsx`):
/// Start → rust/hervat → volgend deel → einde, met heropenen, speelduur
/// rechtzetten en het verslag wissen. Elke knop die de klok verzet vraagt
/// eerst bevestiging. Hoe de delen heten komt uit `rules.periods`.
///
/// Tijdens de wedstrijd kan de klok gelijkgezet worden; na de eindfluit van
/// een gelijke beker volgen verlenging en/of strafschoppen.
///
/// Licht (stickervel): correcties ("Klok gelijkzetten") zijn kleine witte
/// stickers in plaats van onderstreepte tekst, een te lang doorgelopen rust
/// is perzik, het volgende deel staat in een crème paneel en de bekerkeuze
/// onder een stippellijn. Donker: de vorm van altijd.
class LiveClockControls extends StatefulWidget {
  const LiveClockControls({
    super.key,
    required this.match,
    required this.now,
    required this.controller,
    required this.run,
    required this.busy,
    this.isCup = false,
  });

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
  bool _lateStart = false;
  int _startMinute = 0;
  int? _nextMinute;

  LiveMatch get _match => widget.match;
  LiveClock get _clock => _match.clock;
  LiveController get _c => widget.controller;

  /// Waar het volgende deel standaard begint: het einde van dit deel.
  int _defaultNext(LivePeriodNames names) =>
      _clock.periodEnd ?? (names.minutes ?? 0) * _clock.currentPeriod;

  /// Delen van de reguliere speeltijd (van de server, anders de sport).
  int _regular(LivePeriodNames names) =>
      _clock.regularPeriods > 0 ? _clock.regularPeriods : names.count;

  /// Delen van déze wedstrijd: bij een verlenging meer dan de sport kent.
  int _totalParts(LivePeriodNames names) =>
      _clock.periodEnds.isNotEmpty ? _clock.periodEnds.length : names.count;

  /// Volgt er na dit deel een verlengingsdeel (of loopt de verlenging al)?
  bool _inExtraTime(LivePeriodNames names) =>
      _clock.extraTime && _clock.currentPeriod >= _regular(names);

  /// Volle speeltijd: het einde van het laatste deel (ook na verlenging).
  int? _fullTime(LivePeriodNames names) =>
      _clock.periodEnds.isNotEmpty ? _clock.periodEnds.last : names.fullTime;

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
      title: l10n.liveConfirmStartTitle,
      message: minute > 0
          ? l10n.liveConfirmStartFrom(minute)
          : l10n.liveConfirmStartBody,
      confirmLabel: l10n.liveConfirmStartLabel,
    );
    if (!ok || !mounted) return;
    await _run(() => _c.start(minute: minute));
  }

  Future<void> _pause(LivePeriodNames names, {required bool overdue}) async {
    final l10n = AppLocalizations.of(context);
    if (widget.busy) return;
    final boundary = _clock.periodEnd;
    if (overdue && boundary != null) {
      await _overrun(names, boundary);
      return;
    }
    final ok = await confirmLive(
      context,
      title: l10n.liveConfirmBreakTitle(names.breakLabel),
      message: l10n.liveConfirmBreakBody(_clock.labelAt(widget.now)),
      confirmLabel: names.breakLabel,
    );
    if (!ok || !mounted) return;
    // Rusten op de grens van het deel, niet op de klokstand: blessuretijd
    // hoort niet in de nummering (anders begint de tweede helft op 48).
    await _run(() => _c.pause(minute: boundary));
  }

  Future<void> _next(LivePeriodNames names) async {
    final l10n = AppLocalizations.of(context);
    if (widget.busy) return;
    final minute = _nextMinute ?? _defaultNext(names);
    final ok = await confirmLive(
      context,
      title: '${_nextLabel(l10n, names)}?',
      message: l10n.liveConfirmNextBody(minute),
      confirmLabel: l10n.liveConfirmStartLabel,
    );
    if (!ok || !mounted) return;
    await _run(() => _c.nextPeriod(minute: minute));
    if (mounted) setState(() => _nextMinute = null);
  }

  Future<void> _stop() async {
    final l10n = AppLocalizations.of(context);
    if (widget.busy) return;
    final ok = await confirmLive(
      context,
      title: l10n.liveConfirmStopTitle,
      message: l10n.liveConfirmStopBody,
      confirmLabel: l10n.liveConfirmStopLabel,
    );
    if (!ok || !mounted) return;
    await _run(_c.stop);
  }

  Future<void> _restore() async {
    final l10n = AppLocalizations.of(context);
    if (widget.busy) return;
    final ok = await confirmLive(
      context,
      title: l10n.liveRestoreTitle,
      message: l10n.liveRestoreBody,
      confirmLabel: l10n.liveRestoreLabel,
    );
    if (!ok || !mounted) return;
    await _run(_c.reset);
  }

  Future<void> _resetReport() async {
    final l10n = AppLocalizations.of(context);
    if (widget.busy) return;
    final ok = await confirmLive(
      context,
      title: l10n.liveResetTitle,
      message: l10n.liveResetBody,
      confirmLabel: l10n.liveResetConfirm,
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _run(_c.reset);
  }

  Future<void> _duration(LivePeriodNames names) async {
    final l10n = AppLocalizations.of(context);
    final minutes = await showAppSheet<int>(
      context: context,
      title: l10n.liveDurationTitle,
      // Licht: met Daan erbij past hij bij grote tekst niet meer in beeld.
      scrollable: !AssistjeDesign.of(context).dark,
      builder: (_) => _DurationSheet(
        current: _clock.minuteAt(widget.now),
        suggestion: _fullTime(names),
      ),
    );
    if (minutes == null || !mounted) return;
    await _run(() => _c.setDuration(minutes));
  }

  Future<void> _overrun(LivePeriodNames names, int boundary) async {
    final l10n = AppLocalizations.of(context);
    final trimCount = _match.entryMinutes.where((m) => m > boundary).length;
    final choice = await showAppSheet<_OverrunChoice>(
      context: context,
      title: l10n.liveOverrunTitle,
      scrollable: true,
      builder: (_) => _OverrunSheet(
        clock: _clock.labelAt(widget.now),
        boundary: boundary,
        part: names.part,
        breakLabel: names.breakLabel,
        nextLabel: _nextLabel(l10n, names),
        trimCount: trimCount,
      ),
    );
    if (choice == null || !mounted) return;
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
  Future<void> _setClock() async {
    final l10n = AppLocalizations.of(context);
    if (widget.busy) return;
    final picked = await showAppSheet<({int minute, int second})>(
      context: context,
      title: l10n.liveClockSet,
      scrollable: !AssistjeDesign.of(context).dark,
      builder: (_) => _ClockSheet(
        seconds: _clock.secondsAt(widget.now),
        running: _clock.running,
      ),
    );
    if (picked == null || !mounted) return;
    await _run(() => _c.setClock(minute: picked.minute, second: picked.second));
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
        _fullTime(names) ?? 0,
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
      title: l10n.liveConfirmShootoutTitle,
      message: l10n.liveConfirmShootoutBody,
      confirmLabel: l10n.liveConfirmShootoutLabel,
    );
    if (!ok || !mounted) return;
    await widget.run(_c.startShootout, errorTitle: l10n.liveShootoutError);
  }

  String _nextLabel(AppLocalizations l10n, LivePeriodNames names) {
    if (names.part.isEmpty) return l10n.liveResume;
    // In de verlenging heet het naar de verlenging (zoals de PWA).
    if (_inExtraTime(names)) {
      return _clock.currentPeriod == _regular(names)
          ? l10n.liveStartExtraTime
          : l10n.liveStartExtraNext(names.part);
    }
    return l10n.liveStartNext(_clock.currentPeriod + 1, names.part);
  }

  /// Op rust: vanaf welke minuut het volgende deel begint, met de knop.
  Widget _nextPart(LivePeriodNames names) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final label = names.part.isEmpty
        ? l10n.liveFromMinute
        : _inExtraTime(names)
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
      label: _nextLabel(l10n, names),
      icon: const Icon(PhosphorIconsFill.play, size: 16),
      background: t.primary,
      foreground: t.primaryContrast,
      tone: LiveTone.primary,
      small: dark,
      onPressed: widget.busy ? null : () => _next(names),
    );
    // Wrap: bij grote tekst (of een lange knop als "Start 2e helft
    // verlenging") zakt de knop onder het minuutveld.
    if (!dark) {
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
                Semantics(label: label, textField: true, child: minute),
                button,
              ],
            ),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 12, color: t.muted),
                ),
              ),
              const SizedBox(width: 8),
              minute,
            ],
          ),
          button,
        ],
      ),
    );
  }

  /// Afgelopen (licht): speelduur, heropenen en wissen (of herstellen) als
  /// losse stickers. Heropenen en wissen blijven bij elkaar.
  Widget _endedBoard(LivePeriodNames names) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final busy = widget.busy;
    LiveButton button(
      String key,
      String label,
      VoidCallback onPressed, {
      IconData? icon,
    }) => LiveButton(
      key: ValueKey(key),
      label: label,
      icon: icon == null ? null : Icon(icon, size: 16),
      background: t.surface,
      foreground: AssistjeDesign.ink,
      tone: LiveTone.secondary,
      onPressed: busy ? null : onPressed,
    );
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        button(
          'live-duration',
          l10n.liveEndedDuration(_clock.mmssAt(widget.now)),
          () => _duration(names),
        ),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            // Niet tijdens de strafschoppen: zie [_ended].
            if (_clock.shootout == null)
              button(
                'live-reopen',
                l10n.liveReopen,
                () => _run(_c.reopen),
                icon: PhosphorIconsBold.arrowCounterClockwise,
              ),
            if (_match.hasEntries)
              StickerIconButton(
                key: const ValueKey('live-reset'),
                label: l10n.liveResetLabel,
                icon: const Icon(
                  PhosphorIconsBold.trash,
                  size: 18,
                  color: AssistjeDesign.dangerText,
                ),
                onTap: busy ? null : _resetReport,
              )
            else
              button(
                'live-restore',
                l10n.liveRestoreLabel,
                _restore,
                icon: PhosphorIconsBold.arrowsClockwise,
              ),
          ],
        ),
      ],
    );
  }

  /// Afgelopen (donker).
  Widget _ended(LivePeriodNames names) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    // Wrap: bij grote tekst zakken de knoppen onder de speelduur in plaats
    // van die tot "A…" in te drukken.
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton(
          key: const ValueKey('live-duration'),
          onPressed: widget.busy ? null : () => _duration(names),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: t.line),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AssistjeTokens.radiusLg),
            ),
          ),
          child: Text(
            l10n.liveEndedDuration(_clock.mmssAt(widget.now)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: t.inkSoft,
            ),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Niet tijdens de strafschoppen: die horen bij een
            // afgefloten wedstrijd (de server heropent dan ook niet).
            // Eerst de serie wissen.
            if (_clock.shootout == null) ...[
              LiveButton(
                key: const ValueKey('live-reopen'),
                label: l10n.liveReopen,
                icon: const Icon(
                  PhosphorIconsBold.arrowCounterClockwise,
                  size: 16,
                ),
                background: t.sunken,
                foreground: t.inkSoft,
                tone: LiveTone.secondary,
                small: true,
                onPressed: widget.busy ? null : () => _run(_c.reopen),
              ),
              const SizedBox(width: 8),
            ],
            if (_match.hasEntries)
              // Eén knop voor VoiceOver: het label hoort bij de tikbare
              // knop zelf (die heeft alleen een icoon).
              MergeSemantics(
                child: Semantics(
                  label: l10n.liveResetLabel,
                  button: true,
                  child: LiveButton(
                    key: const ValueKey('live-reset'),
                    label: '',
                    icon: const Icon(PhosphorIconsBold.trash, size: 16),
                    background: t.surface,
                    foreground: AssistjeDesign.dangerTextDark,
                    tone: LiveTone.danger,
                    small: true,
                    onPressed: widget.busy ? null : _resetReport,
                  ),
                ),
              )
            else
              LiveButton(
                key: const ValueKey('live-restore'),
                label: l10n.liveRestoreLabel,
                icon: const Icon(PhosphorIconsBold.arrowsClockwise, size: 16),
                background: t.sunken,
                foreground: t.inkSoft,
                tone: LiveTone.secondary,
                small: true,
                onPressed: widget.busy ? null : _restore,
              ),
          ],
        ),
      ],
    );
  }

  /// Een correctie, geen handeling die bij elke wedstrijd hoort: geen volle
  /// knop. Licht een kleine sticker, donker een onderstreepte tekstknop.
  Widget _correction({
    required Key key,
    required String label,
    required VoidCallback? onTap,
  }) {
    final t = AssistjeTokens.of(context);
    return Center(
      child: !AssistjeDesign.of(context).dark
          ? LiveQuietSticker(key: key, label: label, onTap: onTap)
          : TextButton(
              key: key,
              onPressed: onTap,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: t.muted,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    final names = LivePeriodNames.of(l10n, _match.rules);
    final clock = _clock;
    final now = widget.now;
    final busy = widget.busy;
    final minute = clock.minuteAt(now);
    final stoppage = clock.stoppageAt(now);
    final boundary = clock.periodEnd;
    final hasNextPart = clock.currentPeriod < _totalParts(names);
    final overrun = clock.running && hasNextPart && stoppage > 0;
    final overdue = overrun && stoppage > liveStoppageGrace;
    final fullTime = _fullTime(names);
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
              DateFormat('HH:mm', 'nl').format(startsAt.toLocal()),
            ),
          ),
        _MainButton(
          key: const ValueKey('live-start'),
          label: names.part.isEmpty
              ? l10n.liveStartMatch
              : l10n.liveStartFirst(names.part),
          icon: PhosphorIconsFill.play,
          background: t.primary,
          foreground: t.primaryContrast,
          tone: LiveTone.primary,
          onPressed: busy ? null : _start,
        ),
        if (_lateStart && !dark)
          // Wrap: bij grote tekst zakt het veld onder het label.
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: [
              Text(
                l10n.liveFromMinute.toUpperCase(),
                style: SettingsFieldLabel.boardStyle(),
              ),
              LiveMinuteField(
                key: const ValueKey('live-start-minute'),
                value: _startMinute,
                onChanged: (v) => setState(() => _startMinute = v),
              ),
            ],
          )
        else if (_lateStart)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                l10n.liveFromMinute,
                style: TextStyle(fontSize: 13, color: t.muted),
              ),
              const SizedBox(width: 8),
              LiveMinuteField(
                key: const ValueKey('live-start-minute'),
                value: _startMinute,
                onChanged: (v) => setState(() => _startMinute = v),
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
            onTap: () => _overrun(names, boundary),
          ),
        if (clock.running)
          _MainButton(
            key: const ValueKey('live-pause'),
            label: names.breakLabel,
            icon: PhosphorIconsFill.pause,
            // Te laat: perzik met inkt (licht) of amber (donker); doorgelopen
            // wordt primary. De andere kleuren kiest [LiveTone].
            background: dark ? StatusColors.amber700 : AssistjeDesign.peach,
            foreground: dark ? Colors.white : AssistjeDesign.ink,
            tone: overdue
                ? null
                : overrun
                ? LiveTone.primary
                : LiveTone.secondary,
            onPressed: busy ? null : () => _pause(names, overdue: overdue),
          )
        else
          _MainButton(
            key: const ValueKey('live-resume'),
            label: l10n.liveResume,
            icon: PhosphorIconsFill.play,
            background: t.sunken,
            foreground: t.inkSoft,
            tone: LiveTone.secondary,
            onPressed: busy ? null : () => _run(_c.resume),
          ),
        if (clock.isPaused && hasNextPart) _nextPart(names),
        if (overtime)
          LiveNotice(
            key: const ValueKey('live-overtime'),
            text: l10n.liveOvertime(minute),
          ),
        _MainButton(
          key: const ValueKey('live-stop'),
          label: l10n.liveStop,
          icon: PhosphorIconsFill.stop,
          background: t.surface,
          foreground: dark
              ? AssistjeDesign.dangerTextDark
              : AssistjeDesign.dangerText,
          // Danger is nooit vol rood; na een half uur te lang draagt de
          // melding erboven de urgentie.
          tone: LiveTone.danger,
          onPressed: busy ? null : _stop,
        ),
        _correction(
          key: const ValueKey('live-clock-set'),
          label: l10n.liveClockSet,
          onTap: busy ? null : _setClock,
        ),
        if (misfire)
          _correction(
            key: const ValueKey('live-misfire'),
            label: l10n.liveMisfire,
            onTap: busy ? null : _restore,
          ),
      ]);
    } else {
      sections.add(dark ? _ended(names) : _endedBoard(names));
      if (_match.canDecide(isCup: widget.isCup)) {
        sections.add(
          Column(
            key: const ValueKey('live-decide'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!dark) ...[
                const StickerDivider(),
                const SizedBox(height: 12),
              ],
              Text(
                l10n.liveDecidePrompt,
                style: dark
                    ? TextStyle(fontSize: 12, color: t.muted)
                    : TextStyle(fontSize: 14, height: 1.35, color: t.inkSoft),
              ),
              SizedBox(height: dark ? 8 : 10),
              // Wrap: bij grote tekst onder elkaar in plaats van afgekapt.
              LayoutBuilder(
                builder: (context, constraints) {
                  final buttons = [
                    if (_match.canStartExtraTime(isCup: widget.isCup))
                      LiveButton(
                        key: const ValueKey('live-extra-time'),
                        label: l10n.liveExtraTime,
                        icon: const Glyph(GlyphName.timer, size: 18),
                        background: t.sunken,
                        foreground: t.inkSoft,
                        tone: LiveTone.secondary,
                        small: dark,
                        expand: true,
                        onPressed: busy ? null : () => _extraTime(names),
                      ),
                    LiveButton(
                      key: const ValueKey('live-shootout-start'),
                      label: l10n.liveShootout,
                      icon: const AppIcon(
                        PhosphorIconsDuotone.soccerBall,
                        size: 16,
                      ),
                      background: t.primary,
                      foreground: t.primaryContrast,
                      tone: LiveTone.primary,
                      small: dark,
                      expand: true,
                      onPressed: busy ? null : _shootout,
                    ),
                  ];
                  final stacked =
                      MediaQuery.textScalerOf(context).scale(14) > 20 ||
                      constraints.maxWidth < 280;
                  if (stacked) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < buttons.length; i++) ...[
                          if (i > 0) SizedBox(height: dark ? 8 : 10),
                          buttons[i],
                        ],
                      ],
                    );
                  }
                  return Row(
                    children: [
                      for (var i = 0; i < buttons.length; i++) ...[
                        if (i > 0) SizedBox(width: dark ? 8 : 10),
                        Expanded(child: buttons[i]),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        );
      }
    }

    return Padding(
      key: const ValueKey('live-controls'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < sections.length; i++) ...[
            if (i > 0) SizedBox(height: dark ? 8 : 12),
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

/// Licht: Daan legt boven in een sheet uit wat er gebeurt (regel 6).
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

/// Licht: een getalveld onder een smal label; VoiceOver leest het label bij
/// het veld.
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
      Semantics(label: label, textField: true, child: child),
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

  /// Licht: Daan vraagt wat er aan de hand is; de twee antwoorden elk in een
  /// crème paneel, even zwaar (de app raadt niet).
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
            style: DesignType.wide(
              fontSize: 16,
              height: 1.2,
              color: AssistjeDesign.ink,
            ),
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
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AssistjeDesign.ink,
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AssistjeDesign.of(context).dark) return _board(context);
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    Widget block(List<Widget> children) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(AssistjeTokens.radiusXl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            children[i],
          ],
        ],
      ),
    );
    final title = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: t.ink,
    );
    final body = TextStyle(fontSize: 12, height: 1.35, color: t.muted);

    return Column(
      key: const ValueKey('live-overrun-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.liveOverrunBody(widget.clock, widget.part, widget.boundary),
          style: TextStyle(fontSize: 14, color: t.inkSoft),
        ),
        const SizedBox(height: 16),
        block([
          Text(l10n.liveOverrunBreakTitle, style: title),
          Text(
            l10n.liveOverrunBreakBody(widget.boundary, widget.part),
            style: body,
          ),
          PrimaryButton(
            key: const ValueKey('live-overrun-break'),
            label: l10n.liveOverrunBreakButton(
              widget.breakLabel,
              widget.boundary,
            ),
            expand: true,
            onPressed: _break,
          ),
        ]),
        const SizedBox(height: 12),
        block([
          Text(l10n.liveOverrunNextTitle, style: title),
          Text(l10n.liveOverrunNextBody, style: body),
          Row(
            children: [
              Text(l10n.liveFromMinute, style: body),
              const SizedBox(width: 8),
              LiveMinuteField(
                key: const ValueKey('live-overrun-minute'),
                value: _resumeAt,
                width: 72,
                onChanged: (v) => setState(() => _resumeAt = v),
              ),
            ],
          ),
          LiveButton(
            key: const ValueKey('live-overrun-next'),
            label: widget.nextLabel,
            background: t.primary,
            foreground: t.primaryContrast,
            tone: LiveTone.primary,
            expand: true,
            onPressed: _next,
          ),
        ]),
        if (widget.trimCount > 0) ...[
          const SizedBox(height: 12),
          StickerCheckTile(
            key: const ValueKey('live-overrun-trim'),
            value: _trim,
            onChanged: (v) => setState(() => _trim = v),
            contentPadding: EdgeInsets.zero,
            title: Text(
              l10n.liveOverrunTrim(widget.trimCount, widget.boundary),
              style: TextStyle(fontSize: 12, color: t.inkSoft),
            ),
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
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
    if (!AssistjeDesign.of(context).dark) return _board(context);
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final suggestion = widget.suggestion;
    return Column(
      key: const ValueKey('live-duration-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.liveDurationBody,
          style: TextStyle(fontSize: 14, color: t.inkSoft),
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: LiveMinuteField(
            key: ValueKey('live-duration-minutes-$_version'),
            value: _minutes,
            min: 1,
            max: 300,
            width: 112,
            label: l10n.liveDurationMinutes,
            onChanged: (v) => setState(() => _minutes = v),
          ),
        ),
        if (suggestion != null && suggestion != _minutes) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: SecondaryButton(
              key: const ValueKey('live-duration-suggest'),
              label: l10n.liveDurationSuggest(suggestion),
              onPressed: () => _suggest(suggestion),
            ),
          ),
        ],
        const SizedBox(height: 16),
        PrimaryButton(
          key: const ValueKey('live-duration-save'),
          label: l10n.liveSave,
          expand: true,
          onPressed: () => Navigator.of(context).pop(_minutes),
        ),
        const SizedBox(height: 8),
      ],
    );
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
                  style: DesignType.wide(
                    fontSize: 20,
                    color: AssistjeDesign.ink,
                  ),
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
    if (!AssistjeDesign.of(context).dark) return _board(context);
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    return Column(
      key: const ValueKey('live-clock-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.running
              ? l10n.liveClockSetBodyRunning
              : l10n.liveClockSetBodyPaused,
          style: TextStyle(fontSize: 14, color: t.inkSoft),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            LiveMinuteField(
              key: const ValueKey('live-clock-minute'),
              value: _minute,
              width: 96,
              label: l10n.liveClockMinutes,
              onChanged: (v) => setState(() => _minute = v),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                ':',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: t.muted,
                ),
              ),
            ),
            LiveMinuteField(
              key: const ValueKey('live-clock-second'),
              value: _second,
              max: 59,
              width: 96,
              label: l10n.liveClockSeconds,
              onChanged: (v) => setState(() => _second = v),
            ),
          ],
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          key: const ValueKey('live-clock-save'),
          label: l10n.liveClockSetTo(_time),
          expand: true,
          onPressed: _save,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
