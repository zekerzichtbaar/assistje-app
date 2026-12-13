import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/auth/auth_controller.dart';
import '../../../core/router/app_routes.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/widgets/door_board.dart';

/// Ingelogd, maar geen lid van een team: uitloggen, of zelf een team
/// aanmelden ([AppRoutes.signup]). Op de deur van het bord Inloggen
/// (`door_board.dart`), ook in het donkere thema.
class NoTeamScreen extends ConsumerWidget {
  const NoTeamScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return DoorBoardScaffold(
      key: const Key('no-team-screen'),
      hero: DoorBoardHero(tagline: l10n.loginTagline),
      card: DoorBoardCard(
        children: [
          DoorBoardHeading(title: l10n.noTeamTitle, text: l10n.noTeamBody),
          DoorBoardButton(
            key: const Key('no-team-logout'),
            label: l10n.logout,
            icon: PhosphorIconsBold.signOut,
            onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          ),
          DoorBoardLink(
            key: const Key('no-team-signup'),
            label: l10n.signupEntryNoTeam,
            onPressed: () => context.go(AppRoutes.signup),
          ),
        ],
      ),
    );
  }
}
