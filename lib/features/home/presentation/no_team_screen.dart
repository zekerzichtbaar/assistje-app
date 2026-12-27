import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/auth/logout_flow.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/session_providers.dart';
import '../../../core/widgets/widgets.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/widgets/door_board.dart';

/// Ingelogd, maar geen lid van een team: opnieuw kijken (net toegevoegd), je
/// teamlink plakken ([AppRoutes.pasteLink]), zelf
/// een team aanmelden ([AppRoutes.signup]) of uitloggen. Op de deur van het bord Inloggen
/// (`door_board.dart`), ook in het donkere thema.
class NoTeamScreen extends ConsumerStatefulWidget {
  const NoTeamScreen({super.key});

  @override
  ConsumerState<NoTeamScreen> createState() => _NoTeamScreenState();
}

class _NoTeamScreenState extends ConsumerState<NoTeamScreen> {
  bool _busy = false;

  /// De trainer heeft je net toegevoegd: opnieuw kijken. Zit je in een team,
  /// dan stuurt de router je vanzelf door.
  Future<void> _check() async {
    if (_busy) return;
    setState(() => _busy = true);
    final l10n = AppLocalizations.of(context);
    final ok = await ref.read(meProvider.notifier).refreshQuietly();
    if (!mounted) return;
    setState(() => _busy = false);
    final teams = ref.read(meProvider).value?.teams ?? const [];
    if (ok && teams.isNotEmpty) return;
    showAppToast(
      context,
      title: ok ? l10n.noTeamStill : l10n.errorNetwork,
      closeLabel: l10n.close,
      variant: ok ? AppToastVariant.info : AppToastVariant.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DoorBoardScaffold(
      key: const Key('no-team-screen'),
      hero: const DoorBoardHero(),
      card: DoorBoardCard(
        children: [
          DoorBoardHeading(title: l10n.noTeamTitle),
          DoorBoardNote(text: l10n.noTeamBody),
          DoorBoardButton(
            key: const Key('no-team-check'),
            label: l10n.noTeamCheck,
            icon: PhosphorIconsBold.arrowClockwise,
            busy: _busy,
            onPressed: () => unawaited(_check()),
          ),
          DoorBoardLink(
            key: const Key('no-team-teamlink'),
            label: l10n.loginTeamLink,
            onPressed: () => context.push(AppRoutes.pasteLink),
          ),
          DoorBoardLink(
            key: const Key('no-team-signup'),
            label: l10n.signupEntryNoTeam,
            onPressed: () => context.go(AppRoutes.signup),
          ),
          DoorBoardLink(
            key: const Key('no-team-logout'),
            label: l10n.logout,
            onPressed: () => logoutOrAskEmail(context, ref),
          ),
        ],
      ),
    );
  }
}
