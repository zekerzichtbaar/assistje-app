import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/onboarding_models.dart';
import 'onboarding_ui.dart';

/// Eén rij in de gegroepeerde lijst (`StepRow` in de PWA). Gedaan = één regel
/// met een vinkje en aantikbaar, open = de tekst met een knop (of met [action],
/// wat je in de stap zelf doet). Alleen bij de stap van nu valt die knop op.
///
/// De rij van het bord Profiel (12/14, titel 700 16, tekst 13/14), de tekening
/// in een crème vak met inkrand, gedaan als veldgroen stickertje met een
/// inkt-vinkje (alleen informatie: geen schaduw), een inkt-pijltje en een
/// stippellijn tussen de rijen.
class OnboardingStepRow extends StatelessWidget {
  const OnboardingStepRow({
    super.key,
    required this.step,
    required this.state,
    required this.first,
    required this.scheduleRequest,
    required this.waiting,
    required this.onOpen,
    this.shared = false,
    this.action,
  });

  final OnboardingStep step;
  final OnboardingStepState state;
  final bool first;

  /// Alleen voor de `schedule`-stap; anders [ScheduleRequestState.none].
  final ScheduleRequestState scheduleRequest;

  /// Opkomststap zonder komende wedstrijd: niets om naartoe te wijzen.
  final bool waiting;

  final VoidCallback onOpen;

  /// The team link was shared, but nobody has joined yet.
  final bool shared;

  /// Wat de stap zelf laat doen, in plaats van de ene knop naar een
  /// ander scherm (de teamlink delen, het programma koppelen).
  final Widget? action;

  /// De titel zonder punt aan het eind.
  String get _title => step.title.endsWith('.')
      ? step.title.substring(0, step.title.length - 1)
      : step.title;

  bool get _pending =>
      step.key == 'schedule' && scheduleRequest == ScheduleRequestState.pending;

  String _subtitle(AppLocalizations l10n) => _pending
      ? l10n.onboardingSchedulePending
      : shared
      ? l10n.onboardingShared
      : waiting
      ? l10n.onboardingAttendanceWaiting
      : step.text;

  Widget _board(BuildContext context, AssistjeTokens t) {
    final l10n = AppLocalizations.of(context);
    final title = _title;
    final subtitle = _subtitle(l10n);
    final titleStyle = TextStyle(
      fontSize: 16,
      height: 1.25,
      fontWeight: FontWeight.w700,
      color: t.ink,
    );

    // De tekening in een crème vak met inkrand.
    final tile = Container(
      key: ValueKey('onboarding-step-${step.key}-tile'),
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: t.raised,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AssistjeDesign.ink,
          width: AssistjeDesign.stickerBorder,
        ),
      ),
      alignment: Alignment.center,
      child: Glyph(onboardingStepGlyph(step.key), size: 26),
    );

    final Widget content;
    if (state == OnboardingStepState.done) {
      content = TapInk(
        key: ValueKey('onboarding-step-${step.key}-open'),
        onTap: onOpen,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                tile,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: fitLines(context),
                        overflow: TextOverflow.ellipsis,
                        style: titleStyle,
                      ),
                      if (_pending)
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.35,
                            color: t.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                _DoneSticker(key: ValueKey('onboarding-step-${step.key}-done')),
                const SizedBox(width: 10),
                Icon(PhosphorIconsBold.caretRight, size: 14, color: t.ink),
              ],
            ),
          ),
        ),
      );
    } else {
      final cta = waiting ? l10n.onboardingOpenAgenda : step.cta;
      final ctaKey = ValueKey('onboarding-step-${step.key}-cta');
      content = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                tile,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 40),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(title, style: titleStyle),
                        ),
                      ),
                      Text(
                        subtitle,
                        key: shared
                            ? ValueKey('onboarding-step-${step.key}-waiting')
                            : null,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.35,
                          color: t.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (action case final action?)
              action
            else if (state == OnboardingStepState.current)
              PrimaryButton(
                key: ctaKey,
                label: cta,
                expand: true,
                onPressed: onOpen,
              )
            else
              SecondaryButton(
                key: ctaKey,
                label: cta,
                expand: true,
                onPressed: onOpen,
              ),
          ],
        ),
      );
    }

    return Semantics(
      container: true,
      child: Column(
        key: ValueKey('onboarding-step-${step.key}'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [if (!first) const StickerDivider(), content],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return _board(context, t);
  }
}

/// De noordster: de eerste wedstrijd met hoeveel er al gereageerd hebben
/// (`MatchRow` in de PWA).
///
/// Een tikbare sticker (ronding 18, schaduw 4) met de titel 700 16 en een
/// inkt-pijltje.
class OnboardingMatchRow extends StatelessWidget {
  const OnboardingMatchRow({
    super.key,
    required this.match,
    required this.moment,
    required this.onTap,
  });

  final OnboardingNextMatch match;
  final String moment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);

    return AppCard(
      key: const ValueKey('onboarding-next-match'),
      radius: AssistjeDesign.cardRadius,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  match.title,
                  maxLines: fitLines(context),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    color: t.ink,
                  ),
                ),
                if (moment.isNotEmpty)
                  Text(moment, style: TextStyle(fontSize: 13, color: t.muted)),
                const SizedBox(height: 10),
                StickerProgressBar(
                  key: const ValueKey('onboarding-next-match-progress'),
                  value: match.progress,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.onboardingResponded(match.responded, match.roster),
                  key: const ValueKey('onboarding-next-match-responded'),
                  style: TextStyle(
                    fontSize: 13,
                    color: t.inkSoft,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Icon(PhosphorIconsBold.caretRight, size: 14, color: t.ink),
        ],
      ),
    );
  }
}

/// Gedaan: een veldgroen stickertje van 26 met inkrand en een inkt-vinkje,
/// zoals het vinkje bij Aanmelden. Het informeert alleen, dus zonder schaduw.
class _DoneSticker extends StatelessWidget {
  const _DoneSticker({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 26,
    decoration: BoxDecoration(
      color: AssistjeDesign.grass,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(
        color: AssistjeDesign.ink,
        width: AssistjeDesign.stickerBorder,
      ),
    ),
    alignment: Alignment.center,
    child: const Icon(
      PhosphorIconsBold.check,
      size: 16,
      color: AssistjeDesign.ink,
    ),
  );
}
