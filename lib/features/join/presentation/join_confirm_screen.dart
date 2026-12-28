import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/widgets/door_board.dart';
import '../application/join_controller.dart';
import '../data/models/join_models.dart';
import 'widgets/join_board.dart';
import 'widgets/join_door.dart';

/// De knop uit `JoinConfirmMail` (`/meedoen/{token}/bevestig/{login}`), zoals
/// de PWA (`Pages/Join/Confirm.tsx`): een tussenscherm, pas "Doe mee" koppelt
/// het bestaande account aan het team en logt in.
class JoinConfirmScreen extends ConsumerStatefulWidget {
  const JoinConfirmScreen({
    required this.token,
    required this.login,
    this.query = '',
    super.key,
  });

  final String token;
  final String login;

  /// De query uit de maillink (`role=player&player=12`), ongewijzigd.
  final String query;

  @override
  ConsumerState<JoinConfirmScreen> createState() => _JoinConfirmScreenState();
}

class _JoinConfirmScreenState extends ConsumerState<JoinConfirmScreen> {
  bool _busy = false;
  String? _error;

  /// Already in the team before this link: as whom.
  String? _memberName;

  JoinConfirmKey get _key =>
      (token: widget.token, login: widget.login, query: widget.query);

  void _goHome() => context.go(AppRoutes.home);

  Future<void> _submit(JoinConfirmation confirmation) async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final memberName = await ref
          .read(joinFlowProvider)
          .confirm(widget.token, widget.login, confirmation);
      if (!mounted) return;
      // Whoever wanted to add a second child must know that did not happen.
      if (memberName == null || confirmation.isSpectator) return _goHome();
      setState(() => _memberName = memberName);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error =
            (error is ValidationException ? error.fieldError('login') : null) ??
            joinErrorText(l10n, error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final confirmation = ref.watch(joinConfirmationProvider(_key));
    return KeyedSubtree(
      key: const ValueKey('join-confirm-screen'),
      child: JoinBoard(
        onClose: _goHome,
        card: switch (confirmation) {
          _ when _memberName != null => JoinAlreadyMember(
            name: _memberName,
            onEnter: _goHome,
          ),
          AsyncData(:final value) =>
            value.valid ? _confirm(l10n, value) : _expired(l10n),
          // An incomplete link: the team link itself may still be fine.
          AsyncError(error: NotFoundException()) => _expired(l10n),
          AsyncError(:final error) when isInvalidLinkError(error) =>
            JoinBoardMessage(
              key: const ValueKey('join-invalid'),
              title: l10n.joinInvalidTitle,
              message: joinErrorText(l10n, error),
              actionLabel: leaveLabel(l10n, ref),
              onAction: _goHome,
            ),
          AsyncError(:final error) => JoinBoardMessage(
            key: const ValueKey('join-load-error'),
            title: l10n.joinConfirmLoadErrorTitle,
            message: joinLoadErrorText(l10n, error),
            actionLabel: l10n.joinRetry,
            onAction: () => ref.invalidate(joinConfirmationProvider(_key)),
          ),
          _ => const JoinBoardLoading(),
        },
      ),
    );
  }

  Widget _expired(AppLocalizations l10n) => JoinBoardMessage(
    key: const ValueKey('join-confirm-expired'),
    title: l10n.joinConfirmInvalidTitle,
    message: l10n.joinConfirmInvalidSubtitle,
    secondaryLabel: l10n.joinConfirmToTeamlink,
    onSecondary: () => context.go(AppRoutes.joinLink(widget.token)),
  );

  Widget _confirm(AppLocalizations l10n, JoinConfirmation confirmation) {
    final playerName = confirmation.playerName ?? confirmation.name;
    final as = confirmation.isSpectator
        ? l10n.joinConfirmAsSpectator
        : playerName != null && playerName.isNotEmpty
        ? l10n.joinConfirmAsPlayerNamed(playerName)
        : l10n.joinConfirmAsPlayer;
    final error = _error;
    return DoorBoardCard(
      key: const ValueKey('join-confirm-valid'),
      children: [
        DoorBoardHeading(
          title: l10n.joinConfirmHello(confirmation.userName ?? ''),
          text: l10n.joinConfirmSubtitle(confirmation.team.name, as),
        ),
        // Daan zegt wat er mis is, zonder rood vlak (regel 6).
        if (error != null) DoorBoardNote(text: error, error: true),
        DoorBoardButton(
          key: const Key('join-confirm-submit'),
          label: l10n.joinSubmit,
          busy: _busy,
          onPressed: () => _submit(confirmation),
        ),
        DoorBoardNote(text: l10n.joinConfirmFootnote),
      ],
    );
  }
}
