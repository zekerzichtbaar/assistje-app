import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/push/push_messaging.dart';
import '../../../../core/push/push_prompt.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import 'intro_highlight.dart';

/// De meldingen-stap van een intro: eerst uitleg, de systeemvraag pas na
/// "Meldingen aanzetten" (de knop zit onderaan het introscherm). Na het
/// antwoord ([result]) staat er onder de kaart hoe het nu staat.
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
    return IntroHighlight(
      icon: PhosphorIconsDuotone.bellRinging,
      glyph: GlyphName.bell,
      daan: daan,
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
      footer: result == null ? null : _Outcome(granted: result.isGranted),
    );
  }
}

class _Outcome extends StatelessWidget {
  const _Outcome({required this.granted});

  final bool granted;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return Row(
      key: ValueKey(granted ? 'intro-push-granted' : 'intro-push-denied'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PhosphorIcon(
          granted
              ? PhosphorIconsFill.checkCircle
              : PhosphorIconsRegular.bellSlash,
          size: 20,
          color: granted ? t.primary : t.muted,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            granted ? l10n.introPushGranted : l10n.introPushDenied,
            style: TextStyle(fontSize: 15, height: 1.35, color: t.inkSoft),
          ),
        ),
      ],
    );
  }
}

extension on PushPermission {
  bool get isGranted => this == PushPermission.granted;
}

/// Na een aan- of afmelding voor een event: wie nog niets besloot over
/// meldingen (en de intro oversloeg) krijgt eenmalig een korte uitleg en
/// pas daarna de systeemvraag. Doet niets als dat niet hoeft
/// ([PushPrompt.claimOffer]).
Future<void> offerPushAfterRsvp(BuildContext context, WidgetRef ref) async {
  final prompt = ref.read(pushPromptProvider);
  if (!await prompt.claimOffer() || !context.mounted) return;
  final enable = await showAppSheet<bool>(
    context: context,
    builder: (context) => const _PushPromptSheet(),
  );
  if (enable ?? false) await prompt.ask();
}

class _PushPromptSheet extends StatelessWidget {
  const _PushPromptSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
        PrimaryButton(
          key: const ValueKey('push-prompt-enable'),
          label: l10n.pushPromptEnable,
          expand: true,
          icon: const AppIcon(PhosphorIconsBold.bellRinging, size: 18),
          onPressed: () => Navigator.of(context).pop(true),
        ),
        const SizedBox(height: 8),
        SecondaryButton(
          key: const ValueKey('push-prompt-later'),
          label: l10n.pushPromptNotNow,
          expand: true,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}
