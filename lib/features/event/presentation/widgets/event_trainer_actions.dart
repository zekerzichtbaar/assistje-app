import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/shell/shell_bar.dart';
import '../../../../core/shell/shell_insets.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../schedule/application/schedule_controller.dart';
import '../../../schedule/presentation/widgets/schedule_fields.dart';
import '../../../settings/presentation/widgets/settings_ui.dart';
import '../../application/event_detail_controller.dart';
import '../../data/models/event_detail_models.dart';

/// Het pad naar het formulier om [eventId] te bewerken.
String scheduleEditPath(int eventId) => '${AppRoutes.schedule}?event=$eventId';

/// De beheerknoppen van de trainer (kop van `EventDetail.tsx`): bewerken,
/// afgelasten of "gaat toch door" (alleen als het event niet van de bond
/// komt) en verwijderen, met bevestiging bij afgelasten en verwijderen.
///
/// Ze staan in de topbar onder de ⋯-knop: dit is de [ShellBar] van het
/// scherm, met [title] erin. Het scherm gebruikt dit alleen voor een trainer
/// van een niet-demoteam, en anders een kale [ShellBar].
class EventTrainerActions extends ConsumerStatefulWidget {
  const EventTrainerActions({
    super.key,
    required this.eventKey,
    required this.event,
    required this.title,
    this.titleKey,
    required this.child,
  });

  final EventKey eventKey;
  final EventDetail event;
  final String title;
  final Key? titleKey;
  final Widget child;

  @override
  ConsumerState<EventTrainerActions> createState() =>
      _EventTrainerActionsState();
}

class _EventTrainerActionsState extends ConsumerState<EventTrainerActions> {
  bool _busy = false;

  int get _teamId => widget.eventKey.teamId;
  int get _eventId => widget.eventKey.eventId;

  void _edit() {
    unawaited(Haptics.light());
    unawaited(context.push(scheduleEditPath(_eventId)));
  }

  Future<void> _toggleCancel() async {
    final l10n = AppLocalizations.of(context);
    final cancelled = widget.event.isCancelled;
    final lapsing =
        ref
            .read(scheduleEventProvider(widget.eventKey))
            .value
            ?.finesLapsingOnCancel ??
        0;
    final ok = await confirmSchedule(
      context,
      title: cancelled
          ? l10n.scheduleUncancelConfirmTitle
          : l10n.scheduleCancelConfirmTitle,
      message: cancelled
          ? l10n.scheduleUncancelConfirmBody
          : [
              l10n.scheduleCancelConfirmBody,
              if (lapsing > 0) l10n.scheduleCancelConfirmFines(lapsing),
            ].join(' '),
      confirmLabel: cancelled
          ? l10n.scheduleUncancelConfirm
          : l10n.scheduleActionCancel,
      destructive: !cancelled,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final writer = ref.read(scheduleWriterProvider);
    final outcome = cancelled
        ? await writer.uncancel(_teamId, _eventId)
        : await writer.cancel(_teamId, _eventId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (outcome.result != null) {
      showScheduleSuccess(
        context,
        cancelled ? l10n.scheduleUncancelled : l10n.scheduleCancelled,
      );
    } else {
      showScheduleError(
        context,
        cancelled ? l10n.scheduleUncancelFailed : l10n.scheduleCancelFailed,
        outcome.error,
      );
    }
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final event = widget.event;
    // Nobody is told about something already played or already cancelled.
    final message = [
      l10n.scheduleDeleteConfirmBody,
      if (!event.isCancelled && event.startsAt.isAfter(DateTime.now()))
        l10n.scheduleDeleteNotifies,
    ].join(' ');
    final series =
        ref
            .read(scheduleEventProvider(widget.eventKey))
            .value
            ?.followingCount ??
        0;
    final bool following;
    if (series > 0) {
      final choice = await _askSeries(message, series);
      if (choice == null) return;
      following = choice;
    } else {
      final ok = await confirmSchedule(
        context,
        title: l10n.scheduleDeleteConfirmTitle,
        message: message,
        confirmLabel: l10n.scheduleActionDelete,
        destructive: true,
      );
      if (!ok) return;
      following = false;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    final error = await ref
        .read(scheduleWriterProvider)
        .delete(_teamId, _eventId, following: following);
    if (!mounted) return;
    if (error != null) {
      setState(() => _busy = false);
      showScheduleError(context, l10n.scheduleDeleteFailed, error);
      return;
    }
    // Stays busy until the agenda is there.
    showScheduleSuccess(
      context,
      following
          ? l10n.scheduleDeletedFollowing(series + 1)
          : l10n.scheduleDeleted,
    );
    context.go(AppRoutes.agenda);
  }

  /// Only this training (`false`), the later ones too (`true`), or neither.
  Future<bool?> _askSeries(String message, int count) {
    final l10n = AppLocalizations.of(context);
    final starts = widget.event.startsAt.toLocal();
    return showAppSheet<bool>(
      context: context,
      title: l10n.scheduleDeleteConfirmTitle,
      scrollable: true,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsHint(
            '${l10n.scheduleDeleteFollowingBody(count, l10n.scheduleSlot(DateFormat('EEEE', 'nl').format(starts), DateFormat('HH:mm', 'nl').format(starts)))}'
            ' $message',
          ),
          const SizedBox(height: 20),
          DangerButton(
            key: const ValueKey('schedule-delete-this'),
            label: l10n.scheduleDeleteOnlyThis,
            expand: true,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          const SizedBox(height: 10),
          DangerButton(
            key: const ValueKey('schedule-delete-following'),
            label: l10n.scheduleDeleteFollowing(count),
            expand: true,
            onPressed: () => Navigator.of(context).pop(true),
          ),
          const SizedBox(height: 10),
          SecondaryButton(
            label: l10n.scheduleConfirmBack,
            expand: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cancelled = widget.event.isCancelled;
    // Of het event met de hand afgelast mag worden staat niet in het
    // event-detail-model; tot het bekend is blijft de knop weg.
    final canCancel =
        ref.watch(scheduleEventProvider(widget.eventKey)).value?.canCancel ??
        false;
    final enabled = !_busy;

    return ShellBar(
      title: widget.title,
      titleKey: widget.titleKey,
      actions: [
        ShellAction(
          key: const ValueKey('event-trainer-edit'),
          label: l10n.scheduleActionEdit,
          icon: PhosphorIconsDuotone.notePencil,
          onTap: enabled ? _edit : null,
        ),
        if (canCancel)
          ShellAction(
            key: ValueKey(
              cancelled ? 'event-trainer-uncancel' : 'event-trainer-cancel',
            ),
            label: cancelled
                ? l10n.scheduleActionUncancel
                : l10n.scheduleActionCancel,
            icon: cancelled
                ? PhosphorIconsBold.arrowCounterClockwise
                : PhosphorIconsDuotone.calendarX,
            onTap: enabled ? _toggleCancel : null,
          ),
        ShellAction(
          key: const ValueKey('event-trainer-delete'),
          label: l10n.scheduleActionDelete,
          icon: PhosphorIconsDuotone.trash,
          destructive: true,
          onTap: enabled ? _delete : null,
        ),
      ],
      // The sheet is closed while the server works: show that it does.
      child: Stack(
        children: [
          widget.child,
          Positioned(
            top: ShellInsets.top(context) - 8,
            left: 18,
            right: 18,
            child: LateProgress(active: _busy),
          ),
        ],
      ),
    );
  }
}
