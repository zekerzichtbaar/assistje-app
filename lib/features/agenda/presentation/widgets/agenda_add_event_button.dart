import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// "+ Nieuw" naast de agendatitel (trainer): opent het event-formulier.
class AgendaAddEventButton extends StatelessWidget {
  const AgendaAddEventButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return StickerAddButton(
      key: const ValueKey('agenda-new-event'),
      label: l10n.scheduleAddEventLabel,
      onTap: () => unawaited(context.push(AppRoutes.schedule)),
    );
  }
}
