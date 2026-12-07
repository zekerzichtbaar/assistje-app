import 'dart:async';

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
import '../../agenda/data/models/agenda_models.dart';
import '../../agenda/presentation/widgets/agenda_add_event_button.dart';
import '../../event/application/event_detail_controller.dart';
import '../../event/presentation/widgets/event_responses_card.dart';
import '../../event/presentation/widgets/event_section_card.dart';
import '../../team/application/sport_info.dart';
import '../application/attendance_controller.dart';
import '../data/models/attendance_models.dart';
import 'widgets/attendance_row_tile.dart';
import 'widgets/attendance_status_sheet.dart';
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
  /// Nieuwe stijl: welke antwoordknop net gekozen is (plof, streepjes).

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

  Future<void> _openRow(
    int teamId,
    EventAttendance attendance,
    AttendanceRow row,
  ) async {
    unawaited(Haptics.light());
    final status = await showAttendanceStatusSheet(
      context,
      row: row,
      options: attendance.event.settableStatuses,
    );
    if (status == null || !mounted || status == row.status) return;
    final l10n = _l10n;
    final error = await _controller(teamId).setStatus(row, status);
    if (!mounted) return;
    if (error != null) {
      showAttendanceError(context, l10n.attendanceSaveFailed, error);
    } else {
      unawaited(Haptics.success());
    }
  }

  /// Nieuwe stijl: één tik op een antwoordknop zet het antwoord meteen
  /// (optimistisch), zoals op het web; bij een fout gaat hij terug.
  Future<void> _answer(
    int teamId,
    AttendanceRow row,
    AttendanceStatus status,
  ) async {
    unawaited(Haptics.light());
    if (row.status == status) return;
    final l10n = _l10n;
    final error = await _controller(teamId).setStatus(row, status);
    if (error != null && mounted) {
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
    final t = AssistjeTokens.of(context);
    final async = ref.watch(attendanceControllerProvider(_key(teamId)));
    final attendance = async.value;
    final sport = SportInfo.of(membership);
    final next = AssistjeDesign.isNextOf(context);

    final List<Widget> content;
    if (attendance != null) {
      content = [
        SliverReveal(
          sliver: SliverMainAxisGroup(
            slivers: next
                ? _nextContent(teamId, attendance, sport)
                : _content(teamId, attendance, sport),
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

    // Titel in de topbar; de naam van het event blijft als ondertitel boven
    // de inhoud staan.
    return ShellBar(
      title: l10n.screenEventAttendance,
      // Zelfde key als de placeholder: de shell-tests lezen de schermtitel
      // via `placeholder-title`.
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        key: const ValueKey('attendance-screen'),
        backgroundColor: t.sunken,
        body: AppRefresh(
          onRefresh: () => _refresh(teamId),
          padding: EdgeInsets.fromLTRB(
            12,
            ShellInsets.top(context),
            12,
            ShellInsets.bottom(context),
          ),
          slivers: [
            if (next && attendance != null)
              SliverToBoxAdapter(child: _nextHeader(teamId, attendance, sport))
            else if (attendance != null && attendance.event.title.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                  child: Text(
                    attendance.event.title,
                    key: const ValueKey('attendance-event-title'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, color: t.muted),
                  ),
                ),
              ),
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
        key: const ValueKey('attendance-forbidden'),
        icon: PhosphorIconsDuotone.lockSimple,
        title: l10n.attendanceForbiddenTitle,
        description: l10n.attendanceForbidden,
      ),
      NotFoundException() => EmptyState(
        key: const ValueKey('attendance-not-found'),
        icon: PhosphorIconsDuotone.calendarX,
        title: l10n.attendanceNotFoundTitle,
        description: l10n.attendanceNotFound,
      ),
      _ => EmptyState(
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

  List<Widget> _content(
    int teamId,
    EventAttendance attendance,
    SportInfo sport,
  ) {
    final l10n = _l10n;
    final t = AssistjeTokens.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final next = AssistjeDesign.isNextOf(context);
    final editable = attendance.event.canEdit && !attendance.event.isCancelled;

    Widget tile(AttendanceRow row) => AttendanceRowTile(
      row: row,
      positionLabel: row.isStaff
          ? row.position
          : sport.positionLabel(row.position) ?? '',
      onTap: editable && row.isEditable
          ? () => _openRow(teamId, attendance, row)
          : null,
      onRemove: editable && row.isGuest && row.playerId != null
          ? () => _removeGuest(teamId, row)
          : null,
    );

    Widget rows(List<AttendanceRow> list) => Column(
      children: [
        for (var i = 0; i < list.length; i++) ...[
          if (i > 0) Divider(height: 1, color: t.lineSoft),
          tile(list[i]),
        ],
      ],
    );

    final players = attendance.players;
    final staff = attendance.staff;
    final guests = attendance.guests;

    final children = <Widget>[
      if (!editable)
        Container(
          key: const ValueKey('attendance-locked'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: dark
                ? StatusColors.red500.withValues(alpha: 0.1)
                : StatusColors.red50,
            borderRadius: BorderRadius.circular(AssistjeTokens.radius2xl),
          ),
          child: Text(
            attendance.event.isCancelled
                ? l10n.attendanceCancelledNotice
                : l10n.attendanceLockedNotice,
            style: TextStyle(
              fontSize: 14,
              color: dark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
            ),
          ),
        ),
      EventResponsesCard(
        counts: attendance.counts,
        playerCounts: attendance.playerCounts,
        guestsPresent: attendance.guestsPresent,
        staffPresent: attendance.staffPresent,
      ),
      if (editable && attendance.rows.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            l10n.attendanceTapHint,
            style: TextStyle(fontSize: 13, color: t.muted),
          ),
        ),
      for (final status in EventResponsesCard.order)
        if (players.where((r) => r.status == status).toList() case final group
            when group.isNotEmpty)
          EventSectionCard(
            key: ValueKey('attendance-group-${status.name}'),
            title: eventStatusLabel(l10n, status),
            count: next ? group.length : null,
            trailing: next
                ? null
                : CountPill(
                    label: '${group.length}',
                    background: eventStatusStyle(
                      context,
                      status,
                    ).softBackground,
                    foreground: eventStatusStyle(
                      context,
                      status,
                    ).softForeground,
                  ),
            child: rows(group),
          ),
      if (staff.isNotEmpty)
        EventSectionCard(
          key: const ValueKey('attendance-group-staff'),
          title: l10n.attendanceStaff,
          trailing: next
              ? MutedCount(
                  '${staff.where((r) => r.status == AttendanceStatus.present).length}/${staff.length}',
                )
              : CountPill(
                  label:
                      '${staff.where((r) => r.status == AttendanceStatus.present).length}/${staff.length}',
                  background: dark
                      ? const Color(0x336366F1)
                      : const Color(0xFFE0E7FF),
                  foreground: dark
                      ? const Color(0xFFA5B4FC)
                      : const Color(0xFF4338CA),
                ),
          child: rows(staff),
        ),
      if (editable || guests.isNotEmpty)
        EventSectionCard(
          key: const ValueKey('attendance-group-guests'),
          title: l10n.attendanceGuests,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (next)
                MutedCount('${attendance.guestsPresent}/${guests.length}')
              else
                CountPill(
                  label: '${attendance.guestsPresent}/${guests.length}',
                  background: dark
                      ? const Color(0x33F59E0B)
                      : StatusColors.amber100,
                  foreground: dark
                      ? StatusColors.amber300
                      : StatusColors.amber800,
                ),
              if (editable) ...[
                const SizedBox(width: 8),
                _AddGuestButton(
                  label: l10n.attendanceAddGuest,
                  onTap: () => _addGuest(teamId, sport.positions),
                ),
              ],
            ],
          ),
          child: guests.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    l10n.attendanceNoGuests,
                    key: const ValueKey('attendance-no-guests'),
                    style: TextStyle(fontSize: 14, color: t.muted),
                  ),
                )
              : rows(guests),
        ),
      if (attendance.rows.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            l10n.attendanceNoRows,
            key: const ValueKey('attendance-empty'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: t.muted),
          ),
        ),
    ];

    return [
      SliverList.separated(
        itemCount: children.length,
        itemBuilder: (context, index) => children[index],
        separatorBuilder: (context, index) => const SizedBox(height: 12),
      ),
    ];
  }

  bool _editable(EventAttendance attendance) =>
      attendance.event.canEdit && !attendance.event.isCancelled;

  /// Nieuwe stijl (`Attendance.tsx`): de naam van het event met de plusknop
  /// "Gast toevoegen" ernaast, zoals in de paginakop op het web.
  Widget _nextHeader(int teamId, EventAttendance attendance, SportInfo sport) {
    final t = AssistjeTokens.of(context);
    final title = attendance.event.title;
    final editable = _editable(attendance);
    if (title.isEmpty && !editable) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 0, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              key: const ValueKey('attendance-event-title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: t.ink,
              ),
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

  /// Nieuwe stijl: de opkomst en daaronder één lijst met iedereen in de
  /// volgorde van de server, elk met de antwoordknoppen eronder.
  List<Widget> _nextContent(
    int teamId,
    EventAttendance attendance,
    SportInfo sport,
  ) {
    final l10n = _l10n;
    final t = AssistjeTokens.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final editable = _editable(attendance);
    final options = [
      for (final s in attendance.event.settableStatuses)
        if (s != AttendanceStatus.pending) s,
    ];
    final rows = attendance.rows;

    final children = <Widget>[
      if (!editable)
        // Nieuwe stijl: een witte kaart met slotje en rode letters (nooit
        // een rood vlak: dat botst met rode clubs).
        AppCard(
          key: const ValueKey('attendance-locked'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(
                attendance.event.isCancelled
                    ? PhosphorIconsBold.prohibit
                    : PhosphorIconsBold.lock,
                size: 18,
                color: dark
                    ? AssistjeDesign.dangerTextDark
                    : AssistjeDesign.dangerText,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  attendance.event.isCancelled
                      ? l10n.attendanceCancelledNotice
                      : l10n.attendanceLockedNotice,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: dark
                        ? AssistjeDesign.dangerTextDark
                        : AssistjeDesign.dangerText,
                  ),
                ),
              ),
            ],
          ),
        ),
      EventResponsesCard(
        counts: attendance.counts,
        playerCounts: attendance.playerCounts,
        guestsPresent: attendance.guestsPresent,
        staffPresent: attendance.staffPresent,
      ),
      if (rows.isEmpty)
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
        // Iedereen een eigen kaart, zoals de agenda.
        Column(
          key: const ValueKey('attendance-list'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              AttendanceAnswerTile(
                row: rows[i],
                positionLabel: rows[i].isStaff
                    ? rows[i].position
                    : sport.positionLabel(rows[i].position) ?? '',
                options: options,
                onAnswer: editable && rows[i].isEditable
                    ? (status) => _answer(teamId, rows[i], status)
                    : null,
                onRemove:
                    editable && rows[i].isGuest && rows[i].playerId != null
                    ? () => _removeGuest(teamId, rows[i])
                    : null,
              ),
            ],
          ],
        ),
    ];

    return [
      SliverList.separated(
        itemCount: children.length,
        itemBuilder: (context, index) => children[index],
        separatorBuilder: (context, index) => const SizedBox(height: 12),
      ),
    ];
  }
}

class _AddGuestButton extends StatelessWidget {
  const _AddGuestButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return Semantics(
      button: true,
      // Compacte pil, maar een tikvlak van minstens 44×44 pt.
      child: GestureDetector(
        key: const ValueKey('attendance-add-guest'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: t.primary,
                shape: const StadiumBorder(),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PhosphorIcon(
                      PhosphorIconsBold.plus,
                      size: 12,
                      color: t.primaryContrast,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: t.primaryContrast,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
