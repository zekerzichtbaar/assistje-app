import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../settings/presentation/widgets/settings_ui.dart';
import '../application/report_controller.dart';
import '../data/models/report_models.dart';
import '../data/scout_file_picker.dart';
import 'widgets/flag_duty_sheet.dart';
import 'widgets/player_stats_sheet.dart';
import 'widgets/report_ui.dart';
import 'widgets/score_sheet.dart';
import 'widgets/scout_import_sheet.dart';

/// Het wedstrijdverslag van wedstrijd [eventId]: de uitslag (doelpunten of
/// setstanden, naar het scoremodel van de sport), het statistiekenblad per
/// speler (kolommen uit het verslag) met scoutimport, en de vlaggersdienst.
///
/// Alleen met de lineup-bevoegdheid; anders een 403-scherm.
class ReportView extends ConsumerWidget {
  const ReportView({super.key, required this.eventId});

  final int eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    if (!membership.can('lineup')) {
      return _ReportScaffold(child: _forbidden(l10n));
    }
    final key = (teamId: membership.team.id, eventId: eventId);
    final async = ref.watch(reportControllerProvider(key));
    final report = async.value;
    if (report != null) {
      return _ReportScaffold(
        subtitle: reportMatchLabel(
          report.event.title,
          report.event.homeTeam,
          report.event.awayTeam,
        ),
        onRefresh: () => _refresh(context, ref, key),
        child: Reveal(
          child: _ReportBody(reportKey: key, report: report),
        ),
      );
    }
    if (async.hasError) {
      return _ReportScaffold(child: _error(context, ref, key, async.error));
    }
    return const _ReportScaffold(
      child: Column(
        key: ValueKey('report-loading'),
        children: [
          Skeleton(height: 120, radius: AssistjeTokens.radius2xl),
          SizedBox(height: 12),
          SkeletonList(count: 3),
        ],
      ),
    );
  }

  static Future<void> _refresh(
    BuildContext context,
    WidgetRef ref,
    ReportKey key,
  ) async {
    ref.invalidate(flagDutyControllerProvider(key));
    final error = await ref
        .read(reportControllerProvider(key).notifier)
        .refresh();
    if (error != null && context.mounted) {
      showReportError(
        context,
        AppLocalizations.of(context).reportLoadError,
        error,
      );
    }
  }

  static Widget _forbidden(AppLocalizations l10n) => EmptyState(
    key: const ValueKey('report-forbidden'),
    icon: PhosphorIconsDuotone.lockSimple,
    title: l10n.reportForbiddenTitle,
    description: l10n.reportForbiddenBody,
  );

  Widget _error(
    BuildContext context,
    WidgetRef ref,
    ReportKey key,
    Object? error,
  ) {
    final l10n = AppLocalizations.of(context);
    return switch (error) {
      ForbiddenException() => _forbidden(l10n),
      NotFoundException() => EmptyState(
        key: const ValueKey('report-not-found'),
        icon: PhosphorIconsDuotone.question,
        title: l10n.reportNotFoundTitle,
        description: l10n.reportNotFoundBody,
      ),
      _ => EmptyState(
        key: const ValueKey('report-error'),
        icon: PhosphorIconsDuotone.warningCircle,
        title: l10n.reportLoadError,
        description: reportErrorText(l10n, error),
        action: PrimaryButton(
          key: const ValueKey('report-retry'),
          label: l10n.retry,
          onPressed: () => _refresh(context, ref, key),
        ),
      ),
    };
  }
}

/// Het scherm rond de inhoud: titel in de topbar, de wedstrijd als
/// ondertitel, scrollen, en (met data) trekken om te verversen.
class _ReportScaffold extends StatelessWidget {
  const _ReportScaffold({required this.child, this.subtitle, this.onRefresh});

  final Widget child;
  final String? subtitle;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final side = reportSide(context);
    final padding = EdgeInsets.fromLTRB(
      side,
      ShellInsets.top(context),
      side,
      ShellInsets.bottom(context),
    );
    final header = (subtitle ?? '').isEmpty
        ? null
        : Padding(
            padding: EdgeInsets.only(bottom: reportGap(context)),
            child: Text(
              subtitle!,
              key: const ValueKey('report-match'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: t.muted),
            ),
          );
    final refresh = onRefresh;
    return ShellBar(
      title: l10n.screenEventReport,
      // Zelfde key als de placeholder (de shell-tests lezen hem).
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        key: const ValueKey('report-screen'),
        body: refresh == null
            ? ListView(padding: padding, children: [?header, child])
            : AppRefresh(
                onRefresh: refresh,
                padding: padding,
                slivers: [
                  if (header != null) SliverToBoxAdapter(child: header),
                  SliverToBoxAdapter(child: child),
                ],
              ),
      ),
    );
  }
}

class _ReportBody extends ConsumerWidget {
  const _ReportBody({required this.reportKey, required this.report});

  final ReportKey reportKey;
  final MatchReport report;

  ReportController _controller(WidgetRef ref) =>
      ref.read(reportControllerProvider(reportKey).notifier);

  Future<void> _editScore(BuildContext context, WidgetRef ref) async {
    unawaited(Haptics.light());
    final l10n = AppLocalizations.of(context);
    final saved = await showScoreSheet(
      context,
      report: report,
      onSaveScore: (home, away) => _controller(ref).saveScore(home, away),
      onSaveSets: (sets) => _controller(ref).saveSets(sets),
    );
    if ((saved ?? false) && context.mounted) {
      showReportSuccess(context, l10n.reportSaved);
    }
  }

  Future<void> _editStats(
    BuildContext context,
    WidgetRef ref,
    ReportPlayer player,
  ) async {
    unawaited(Haptics.selection());
    final l10n = AppLocalizations.of(context);
    final saved = await showPlayerStatsSheet(
      context,
      playerName: player.name,
      columns: report.statColumns,
      values: report.statsFor(player.id),
      onSave: (values) => _controller(ref).savePlayerStats({player.id: values}),
    );
    if ((saved ?? false) && context.mounted) {
      showReportSuccess(context, l10n.reportSaved);
    }
  }

  Future<void> _import(BuildContext context, WidgetRef ref) async {
    unawaited(Haptics.light());
    final l10n = AppLocalizations.of(context);
    final controller = _controller(ref);
    final picker = ref.read(scoutFilePickerProvider);
    final saved = await showScoutImportSheet(
      context,
      report: report,
      pickPdf: picker.pickPdf,
      onRead: controller.previewScout,
      onApply: controller.applyScoutImport,
    );
    if ((saved ?? false) && context.mounted) {
      showReportSuccess(context, l10n.reportScoutApplied);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ScoreCard(report: report, onEdit: () => _editScore(context, ref)),
        _FlagSection(reportKey: reportKey),
        SizedBox(height: reportGap(context)),
        if (report.hasStatsSheet)
          _StatsCard(
            report: report,
            onEdit: (player) => _editStats(context, ref, player),
            onImport: report.canImport ? () => _import(context, ref) : null,
          )
        else if (!dark)
          // Licht: Daan legt het uit (stickervel, regel 6).
          DaanBubble(
            key: const ValueKey('report-timeline-note'),
            text: l10n.reportTimelineNote,
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              l10n.reportTimelineNote,
              key: const ValueKey('report-timeline-note'),
              style: TextStyle(fontSize: 13, color: t.muted),
            ),
          ),
      ],
    );
  }
}

/// De uitslag: thuis – uit, met setstanden bij een sets-sport.
class _ScoreCard extends StatelessWidget {
  const _ScoreCard({required this.report, required this.onEdit});

  final MatchReport report;
  final VoidCallback onEdit;

  /// De kleur van een uitslag voor ons: gewonnen gras, gelijk wit,
  /// verloren roze (nooit rood), zoals de uitslagtegels op `/team`.
  static Color _resultFill(int ours, int theirs) => ours > theirs
      ? AssistjeDesign.grass
      : ours < theirs
      ? AssistjeDesign.chosenAbsent
      : Colors.white;

  /// Licht: een platte kaart (alleen de knop is tikbaar) met de stand als
  /// schuin groot-cijfervlak (stickervel, regel 5: één ding scheef) in de
  /// kleur van de uitslag, en de setstanden als labeltjes.
  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final event = report.event;
    final hasScore = report.homeScore != null || report.awayScore != null;
    final home = report.homeScore ?? 0;
    final away = report.awayScore ?? 0;
    final ours = event.weAreHome ? home : away;
    final theirs = event.weAreHome ? away : home;
    final sets = [...report.sets]
      ..sort((a, b) => a.setNumber.compareTo(b.setNumber));
    const team = TextStyle(
      fontSize: 15,
      height: 1.25,
      fontWeight: FontWeight.w700,
      color: AssistjeDesign.ink,
    );
    final stacked = reportStacked(context);

    final tile = Transform.rotate(
      key: const ValueKey('report-score-tilt'),
      angle: -2 * math.pi / 180,
      child: Container(
        key: const ValueKey('report-score-tile'),
        constraints: const BoxConstraints(minWidth: 96, minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: hasScore ? _resultFill(ours, theirs) : Colors.white,
          borderRadius: BorderRadius.circular(AssistjeDesign.buttonRadius),
          border: Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
          boxShadow: AssistjeDesign.of(context).shadow(StickerLift.button),
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          // Een groot cijfer breekt nooit: het krimpt.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              hasScore ? '$home - $away' : '– - –',
              key: const ValueKey('report-score'),
              maxLines: 1,
              style: DesignType.wide(
                fontSize: 34,
                height: 1.1,
                color: hasScore ? AssistjeDesign.ink : t.muted,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
        ),
      ),
    );
    final homeName = event.homeTeam ?? l10n.reportHome;
    final awayName = event.awayTeam ?? l10n.reportAway;

    return AppCard(
      key: const ValueKey('report-score-card'),
      lifted: false,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportLabel(l10n.reportScoreTitle),
          const SizedBox(height: 14),
          if (stacked)
            Column(
              children: [
                Text(homeName, textAlign: TextAlign.center, style: team),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: tile,
                ),
                const SizedBox(height: 10),
                Text(awayName, textAlign: TextAlign.center, style: team),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: Text(
                    homeName,
                    textAlign: TextAlign.right,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: team,
                  ),
                ),
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: tile,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    awayName,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: team,
                  ),
                ),
              ],
            ),
          if (report.usesSets && sets.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              key: const ValueKey('report-sets'),
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final set in sets)
                  _SetTag(
                    key: ValueKey('report-set-${set.setNumber}'),
                    label: l10n.reportSetScore(set.homePoints, set.awayPoints),
                    fill: _resultFill(
                      event.weAreHome ? set.homePoints : set.awayPoints,
                      event.weAreHome ? set.awayPoints : set.homePoints,
                    ),
                  ),
              ],
            ),
          ],
          if (!hasScore) ...[
            const SizedBox(height: 12),
            Text(
              l10n.reportNoScore,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, height: 1.35, color: t.muted),
            ),
          ],
          const SizedBox(height: 16),
          SecondaryButton(
            key: const ValueKey('report-edit-score'),
            label: report.usesSets ? l10n.reportEditSets : l10n.reportEditScore,
            icon: const Icon(PhosphorIconsBold.pencilSimple, size: 16),
            expand: true,
            onPressed: onEdit,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AssistjeDesign.of(context).dark) return _board(context);
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final event = report.event;
    final hasScore = report.homeScore != null || report.awayScore != null;
    final team = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: t.ink,
    );
    final sets = [...report.sets]
      ..sort((a, b) => a.setNumber.compareTo(b.setNumber));

    return AppCard(
      key: const ValueKey('report-score-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReportLabel(l10n.reportScoreTitle),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  event.homeTeam ?? l10n.reportHome,
                  textAlign: TextAlign.right,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: team,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  hasScore
                      ? '${report.homeScore ?? 0} - ${report.awayScore ?? 0}'
                      : '– - –',
                  key: const ValueKey('report-score'),
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: hasScore ? t.ink : t.muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  event.awayTeam ?? l10n.reportAway,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: team,
                ),
              ),
            ],
          ),
          if (report.usesSets && sets.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              key: const ValueKey('report-sets'),
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final set in sets)
                  AppPill(
                    label: l10n.reportSetScore(set.homePoints, set.awayPoints),
                  ),
              ],
            ),
          ],
          if (!hasScore) ...[
            const SizedBox(height: 8),
            Text(
              l10n.reportNoScore,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: t.muted),
            ),
          ],
          const SizedBox(height: 16),
          SecondaryButton(
            key: const ValueKey('report-edit-score'),
            label: report.usesSets ? l10n.reportEditSets : l10n.reportEditScore,
            icon: const Icon(PhosphorIconsBold.pencilSimple, size: 16),
            expand: true,
            onPressed: onEdit,
          ),
        ],
      ),
    );
  }
}

/// Een setstand als labeltje (licht): de kleur van de uitslag, inkrand
/// zonder schaduw (alleen informatie), het cijfer in Archivo Black.
class _SetTag extends StatelessWidget {
  const _SetTag({super.key, required this.label, required this.fill});

  final String label;
  final Color fill;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
      ),
    ),
    child: Text(
      label,
      maxLines: 1,
      style: DesignType.wide(
        fontSize: 13,
        height: 1.2,
        color: AssistjeDesign.ink,
      ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    ),
  );
}

/// De vlaggersdienst (alleen als deze wedstrijd er een heeft).
class _FlagSection extends ConsumerWidget {
  const _FlagSection({required this.reportKey});

  final ReportKey reportKey;

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    FlagDutyEdit flag,
  ) async {
    unawaited(Haptics.light());
    final l10n = AppLocalizations.of(context);
    final saved = await showFlagDutySheet(
      context,
      flag: flag,
      onSave: (shifts) =>
          ref.read(flagDutyControllerProvider(reportKey).notifier).save(shifts),
    );
    if ((saved ?? false) && context.mounted) {
      showReportSuccess(context, l10n.reportSaved);
    }
  }

  /// Licht: een platte kaart (alleen de knop is tikbaar) met de beurten
  /// onder elkaar, gescheiden door stippellijnen.
  Widget _board(
    BuildContext context,
    WidgetRef ref,
    FlagDutyEdit? flag, {
    required bool failed,
  }) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final gap = reportGap(context);
    if (flag == null) {
      if (!failed) return const SizedBox.shrink();
      return Padding(
        padding: EdgeInsets.only(top: gap),
        child: AppCard(
          key: const ValueKey('report-flag-error'),
          lifted: false,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.reportFlagLoadError,
                style: TextStyle(fontSize: 14, height: 1.35, color: t.inkSoft),
              ),
              const SizedBox(height: 12),
              SecondaryButton(
                key: const ValueKey('report-flag-retry'),
                label: l10n.retry,
                size: AppButtonSize.sm,
                onPressed: () =>
                    ref.invalidate(flagDutyControllerProvider(reportKey)),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(top: gap),
      child: AppCard(
        key: const ValueKey('report-flag-card'),
        lifted: false,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ReportLabel(l10n.reportFlagTitle),
            const SizedBox(height: 8),
            if (flag.shifts.isEmpty)
              Text(
                l10n.reportFlagNone,
                style: TextStyle(fontSize: 14, height: 1.35, color: t.muted),
              )
            else
              for (final (i, shift) in flag.shifts.indexed) ...[
                if (i > 0) const StickerDivider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    l10n.reportFlagShift(
                      flag.candidate(shift.key)?.name ??
                          (i < flag.names.length ? flag.names[i] : '—'),
                      shift.fromMinute,
                    ),
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      color: AssistjeDesign.ink,
                    ),
                  ),
                ),
              ],
            const SizedBox(height: 14),
            SecondaryButton(
              key: const ValueKey('report-edit-flag'),
              label: l10n.reportFlagAssign,
              icon: const AppIcon(PhosphorIconsBold.flag, size: 16),
              expand: true,
              onPressed: () => _edit(context, ref, flag),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final async = ref.watch(flagDutyControllerProvider(reportKey));
    final flag = async.value;
    if (!AssistjeDesign.of(context).dark) {
      return _board(context, ref, flag, failed: async.hasError);
    }

    if (flag == null) {
      if (!async.hasError) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: AppCard(
          key: const ValueKey('report-flag-error'),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.reportFlagLoadError,
                  style: TextStyle(fontSize: 14, color: t.inkSoft),
                ),
              ),
              TextButton(
                onPressed: () =>
                    ref.invalidate(flagDutyControllerProvider(reportKey)),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AppCard(
        key: const ValueKey('report-flag-card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ReportLabel(l10n.reportFlagTitle),
            const SizedBox(height: 8),
            if (flag.shifts.isEmpty)
              Text(
                l10n.reportFlagNone,
                style: TextStyle(fontSize: 14, color: t.muted),
              )
            else
              for (final (i, shift) in flag.shifts.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    l10n.reportFlagShift(
                      flag.candidate(shift.key)?.name ??
                          (i < flag.names.length ? flag.names[i] : '—'),
                      shift.fromMinute,
                    ),
                    style: TextStyle(fontSize: 14, color: t.ink),
                  ),
                ),
            const SizedBox(height: 12),
            SecondaryButton(
              key: const ValueKey('report-edit-flag'),
              label: l10n.reportFlagAssign,
              icon: const AppIcon(PhosphorIconsBold.flag, size: 16),
              expand: true,
              onPressed: () => _edit(context, ref, flag),
            ),
          ],
        ),
      ),
    );
  }
}

/// Het statistiekenblad: per speler de hoofdcijfers; tikken opent alle
/// kolommen.
class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.report,
    required this.onEdit,
    required this.onImport,
  });

  final MatchReport report;
  final ValueChanged<ReportPlayer> onEdit;
  final VoidCallback? onImport;

  /// Licht: zonder opstelling een crème paneel (alleen informatie); de
  /// spelers in één kaart met schaduw (elke rij opent het blad), gescheiden
  /// door stippellijnen; Daan sluit de lijst af met de uitleg, of zegt het
  /// als er nog niemand is.
  Widget _board(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final players = report.players;
    final headline = headlineStatColumns(report.statColumns);
    final gap = reportGap(context);
    final onImport = this.onImport;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (report.lineup.isEmpty) ...[
          Container(
            key: const ValueKey('report-no-lineup'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: reportPanel(context),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AppIcon(
                  PhosphorIconsBold.info,
                  size: 18,
                  color: AssistjeDesign.ink,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.reportStatsNoLineup,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                      color: AssistjeDesign.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: gap),
        ],
        if (players.isEmpty)
          DaanBubble(
            key: const ValueKey('report-stats-empty'),
            text: l10n.reportStatsEmpty,
          )
        else ...[
          // De kop van het blad op de grond (zoals de sectiekoppen van de
          // instellingen), met Importeren ernaast; de kaart zelf bevat alleen
          // de spelers.
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Wrap(
              key: const ValueKey('report-stats-head'),
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l10n.reportStatsIntro.toUpperCase(),
                    style: SettingsSection.boardTitleStyle(),
                  ),
                ),
                if (onImport != null)
                  SecondaryButton(
                    key: const ValueKey('report-import'),
                    label: l10n.reportStatsImport,
                    icon: const Icon(PhosphorIconsBold.filePdf),
                    size: AppButtonSize.sm,
                    onPressed: onImport,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          AppCard(
            key: const ValueKey('report-stats-card'),
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Row(
                    children: [
                      Expanded(child: ReportLabel(l10n.reportStatsPlayer)),
                      for (final column in headline)
                        SizedBox(
                          width: 48,
                          child: Center(
                            key: ValueKey('report-col-$column'),
                            child: ReportLabel(statLabel(l10n, column)),
                          ),
                        ),
                      const SizedBox(width: 20),
                    ],
                  ),
                ),
                for (final (i, player) in players.indexed) ...[
                  if (i > 0) const StickerDivider(indent: 16, endIndent: 16),
                  _StatsRow(
                    player: player,
                    columns: headline,
                    values: report.statsFor(player.id),
                    onTap: () => onEdit(player),
                  ),
                ],
                const SizedBox(height: 6),
              ],
            ),
          ),
          SizedBox(height: gap),
          DaanBubble(
            key: const ValueKey('report-stats-hint'),
            title: l10n.reportStatsEditHint,
            text: l10n.reportStatsFootnote,
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);
    final players = report.players;
    final headline = headlineStatColumns(report.statColumns);
    final small = TextStyle(fontSize: 12, color: t.muted);
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (!dark) return _board(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (report.lineup.isEmpty)
          Container(
            key: const ValueKey('report-no-lineup'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            // Een gele sticker (huisstijlgeel met inkrand).
            decoration: BoxDecoration(
              color: dark
                  ? AssistjeDesign.sun.withValues(alpha: 0.18)
                  : AssistjeDesign.sun,
              borderRadius: BorderRadius.circular(AssistjeTokens.radiusLg),
              border: dark
                  ? null
                  : Border.all(
                      color: AssistjeDesign.ink,
                      width: AssistjeDesign.stickerBorder,
                    ),
            ),
            child: Text(
              l10n.reportStatsNoLineup,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: dark ? t.ink : AssistjeDesign.ink,
              ),
            ),
          ),
        AppCard(
          key: const ValueKey('report-stats-card'),
          padding: EdgeInsets.zero,
          child: players.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    l10n.reportStatsEmpty,
                    key: const ValueKey('report-stats-empty'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: t.muted),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.reportStatsIntro,
                              style: TextStyle(fontSize: 14, color: t.inkSoft),
                            ),
                          ),
                          if (onImport != null)
                            TextButton(
                              key: const ValueKey('report-import'),
                              onPressed: onImport,
                              child: Text(l10n.reportStatsImport),
                            ),
                        ],
                      ),
                    ),
                    const StickerDivider(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Row(
                        children: [
                          Expanded(child: ReportLabel(l10n.reportStatsPlayer)),
                          for (final column in headline)
                            SizedBox(
                              width: 48,
                              child: Center(
                                key: ValueKey('report-col-$column'),
                                child: ReportLabel(statLabel(l10n, column)),
                              ),
                            ),
                          const SizedBox(width: 20),
                        ],
                      ),
                    ),
                    for (final player in players)
                      _StatsRow(
                        player: player,
                        columns: headline,
                        values: report.statsFor(player.id),
                        onTap: () => onEdit(player),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Text(
                        '${l10n.reportStatsEditHint} ${l10n.reportStatsFootnote}',
                        style: small,
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({
    required this.player,
    required this.columns,
    required this.values,
    required this.onTap,
  });

  final ReportPlayer player;
  final List<String> columns;
  final Map<String, int> values;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return InkWell(
      key: ValueKey('report-player-${player.id}'),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: dark ? 10 : 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                player.shirtNumber == null
                    ? player.name
                    : '${player.shirtNumber}. ${player.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: dark
                    ? TextStyle(fontSize: 14, color: t.ink)
                    : const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AssistjeDesign.ink,
                      ),
              ),
            ),
            for (final column in columns)
              SizedBox(
                width: 48,
                child: dark
                    ? Text(
                        '${values[column] ?? 0}',
                        key: ValueKey('report-value-${player.id}-$column'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: (values[column] ?? 0) == 0 ? t.muted : t.ink,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      )
                    // Licht: cijfers in Archivo Black; ze krimpen, breken
                    // nooit.
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${values[column] ?? 0}',
                          key: ValueKey('report-value-${player.id}-$column'),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          style:
                              DesignType.wide(
                                fontSize: 15,
                                color: (values[column] ?? 0) == 0
                                    ? t.muted
                                    : AssistjeDesign.ink,
                              ).copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                      ),
              ),
            Icon(PhosphorIconsBold.caretRight, size: 14, color: t.muted),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}
