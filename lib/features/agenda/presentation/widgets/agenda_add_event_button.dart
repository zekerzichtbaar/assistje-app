import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/models/team_membership.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import 'agenda_schedule_import.dart';

/// Wat de trainer onder de plus kiest.
enum AgendaAddChoice { plan, import }

/// De groene plus naast de agendatitel (trainer): een keuze tussen zelf iets
/// inplannen (het event-formulier) en het wedstrijdprogramma ophalen (de
/// import-sheet). Zo staat er naast de titel één knop voor "iets erbij".
class AgendaAddEventButton extends StatelessWidget {
  const AgendaAddEventButton({super.key, required this.membership});

  final TeamMembership membership;

  Future<void> _open(BuildContext context) async {
    final router = GoRouter.of(context);
    final choice = await showAgendaAddSheet(context);
    if (!context.mounted) return;
    switch (choice) {
      case AgendaAddChoice.plan:
        unawaited(router.push(AppRoutes.schedule));
      case AgendaAddChoice.import:
        unawaited(openScheduleImport(context, membership));
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return StickerAddButton(
      key: const ValueKey('agenda-new-event'),
      label: l10n.scheduleAddEventLabel,
      onTap: () => unawaited(_open(context)),
    );
  }
}

/// De sheet onder de plus: "Zelf inplannen" of "Wedstrijdprogramma ophalen".
Future<AgendaAddChoice?> showAgendaAddSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showAppSheet<AgendaAddChoice>(
    context: context,
    title: l10n.scheduleAddEventLabel,
    builder: (_) => const AgendaAddSheet(),
  );
}

/// De inhoud van [showAgendaAddSheet].
class AgendaAddSheet extends StatelessWidget {
  const AgendaAddSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void pick(AgendaAddChoice choice) {
      unawaited(Haptics.light());
      Navigator.of(context).pop(choice);
    }

    return Column(
      key: const ValueKey('agenda-add-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OptionCard(
          options: [
            OptionRow(
              key: const ValueKey('agenda-add-plan'),
              label: l10n.agendaPlanSelf,
              subtitle: l10n.agendaAddSheetPlanHint,
              selected: false,
              exclusive: false,
              onTap: () => pick(AgendaAddChoice.plan),
            ),
            OptionRow(
              key: const ValueKey('agenda-add-import'),
              label: l10n.agendaAddSheetImport,
              subtitle: l10n.agendaAddSheetImportHint,
              selected: false,
              exclusive: false,
              onTap: () => pick(AgendaAddChoice.import),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
