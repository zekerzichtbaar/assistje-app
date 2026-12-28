import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/generated/app_localizations.dart';
import '../session/session_providers.dart';
import '../widgets/widgets.dart';
import 'team_switcher.dart';

/// De teams uit `/me` in een sheet, om van team te wisselen: dezelfde wissel
/// als [TeamSwitcher] in Meer, maar geopend vanaf de teamknop linksboven.
/// [onSwitched] volgt na een wissel naar een ánder team.
Future<void> showTeamSheet(
  BuildContext context, {
  required VoidCallback onSwitched,
}) async {
  final l10n = AppLocalizations.of(context);
  final picked = await showAppSheet<int>(
    context: context,
    title: l10n.homeSwitchTeam,
    scrollable: true,
    builder: (_) => const TeamSheet(),
  );
  if (picked == null || !context.mounted) return;
  final container = ProviderScope.containerOf(context, listen: false);
  if (picked == container.read(currentMembershipProvider)?.team.id) return;
  await container.read(currentTeamIdProvider.notifier).select(picked);
  onSwitched();
}

/// De inhoud van [showTeamSheet]: elk team een regel, het huidige gekozen.
/// Een tik sluit de sheet met het id van het team.
class TeamSheet extends ConsumerWidget {
  const TeamSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final current = ref.watch(currentMembershipProvider);
    final teams = ref.watch(meProvider).value?.teams ?? const [];

    return Column(
      key: const ValueKey('team-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OptionCard(
          options: [
            for (final membership in teams)
              OptionRow(
                key: ValueKey('team-sheet-${membership.team.id}'),
                label: membership.team.name,
                // Een ouder kan in elk team een kind hebben.
                subtitle: [
                  roleLabel(l10n, membership.role),
                  ?membership.playerName,
                ].join(' · '),
                selected: membership.team.id == current?.team.id,
                onTap: () {
                  unawaited(Haptics.selection());
                  Navigator.of(context).pop(membership.team.id);
                },
              ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
