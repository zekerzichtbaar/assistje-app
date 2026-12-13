import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/widgets/app_spinner.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'widgets/door_board.dart';

/// Opstartscherm: laden, of een fout bij `/me` met "Opnieuw proberen". Op
/// dezelfde grond als het inloggen (bord Inloggen).
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final me = ref.watch(meProvider);

    if (me.hasError && !me.isLoading) {
      return DoorBoardScaffold(
        hero: DoorBoardHero(tagline: l10n.loginTagline),
        card: DoorBoardCard(
          children: [
            DoorBoardHeading(title: l10n.splashLoadError),
            // Daan zegt wat er mis is (regel 6).
            DoorBoardNote(
              key: const Key('splash-error'),
              text: me.error is NetworkException
                  ? l10n.errorNetwork
                  : l10n.errorGeneric,
            ),
            DoorBoardButton(
              key: const Key('splash-retry'),
              label: l10n.retry,
              icon: PhosphorIconsBold.arrowClockwise,
              onPressed: () => ref.invalidate(meProvider),
            ),
            DoorBoardLink(
              key: const Key('splash-logout'),
              label: l10n.logout,
              onPressed: () =>
                  ref.read(authControllerProvider.notifier).logout(),
            ),
          ],
        ),
      );
    }

    return const DoorBoardGround(
      child: Center(child: AppSpinner(size: 32, color: AssistjeDesign.ink)),
    );
  }
}
