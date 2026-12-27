import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/push/push_prompt.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Na een aan- of afmelding voor een event: wie nog niets besloot over
/// meldingen krijgt eenmalig een korte uitleg en pas daarna de systeemvraag.
/// Zie [offerPush].
Future<void> offerPushAfterRsvp(BuildContext context, WidgetRef ref) =>
    offerPush(context, ref);

/// Eenmalig om meldingen vragen, op een moment dat het logisch is (na een
/// aanmelding, nadat de trainer de teamlink deelde). Eerst Daan met [daan]
/// (anders zijn gewone vraag) en een korte uitleg, de systeemvraag pas na
/// "Meldingen aanzetten". "Niet nu" is ook een besluit: dan vraagt de app
/// het op dit toestel nooit meer. Doet niets als dat niet hoeft
/// ([PushPrompt.claimOffer], alleen als [PushPrompt.shouldOffer]).
///
/// Een sticker-sheet met Daan erboven.
Future<void> offerPush(
  BuildContext context,
  WidgetRef ref, {
  String? daan,
}) async {
  final prompt = ref.read(pushPromptProvider);
  if (!await prompt.claimOffer() || !context.mounted) return;
  final l10n = AppLocalizations.of(context);

  final enable = await showAppSheet<bool>(
    context: context,
    // Bij grote tekst scrolt de sheet.
    scrollable: true,
    above: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: DaanBubble(
        key: const ValueKey('push-prompt-daan'),
        title: daan ?? l10n.pushPromptDaan,
        alignment: MainAxisAlignment.end,
      ),
    ),
    builder: (context) => const _PushPromptSheet(),
  );
  if (enable ?? false) await prompt.ask();
}

class _PushPromptSheet extends StatelessWidget {
  const _PushPromptSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = AssistjeTokens.of(context);

    final enable = PrimaryButton(
      key: const ValueKey('push-prompt-enable'),
      label: l10n.pushPromptEnable,
      expand: true,
      icon: const AppIcon(PhosphorIconsBold.bellRinging, size: 18),
      onPressed: () => Navigator.of(context).pop(true),
    );
    final later = SecondaryButton(
      key: const ValueKey('push-prompt-later'),
      label: l10n.pushPromptNotNow,
      expand: true,
      onPressed: () => Navigator.of(context).pop(false),
    );

    // Daan staat boven de sheet (zie offerPush); in de sheet de grote
    // titel met de uitleg eronder en twee stickerknoppen van 52.
    return Column(
      key: const ValueKey('push-prompt-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          header: true,
          child: Text(
            l10n.pushPromptTitle,
            key: const ValueKey('push-prompt-title'),
            style: DesignType.wide(fontSize: 26, height: 1.1, color: t.ink),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.pushPromptBody,
          style: TextStyle(fontSize: 15, height: 1.45, color: t.inkSoft),
        ),
        const SizedBox(height: 20),
        _tall(enable),
        const SizedBox(height: 10),
        _tall(later),
      ],
    );
  }

  static Widget _tall(Widget button) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 52),
    child: button,
  );
}
