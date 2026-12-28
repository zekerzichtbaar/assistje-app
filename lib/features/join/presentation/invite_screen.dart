import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/widgets/door_board.dart';
import '../application/join_controller.dart';
import '../data/models/join_models.dart';
import 'widgets/join_board.dart';
import 'widgets/join_door.dart';

/// Een uitnodiging van de trainer accepteren (`/register/invite/{token}`),
/// zoals de PWA (`Auth/MagicConfirm` met de invite-actie): begroeting, en pas
/// "Doorgaan" verzilvert de uitnodiging en logt in.
class InviteScreen extends ConsumerStatefulWidget {
  const InviteScreen({required this.token, super.key});

  final String token;

  @override
  ConsumerState<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends ConsumerState<InviteScreen> {
  bool _busy = false;
  String? _error;

  /// Ongeldig gebleken bij het accepteren (`404`/`410`).
  bool _invalid = false;

  void _goHome() => context.go(AppRoutes.home);

  Future<void> _accept() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(joinFlowProvider).acceptInvite(widget.token);
      if (mounted) _goHome();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (isInvalidLinkError(error)) {
          _invalid = true;
        } else {
          _error = joinErrorText(l10n, error);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final invite = ref.watch(inviteInfoProvider(widget.token));
    return KeyedSubtree(
      key: const ValueKey('invite-screen'),
      child: JoinBoard(
        onClose: _goHome,
        card: _invalid
            ? _expired(l10n)
            : switch (invite) {
                AsyncData(:final value) =>
                  value.valid ? _welcome(l10n, value) : _expired(l10n),
                AsyncError(:final error) when isInvalidLinkError(error) =>
                  _expired(l10n),
                AsyncError(:final error) => JoinBoardMessage(
                  key: const ValueKey('invite-load-error'),
                  title: l10n.inviteLoadErrorTitle,
                  message: joinLoadErrorText(l10n, error),
                  actionLabel: l10n.joinRetry,
                  onAction: () =>
                      ref.invalidate(inviteInfoProvider(widget.token)),
                ),
                _ => const JoinBoardLoading(),
              },
      ),
    );
  }

  /// De app biedt dan het gewone inloggen met een code aan. Niet de zin van de
  /// server: die gaat over het webscherm ("vraag hieronder een inlog-link aan").
  Widget _expired(AppLocalizations l10n) => JoinBoardMessage(
    key: const ValueKey('invite-invalid'),
    title: l10n.inviteInvalidTitle,
    message: l10n.inviteInvalidFallback,
    actionLabel: l10n.inviteToLogin,
    onAction: () => context.go(AppRoutes.login),
  );

  Widget _welcome(AppLocalizations l10n, InviteInfo invite) {
    final error = _error;
    return DoorBoardCard(
      key: const ValueKey('invite-valid'),
      children: [
        DoorBoardHeading(
          title: invite.name.isEmpty
              ? l10n.inviteHelloAnonymous
              : l10n.inviteHello(invite.name),
        ),
        DoorBoardNote(
          text: switch (invite.teamName) {
            final team? when team.isNotEmpty => l10n.inviteSubtitleTeam(team),
            _ => l10n.inviteSubtitle,
          },
        ),
        // Daan zegt wat er mis is, zonder rood vlak (regel 6).
        if (error != null) DoorBoardNote(text: error, error: true),
        DoorBoardButton(
          key: const Key('invite-accept'),
          label: l10n.inviteContinue,
          busy: _busy,
          onPressed: _accept,
        ),
      ],
    );
  }
}
