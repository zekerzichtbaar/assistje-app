import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../l10n/generated/app_localizations.dart';
import '../widgets/widgets.dart';
import 'app_routes.dart';

/// Where a link leads that the app does not know, instead of go_router's own
/// English page.
class UnknownLinkScreen extends StatelessWidget {
  const UnknownLinkScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      key: const ValueKey('unknown-link'),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: EmptyState(
              icon: PhosphorIconsDuotone.warningCircle,
              title: l10n.unknownLinkTitle,
              description: l10n.unknownLinkBody,
              action: PrimaryButton(
                key: const Key('unknown-link-home'),
                label: l10n.unknownLinkButton,
                onPressed: () => context.go(AppRoutes.home),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
