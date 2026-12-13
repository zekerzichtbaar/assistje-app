import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/push/push_messaging.dart';
import '../../../../core/push/push_prompt.dart';
import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import 'intro_highlight.dart';

/// De meldingen-stap van een intro: eerst uitleg, de systeemvraag pas na
/// "Meldingen aanzetten" (de knop zit onderaan het introscherm).
///
/// Daan praat (regel 6): eerst legt hij uit ([daan], anders de gewone
/// uitleg), na het antwoord ([result]) zegt hij hoe het nu staat.
class IntroNotificationsStep extends StatelessWidget {
  const IntroNotificationsStep({super.key, this.result, this.daan});

  /// `null` zolang er nog niet gevraagd is.
  final PushPermission? result;

  /// Zie [IntroBadge.daan].
  final String? daan;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final result = this.result;
    final granted = result == PushPermission.granted;
    return IntroHighlight(
      icon: PhosphorIconsDuotone.bellRinging,
      glyph: GlyphName.bell,
      daan: switch (result) {
        null => daan ?? l10n.introPushBody,
        _ when granted => l10n.introPushGranted,
        _ => l10n.introPushDenied,
      },
      daanKey: result == null
          ? null
          : ValueKey(granted ? 'intro-push-granted' : 'intro-push-denied'),
      tint: IntroTint.ice,
      title: l10n.introPushTitle,
      body: l10n.introPushBody,
      points: [
        IntroPoint(
          PhosphorIconsDuotone.calendarPlus,
          l10n.introPushEvents,
          glyph: GlyphName.calendarPlus,
        ),
        IntroPoint(
          PhosphorIconsDuotone.chatsCircle,
          l10n.introPushMessages,
          glyph: GlyphName.megaphone,
        ),
        IntroPoint(
          PhosphorIconsDuotone.userFocus,
          l10n.introPushForYou,
          glyph: GlyphName.target,
        ),
      ],
    );
  }
}

/// Na een aan- of afmelding voor een event: wie nog niets besloot over
/// meldingen (en de intro oversloeg) krijgt eenmalig een korte uitleg en
/// pas daarna de systeemvraag. Doet niets als dat niet hoeft
/// ([PushPrompt.claimOffer]).
///
/// In licht een sticker-sheet met Daan erboven (in donker laat de sheet hem
/// weg en blijft de oude vorm).
Future<void> offerPushAfterRsvp(BuildContext context, WidgetRef ref) async {
  final prompt = ref.read(pushPromptProvider);
  if (!await prompt.claimOffer() || !context.mounted) return;
  final l10n = AppLocalizations.of(context);
  final dark = AssistjeDesign.of(context).dark;
  final enable = await showAppSheet<bool>(
    context: context,
    // Licht: bij grote tekst scrolt de sheet; donker ongewijzigd.
    scrollable: !dark,
    above: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: DaanBubble(
        key: const ValueKey('push-prompt-daan'),
        title: l10n.pushPromptDaan,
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
    final dark = AssistjeDesign.of(context).dark;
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

    if (dark) {
      return Column(
        key: const ValueKey('push-prompt-sheet'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const IntroBadge(
            icon: PhosphorIconsDuotone.bellRinging,
            glyph: GlyphName.bell,
          ),
          const SizedBox(height: 16),
          IntroHeading(title: l10n.pushPromptTitle, body: l10n.pushPromptBody),
          const SizedBox(height: 24),
          enable,
          const SizedBox(height: 8),
          later,
        ],
      );
    }

    // Licht: Daan staat boven de sheet (zie offerPushAfterRsvp); in de sheet
    // de grote titel met de uitleg eronder en twee stickerknoppen van 52.
    return Column(
      key: const ValueKey('push-prompt-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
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
