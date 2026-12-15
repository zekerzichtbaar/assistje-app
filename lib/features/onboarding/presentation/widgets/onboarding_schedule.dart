import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/session/models/team_membership.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../agenda/presentation/widgets/agenda_schedule_import.dart';
import '../../../schedule/application/schedule_import_controller.dart';
import '../../data/models/onboarding_models.dart';
import 'onboarding_ui.dart';

/// Stap 2 van "Aan de slag" (de `schedule`-stap): het programma koppelen
/// (de sheet "Wedstrijdprogramma": ophalen bij de bond, de agendalink, zelf
/// inplannen of een bestand) of, als dat kan, het ons laten invoeren ("Doe
/// dat voor mij"). Dit deed vroeger de programmastap van de aanmelding.
///
/// Na afloop haalt [onChanged] de checklist opnieuw op, zodat de stap
/// meteen op gedaan of aangevraagd staat.
class OnboardingSchedule extends ConsumerStatefulWidget {
  const OnboardingSchedule({
    super.key,
    required this.membership,
    required this.request,
    required this.onChanged,
  });

  final TeamMembership membership;

  /// Kan de trainer het programma laten invoeren?
  final ScheduleRequestState request;

  final Future<void> Function() onChanged;

  @override
  ConsumerState<OnboardingSchedule> createState() => _OnboardingScheduleState();
}

class _OnboardingScheduleState extends ConsumerState<OnboardingSchedule> {
  bool _requesting = false;

  Future<void> _link() async {
    unawaited(Haptics.light());
    await openScheduleImport(context, widget.membership);
    if (mounted) await widget.onChanged();
  }

  Future<void> _request() async {
    if (_requesting) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _requesting = true);
    final outcome = await ref
        .read(scheduleImportControllerProvider)
        .request(widget.membership.team.id);
    if (!mounted) return;
    setState(() => _requesting = false);
    switch (outcome) {
      case ScheduleImportDone(:final message):
        unawaited(Haptics.success());
        if (message.isNotEmpty) {
          showAppToast(context, title: message, closeLabel: l10n.close);
        }
        await widget.onChanged();
      case ScheduleImportFailed(:final error):
        // Daan zegt in de toast wat er is (de servertekst, of verbinding).
        showOnboardingError(context, l10n.pmActionFailed, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      key: const ValueKey('onboarding-schedule-actions'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: PrimaryButton(
            key: const ValueKey('onboarding-schedule-link'),
            label: l10n.onboardingScheduleLink,
            expand: true,
            icon: const PhosphorIcon(PhosphorIconsBold.linkSimple, size: 18),
            onPressed: _link,
          ),
        ),
        if (widget.request == ScheduleRequestState.available) ...[
          const SizedBox(height: 10),
          SecondaryButton(
            key: const ValueKey('onboarding-schedule-request'),
            label: _requesting
                ? l10n.scheduleImportBusy
                : l10n.onboardingScheduleRequest,
            expand: true,
            loading: _requesting,
            onPressed: _requesting ? null : _request,
          ),
        ],
      ],
    );
  }
}
