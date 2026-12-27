import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/attribution/install_referrer.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/assistje_design.dart';
import '../../../core/widgets/sticker_icon_button.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/widgets/door_board.dart';
import '../../signup/presentation/widgets/signup_widgets.dart';
import 'widgets/join_board.dart';

/// Paste your team link or invitation yourself ([AppRoutes.pasteLink]). For
/// whoever installed the app on its own: iOS does not pass on the link. The
/// app never reads the clipboard here, so iOS has nothing to ask.
class PasteLinkScreen extends StatefulWidget {
  const PasteLinkScreen({super.key});

  @override
  State<PasteLinkScreen> createState() => _PasteLinkScreenState();
}

class _PasteLinkScreenState extends State<PasteLinkScreen> {
  /// The length of a token from the server. A complete link continues by
  /// itself, like a complete login code; a shorter one waits for the button.
  static const _tokenLength = 48;

  final _link = TextEditingController();
  final _focus = FocusNode(debugLabel: 'paste-link');
  bool _focused = false;
  bool _missing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_focused) return;
    _focused = true;
    focusWhenSettled(context, _focus, mounted: () => mounted);
  }

  @override
  void dispose() {
    _link.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed(String text) {
    final location = teamLinkLocation(text);
    if (location != null && location.split('/').last.length >= _tokenLength) {
      context.go(location);
      return;
    }
    // Also redraws the button, which needs text.
    setState(() => _missing = false);
  }

  void _submit() {
    if (_link.text.trim().isEmpty) return;
    final location = teamLinkLocation(_link.text);
    if (location != null) {
      context.go(location);
      return;
    }
    setState(() => _missing = true);
    // The text stays, selected: pasting again replaces it.
    _link.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _link.text.length,
    );
    _focus.requestFocus();
  }

  void _back() => context.canPop() ? context.pop() : context.go(AppRoutes.home);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DoorBoardScaffold(
      key: const Key('paste-link-screen'),
      leading: StickerIconButton(
        tapKey: const Key('paste-link-back'),
        label: l10n.shellBack,
        haptic: false,
        onTap: _back,
        icon: const PhosphorIcon(
          PhosphorIconsBold.caretLeft,
          size: 20,
          color: AssistjeDesign.ink,
        ),
      ),
      hero: const DoorBoardHero(compact: true),
      heroTop: JoinBoard.heroTop,
      card: DoorBoardCard(
        children: [
          SignupHeading(title: l10n.pasteLinkTitle, daan: l10n.pasteLinkDaan),
          SignupField(
            fieldKey: const Key('paste-link'),
            controller: _link,
            focusNode: _focus,
            label: l10n.pasteLinkLabel,
            keyboardType: TextInputType.url,
            autocorrect: false,
            enableSuggestions: false,
            // One line would drop line breaks, and glue the text after the
            // link to the token.
            maxLines: 3,
            textInputAction: TextInputAction.done,
            error: _missing ? l10n.pasteLinkMissing : null,
            onChanged: _changed,
            onSubmitted: (_) => _submit(),
          ),
          DoorBoardButton(
            key: const Key('paste-link-submit'),
            label: l10n.joinNext,
            onPressed: _link.text.trim().isEmpty ? null : _submit,
          ),
        ],
      ),
    );
  }
}
