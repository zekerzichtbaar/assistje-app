import 'package:flutter/material.dart';

import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// De eenmalige Daan-tip boven de eerste activiteit waarop een nieuwe speler
/// nog niet reageerde (zie `RsvpTipStore`): Daan legt uit hoe je je aan- of
/// afmeldt. Een tik op de tip of op "Begrepen" sluit hem ([onDismiss]).
class AgendaRsvpTip extends StatelessWidget {
  const AgendaRsvpTip({
    required this.teamName,
    required this.onDismiss,
    super.key,
  });

  final String teamName;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 10),
      child: DaanTip(
        title: l10n.agendaRsvpTipTitle(teamName),
        text: l10n.agendaRsvpTipBody,
        dismissLabel: l10n.agendaRsvpTipDismiss,
        onDismiss: onDismiss,
        bubbleKey: const ValueKey('agenda-rsvp-tip-daan'),
        dismissKey: const ValueKey('agenda-rsvp-tip-dismiss'),
      ),
    );
  }
}
