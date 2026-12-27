import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/auth/logout_flow.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/widgets/app_spinner.dart';
import '../../../core/widgets/retry_while_shown.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'widgets/door_board.dart';

/// Opstartscherm: laden, of een fout bij `/me` met "Opnieuw proberen". Op
/// dezelfde grond als het inloggen (bord Inloggen).
///
/// Without a connection it tries again by itself ([RetryWhileShown]). Coming
/// back to the app does the same after any error (`meResumeSyncProvider`).
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final me = ref.watch(meProvider);
    final offline = me.error is NetworkException;

    if (me.hasError && !me.isLoading) {
      final board = DoorBoardScaffold(
        hero: const DoorBoardHero(),
        card: DoorBoardCard(
          children: [
            DoorBoardHeading(title: l10n.splashLoadError),
            // Daan zegt wat er mis is (regel 6).
            DoorBoardNote(
              key: const Key('splash-error'),
              text: offline ? l10n.errorNetwork : l10n.errorGeneric,
            ),
            DoorBoardButton(
              key: const Key('splash-retry'),
              label: l10n.retry,
              icon: PhosphorIconsBold.arrowClockwise,
              onPressed: () => ref.invalidate(meProvider),
            ),
            // Logging out does not bring the connection back, and whoever has
            // no e-mail address would lose the account.
            if (!offline)
              DoorBoardLink(
                key: const Key('splash-logout'),
                label: l10n.logout,
                onPressed: () => logoutOrAskEmail(context, ref),
              ),
          ],
        ),
      );
      if (!offline) return board;
      return RetryWhileShown(
        onRetry: ref.read(meProvider.notifier).refreshQuietly,
        child: board,
      );
    }

    return const DoorBoardGround(
      child: Center(child: AppSpinner(size: 32, color: AssistjeDesign.ink)),
    );
  }
}
