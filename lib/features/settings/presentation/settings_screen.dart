import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import 'settings_view.dart';

/// Instellingen (trainer-menu): de lijst van onderdelen, of met [tab]
/// (`/settings?tab=rsvp`) één onderdeel van het actieve team.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.tab});

  /// De naam uit `?tab=`; onbekend of leeg = de lijst.
  final String? tab;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final section = SettingsTab.tryParse(tab);
    return SettingsView(
      title: section == null
          ? l10n.navSettings
          : settingsTabLabel(l10n, section),
      tab: section,
    );
  }
}
