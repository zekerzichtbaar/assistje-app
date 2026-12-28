import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/shell/shell_bar.dart';
import '../../../core/shell/shell_insets.dart';
import '../../../core/widgets/close_keyboard.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../settings/presentation/widgets/settings_ui.dart';
import '../application/schedule_controller.dart';
import '../data/models/schedule_models.dart';
import 'widgets/schedule_event_form.dart';
import 'widgets/schedule_fields.dart';

/// Het event-formulier van de trainer op `/schedule` (nieuw) en
/// `/schedule?event=<id>` (bewerken). De router geeft alleen het pad; het
/// event-id komt uit de query van de huidige route.
class ScheduleScreen extends StatelessWidget {
  const ScheduleScreen({super.key, this.eventId});

  /// Het te bewerken event. `null` = uit de query (`?event=`) lezen.
  final int? eventId;

  /// `?event=12` → 12; anders `null` (nieuw event).
  static int? eventIdFrom(Uri uri) {
    final raw = uri.queryParameters['event'];
    final id = raw == null ? null : int.tryParse(raw);
    return id != null && id > 0 ? id : null;
  }

  @override
  Widget build(BuildContext context) {
    var id = eventId;
    ScheduleType? type;
    if (id == null && GoRouter.maybeOf(context) != null) {
      final uri = GoRouterState.of(context).uri;
      id = eventIdFrom(uri);
      type = ScheduleType.tryParse(uri.queryParameters['type']);
    }
    return _ScheduleBody(
      key: ValueKey('schedule-$id'),
      eventId: id,
      type: type,
    );
  }
}

class _ScheduleBody extends ConsumerWidget {
  const _ScheduleBody({super.key, required this.eventId, this.type});

  final int? eventId;

  /// The type a new event starts with; `null` = the team's default.
  final ScheduleType? type;

  void _saved(
    BuildContext context,
    ScheduleWriteResult result,
    ScheduleOptions options, {
    required bool isEdit,
  }) {
    final l10n = AppLocalizations.of(context);
    final String message;
    if (isEdit) {
      message = result.followingUpdated > 0
          ? l10n.scheduleSavedFollowing(result.followingUpdated)
          : l10n.scheduleSaved;
    } else {
      message = result.seriesCount > 1
          ? l10n.scheduleSeriesCreated(result.seriesCount)
          : l10n.scheduleCreated(_typeLabel(options, result.schedule));
    }
    showScheduleSuccess(context, message);
    if (context.canPop()) {
      context.pop(result.event.id);
    } else {
      context.go(AppRoutes.event(result.event.id));
    }
  }

  /// "Training", "Wedstrijd" or "Activiteit".
  static String _typeLabel(ScheduleOptions options, ScheduleEvent? event) =>
      options.typeLabel(event?.scheduleType ?? ScheduleType.activity);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membership = ref.watch(currentMembershipProvider);
    if (membership == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final ScheduleFormKey key = (teamId: membership.team.id, eventId: eventId);
    final async = ref.watch(scheduleFormControllerProvider(key));
    final data = async.value;
    final isEdit = eventId != null;

    final Widget body;
    if (data != null) {
      body = Reveal(
        child: ScheduleEventForm(
          key: ValueKey('schedule-form-${data.event?.id}'),
          data: data,
          type: type,
          finesEnabled: membership.hasFeature('fines'),
          onSubmit: (draft) => ref
              .read(scheduleFormControllerProvider(key).notifier)
              .save(draft),
          onSaved: (result) =>
              _saved(context, result, data.options, isEdit: data.isEdit),
        ),
      );
    } else if (async.hasError) {
      final error = async.error;
      // Weg uit de agenda (404): dat zegt de titel, zonder "Opnieuw
      // proberen" (nog eens laden helpt niet). Bij een echte fout wel.
      body = error is NotFoundException
          ? EmptyState(
              presenter: Presenter.daanTrainer,
              key: const ValueKey('schedule-error'),
              icon: PhosphorIconsDuotone.calendarX,
              title: l10n.scheduleEventGoneTitle,
              description: l10n.scheduleEventNotFound,
            )
          : EmptyState(
              presenter: Presenter.daanTrainer,
              key: const ValueKey('schedule-error'),
              icon: PhosphorIconsDuotone.warningCircle,
              title: l10n.scheduleLoadError,
              description: scheduleErrorText(l10n, error),
              action: PrimaryButton(
                key: const ValueKey('schedule-retry'),
                label: l10n.retry,
                onPressed: () => ref
                    .read(scheduleFormControllerProvider(key).notifier)
                    .retry(),
              ),
            );
    } else {
      body = const SkeletonList(key: ValueKey('schedule-loading'), count: 4);
    }

    // 18 van de kant, zoals de borden.
    final side = settingsSide(context);

    // Titel in de topbar; zelfde key als de placeholder (de shell-tests
    // lezen hem).
    return ShellBar(
      title: !isEdit
          ? l10n.scheduleNewTitle
          : data == null
          ? null
          : l10n.scheduleEditTitle(_typeLabel(data.options, data.event)),
      titleKey: const Key('placeholder-title'),
      child: Scaffold(
        key: const ValueKey('schedule-screen'),
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          // Alleen het toetsenbord wegtikken; geen knop voor VoiceOver.
          excludeFromSemantics: true,
          onTap: closeKeyboard,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              side,
              ShellInsets.top(context),
              side,
              ShellInsets.bottom(context),
            ),
            children: [body],
          ),
        ),
      ),
    );
  }
}
