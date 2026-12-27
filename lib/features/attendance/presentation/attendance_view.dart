import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/theme/assistje_tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../agenda/data/models/agenda_models.dart';
import '../../agenda/presentation/widgets/absence_reason_sheet.dart';
import '../../event/application/event_detail_controller.dart';
import '../../event/presentation/widgets/event_responses_card.dart';
import '../../team/application/sport_info.dart';
import '../application/attendance_controller.dart';
import '../data/models/attendance_models.dart';
import 'widgets/attendance_row_tile.dart';
import 'widgets/attendance_ui.dart';
import 'widgets/guest_sheet.dart';

/// De aanwezigheid van één event voor de trainer
/// (`Pages/Trainer/Events/Attendance.tsx`): de opkomst, spelers per
/// antwoord, de staf en de gasten. Tik op iemand om namens hem een antwoord
/// te zetten; gasten toevoegen en weghalen. Trekken = verversen.
class AttendanceView extends ConsumerStatefulWidget {
  const AttendanceView({super.key, required this.eventId});

  final int eventId;

  @override
  ConsumerState<AttendanceView> createState() => _AttendanceViewState();
}

class _AttendanceViewState extends ConsumerState<AttendanceView> {
  EventKey _key(int teamId) => (teamId: teamId, eventId: widget.eventId);

  AttendanceController _controller(int teamId) =>
      ref.read(attendanceControllerProvider(_key(teamId)).notifier);

  AppLocalizations get _l10n => AppLocalizations.of(context);

  Future<void> _refresh(int teamId) async {
    final error = await _controller(teamId).refresh();
    if (error != null && mounted) {
      showAttendanceError(context, _l10n.attendanceLoadError, error);
    }
  }

  /// Eén tik op een antwoordknop zet het antwoord meteen (optimistisch), zoals op het web; bij een fout gaat hij terug.
  Future<void> _answer(
    int teamId,
    AttendanceRow row,
    AttendanceStatus status,
  ) async {
    unawaited(Haptics.light());
    if (row.status == status) return;
    final l10n = _l10n;
    // Vraagt het team om een reden bij afmelden, dan mag de trainer er ook
    // een bij zetten als hij iemand afmeldt ("te laat afgemeld"); hoeft niet.
    String? reason;
    final asksReason =
        ref.read(currentMembershipProvider)?.hasFeature('absence_reason') ??
        false;
    if (status == AttendanceStatus.absent && !row.isStaff && asksReason) {
      reason = await showAbsenceReasonSheet(
        context,
        status: status,
        forName: row.name.split(' ').first,
      );
      if (reason == null || !mounted) return;
    }
    final error = await _controller(
      teamId,
    ).setStatus(row, status, reason: reason);
    if (error != null && mounted) {
      showAttendanceError(context, l10n.attendanceSaveFailed, error);
    }
  }

  /// How many players are being put on present right now; keeps the button in
  /// place (and its number still) until that is done.
  int? _fillingIn;

  Future<void> _allPresent(int teamId, int count) async {
    unawaited(Haptics.light());
    final l10n = _l10n;
    final ok = await showConfirmDialog(
      context,
      title: l10n.attendanceAllPresentTitle(count),
      message: l10n.attendanceAllPresentBody,
      confirmLabel: l10n.attendanceAllPresentConfirm,
      cancelLabel: l10n.attendanceCancel,
      cancelKey: const ValueKey('attendance-confirm-cancel'),
      confirmKey: const ValueKey('attendance-confirm-ok'),
    );
    if (!ok || !mounted) return;
    setState(() => _fillingIn = count);
    final error = await _controller(teamId).setOpenPlayersPresent();
    if (!mounted) return;
    setState(() => _fillingIn = null);
    if (error != null) {
      showAttendanceError(context, l10n.attendanceSaveFailed, error);
    }
  }

  Future<void> _addGuest(int teamId, Map<String, String> positions) async {
    unawaited(Haptics.light());
    final l10n = _l10n;
    final controller = _controller(teamId);
    final added = await showGuestSheet(
      context,
      eventKey: _key(teamId),
      positions: positions,
      onAddExisting: controller.addExistingGuest,
      onCreate: controller.createGuest,
    );
    if ((added ?? false) && mounted) {
      showAttendanceSuccess(context, l10n.attendanceGuestAdded);
    }
  }

  Future<void> _removeGuest(int teamId, AttendanceRow row) async {
    final l10n = _l10n;
    if (!await confirmAttendanceRemove(
      context,
      l10n.attendanceRemoveGuestConfirm(row.name),
    )) {
      return;
    }
    final error = await _controller(teamId).removeGuest(row);
    if (!mounted) return;
    if (error != null) {
      showAttendanceError(context, l10n.attendanceGuestFailed, error);
    } else {
      showAttendanceSuccess(context, l10n.attendanceGuestRemoved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final teamId = membership.team.id;
    final l10n = _l10n;
    final async = ref.watch(attendanceControllerProvider(_key(teamId)));
    final attendance = async.value;
    final sport = SportInfo.of(membership);
    final List<Widget> content;
    if (attendance != null) {
      content = [
        SliverReveal(
          sliver: SliverMainAxisGroup(
            slivers: _list(teamId, attendance, sport),
          ),
        ),
      ];
    } else if (async.hasError) {
      content = [SliverToBoxAdapter(child: _errorState(teamId, async.error))];
    } else {
      content = const [
        SliverToBoxAdapter(
          child: Column(
            key: ValueKey('attendance-loading'),
            children: [
              Skeleton(height: 96, radius: AssistjeTokens.radius2xl),
              SizedBox(height: 12),
              SkeletonList(count: 6),
            ],
          ),
        ),
      ];
    }

    // 18 van de kant, zoals de borden en het wedstrijddetail.
    const side = 18.0;
    // Titel in de topbar; de naam van het event blijft als ondertitel boven
    // de inhoud staan.
    return ShellBar(
      title: l10n.screenEventAttendance,
      // Zelfde key als de placeholder: de shell-tests lezen de schermtitel
      // via `placeholder-title`.
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        key: const ValueKey('attendance-screen'),
        body: AppRefresh(
          onRefresh: () => _refresh(teamId),
          padding: EdgeInsets.fromLTRB(
            side,
            ShellInsets.top(context),
            side,
            ShellInsets.bottom(context),
          ),
          slivers: [
            if (attendance != null)
              SliverToBoxAdapter(child: _header(teamId, attendance, sport)),
            ...content,
          ],
        ),
      ),
    );
  }

  Widget _errorState(int teamId, Object? error) {
    final l10n = _l10n;
    return switch (error) {
      ForbiddenException() => EmptyState(
        presenter: Presenter.daanTrainer,
        key: const ValueKey('attendance-forbidden'),
        icon: PhosphorIconsDuotone.lockSimple,
        title: l10n.attendanceForbiddenTitle,
        description: l10n.attendanceForbidden,
      ),
      NotFoundException() => EmptyState(
        presenter: Presenter.daanTrainer,
        key: const ValueKey('attendance-not-found'),
        icon: PhosphorIconsDuotone.calendarX,
        title: l10n.attendanceNotFoundTitle,
        description: l10n.attendanceNotFound,
      ),
      _ => EmptyState(
        presenter: Presenter.daanTrainer,
        key: const ValueKey('attendance-error'),
        icon: PhosphorIconsDuotone.warningCircle,
        title: l10n.attendanceLoadError,
        description: attendanceErrorText(l10n, error),
        action: PrimaryButton(
          key: const ValueKey('attendance-retry'),
          label: l10n.retry,
          onPressed: () => _refresh(teamId),
        ),
      ),
    };
  }

  bool _editable(EventAttendance attendance) =>
      attendance.event.canEdit && !attendance.event.isCancelled;

  /// De naam van het event met de plusknop "Gast toevoegen" ernaast, zoals in
  /// de paginakop op het web (`Attendance.tsx`).
  Widget _header(int teamId, EventAttendance attendance, SportInfo sport) {
    final title = matchLabel(attendance.event.title);
    final editable = _editable(attendance);
    if (title.isEmpty && !editable) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: EventCaption(
              title,
              key: const ValueKey('attendance-event-title'),
              maxLines: 2,
            ),
          ),
          if (editable)
            StickerAddButton(
              key: const ValueKey('attendance-add-guest'),
              label: _l10n.attendanceAddGuest,
              onTap: () => _addGuest(teamId, sport.positions),
            ),
        ],
      ),
    );
  }

  /// De opkomst en daaronder één lijst met iedereen in de volgorde van de
  /// server, elk met de antwoordknoppen eronder.
  ///
  /// Afgelast of op slot zegt Daan (stickervel, regel 6; nooit rood); de
  /// opkomst ligt plat in de soortkleuren; iedereen in één platte kaart,
  /// gescheiden door stippellijnen, jouw eigen rij als zon-gele sticker.
  List<Widget> _list(int teamId, EventAttendance attendance, SportInfo sport) {
    final l10n = _l10n;
    final t = AssistjeTokens.of(context);

    final editable = _editable(attendance);
    final options = [
      for (final s in attendance.event.settableStatuses)
        if (s != AttendanceStatus.pending) s,
    ];
    final rows = attendance.rows;
    final open = _fillingIn ?? attendance.openPlayers.length;
    final meId = ref.watch(meProvider).value?.user.id;
    bool own(int i) => meId != null && rows[i].userId == meId;

    Widget tile(int i) => AttendanceAnswerTile(
      row: rows[i],
      positionLabel: rows[i].isStaff
          ? rows[i].position
          : sport.positionLabel(rows[i].position) ?? '',
      options: options,
      own: own(i),
      onAnswer: editable && rows[i].isEditable
          ? (status) => _answer(teamId, rows[i], status)
          : null,
      onRemove: editable && rows[i].isGuest && rows[i].playerId != null
          ? () => _removeGuest(teamId, rows[i])
          : null,
    );

    final children = <Widget>[
      if (!editable)
        DaanBubble(
          presenter: Presenter.daanTrainer,
          key: const ValueKey('attendance-locked'),
          text: attendance.event.isCancelled
              ? l10n.attendanceCancelledNotice
              : l10n.attendanceLockedNotice,
        ),
      EventResponsesCard(
        // De opkomst informeert (plat) in de soortkleuren.
        kindColors: true,
        counts: attendance.counts,
        playerCounts: attendance.playerCounts,
        guestsPresent: attendance.guestsPresent,
        staffPresent: attendance.staffPresent,
        staffCounts: attendance.staffCounts,
      ),
      // One by one is fine for a single answer; a new team has nobody with an
      // account yet, and then it is the whole list.
      if (editable && open > 1)
        SecondaryButton(
          key: const ValueKey('attendance-all-present'),
          label: l10n.attendanceAllPresent(open),
          expand: true,
          loading: _fillingIn != null,
          onPressed: _fillingIn != null
              ? null
              : () => _allPresent(teamId, open),
        ),
      // Daan zegt dat de lijst leeg is, tenzij hij al over het slot praat
      // (hooguit één Daan per scherm).
      if (rows.isEmpty && editable)
        DaanBubble(
          presenter: Presenter.daanTrainer,
          key: const ValueKey('attendance-empty'),
          text: l10n.attendanceNoRows,
        )
      else if (rows.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            l10n.attendanceNoRows,
            key: const ValueKey('attendance-empty'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: t.muted),
          ),
        )
      else
        AppCard(
          key: const ValueKey('attendance-list'),
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0 && !own(i) && !own(i - 1)) const StickerDivider(),
                tile(i),
              ],
            ],
          ),
        ),
    ];

    return [
      SliverList.separated(
        itemCount: children.length,
        itemBuilder: (context, index) => children[index],
        separatorBuilder: (context, index) => const SizedBox(height: 14),
      ),
    ];
  }
}
