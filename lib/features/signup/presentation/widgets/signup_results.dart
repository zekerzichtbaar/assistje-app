import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/auth/auth_controller.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../auth/presentation/widgets/door_board.dart';
import '../../../join/presentation/widgets/join_board.dart';
import '../../../player_management/application/share_service.dart';
import '../../application/signup_controller.dart';
import '../../data/models/signup_models.dart';
import 'signup_board.dart';
import 'signup_widgets.dart';

/// "Check je mail" (PWA `Signup/Sent.tsx`): de omgeving staat er, de
/// inloglink ligt in de mailbox. Uitgelogd biedt de app daarnaast een
/// inlogcode aan (`POST /auth/request` met de teamslug → codescherm).
class SignupSentView extends ConsumerStatefulWidget {
  const SignupSentView({required this.sent, super.key});

  final SignupSent sent;

  @override
  ConsumerState<SignupSentView> createState() => _SignupSentViewState();
}

class _SignupSentViewState extends ConsumerState<SignupSentView> {
  bool _busy = false;
  String? _error;

  Future<void> _codeLogin() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(signupFlowProvider).requestLoginCode(widget.sent);
      if (!mounted) return;
      context.goNamed(
        AppRoutes.loginCodeName,
        queryParameters: {'email': widget.sent.email},
      );
    } on Object catch (error) {
      if (mounted) setState(() => _error = signupErrorText(l10n, error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sent = widget.sent;
    final signedIn = ref.watch(authControllerProvider) == AuthStatus.signedIn;
    final address = sent.team.url.replaceFirst(RegExp('^https?://'), '');
    final error = _error;
    return DoorBoardCard(
      key: const ValueKey('signup-sent'),
      children: [
        DoorBoardHeading(
          title: sent.already
              ? l10n.signupSentAlreadyTitle(sent.team.name)
              : l10n.signupSentTitle(sent.team.name),
        ),
        // Daan zegt wat er nu gebeurt, en waar je kijkt als er niets komt.
        DoorBoardNote(
          key: const ValueKey('signup-daan'),
          text:
              '${sent.already ? l10n.signupSentAlreadySubtitle : l10n.signupDaanSent} '
              '${l10n.signupSentFootnote}',
        ),
        // Alleen informerend: crème zonder schaduw.
        JoinBoardPanel(
          key: const Key('signup-sent-email'),
          child: Text(sent.email, textAlign: TextAlign.center),
        ),
        if (error != null) DoorBoardNote(text: error, error: true),
        if (!signedIn && sent.email.isNotEmpty)
          DoorBoardButton(
            key: const Key('signup-code-login'),
            label: l10n.signupSentCodeLogin,
            busy: _busy,
            onPressed: _codeLogin,
          )
        else
          DoorBoardButton(
            key: const Key('signup-to-app'),
            label: l10n.signupToApp,
            onPressed: () => context.go(AppRoutes.home),
          ),
        // Bijzaak: het team staat ook op het web, handig op de laptop.
        if (address.isNotEmpty)
          Center(
            child: _WebAddress(address: address, url: sent.team.url),
          ),
      ],
    );
  }
}

/// "We hebben het" (PWA `Signup/Requested.tsx`): een aanvraag voor een
/// sport die de app niet kent; er is geen omgeving gemaakt.
class SignupRequestedView extends StatelessWidget {
  const SignupRequestedView({
    required this.requested,
    required this.onClose,
    super.key,
  });

  final SignupRequested requested;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DoorBoardCard(
      key: const ValueKey('signup-requested'),
      children: [
        DoorBoardHeading(
          title: l10n.signupRequestedTitle,
          text: l10n.signupRequestedSubtitle(requested.sport),
        ),
        JoinBoardPanel(
          key: const Key('signup-requested-email'),
          child: Text(requested.email, textAlign: TextAlign.center),
        ),
        DoorBoardNote(text: l10n.signupRequestedFootnote),
        DoorBoardLink(
          key: const Key('signup-requested-close'),
          label: l10n.signupToApp,
          onPressed: onClose,
        ),
      ],
    );
  }
}

/// "Ook op je laptop: valleivogels-3.assistje.nl" met een kopieerknopje.
class _WebAddress extends ConsumerWidget {
  const _WebAddress({required this.address, required this.url});

  final String address;
  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SignupSticker(
      key: const Key('signup-sent-address'),
      label: '${l10n.signupSentAddressLabel} $address',
      hint: l10n.signupSentAddressCopy,
      lift: StickerLift.dot,
      onTap: () async {
        await ref.read(shareServiceProvider).copy(url);
        unawaited(Haptics.light());
        if (context.mounted) {
          showAppToast(
            context,
            title: l10n.signupSentAddressCopied,
            closeLabel: l10n.close,
          );
        }
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            PhosphorIconsBold.laptop,
            size: 16,
            color: AssistjeDesign.ink,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${l10n.signupSentAddressLabel} '),
                  TextSpan(
                    text: address,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                height: 1.35,
                color: AssistjeDesign.ink,
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            PhosphorIconsBold.copy,
            size: 15,
            color: AssistjeDesign.ink,
          ),
        ],
      ),
    );
  }
}
