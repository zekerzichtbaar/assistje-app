import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../data/models/onboarding_models.dart';
import 'onboarding_ui.dart';

/// Eén rij in de gegroepeerde lijst (`StepRow` in de PWA). Gedaan = één regel
/// met een vinkje en aantikbaar, nu = open met de ene knop, straks = titel en
/// een regel tekst, gedimd.
///
/// Licht: de rij van het bord Profiel (12/14, titel 700 16, tekst 13/14),
/// de tekening in een crème vak met inkrand, gedaan als veldgroen
/// stickertje met een inkt-vinkje (alleen informatie: geen schaduw), een
/// inkt-pijltje en een stippellijn tussen de rijen. Donker: zoals altijd.
class OnboardingStepRow extends StatelessWidget {
  const OnboardingStepRow({
    super.key,
    required this.step,
    required this.state,
    required this.first,
    required this.scheduleRequest,
    required this.waiting,
    required this.onOpen,
  });

  final OnboardingStep step;
  final OnboardingStepState state;
  final bool first;

  /// Alleen voor de `schedule`-stap; anders [ScheduleRequestState.none].
  final ScheduleRequestState scheduleRequest;

  /// Opkomststap zonder komende wedstrijd: niets om naartoe te wijzen.
  final bool waiting;

  final VoidCallback onOpen;

  /// Het lijnicoon per stap (donker).
  static IconData _icon(String key) => switch (key) {
    'team' => PhosphorIconsDuotone.usersThree,
    'attendance' => PhosphorIconsDuotone.flagCheckered,
    _ => PhosphorIconsDuotone.calendarPlus,
  };

  /// De titel zonder punt aan het eind.
  String get _title => step.title.endsWith('.')
      ? step.title.substring(0, step.title.length - 1)
      : step.title;

  bool get _pending =>
      step.key == 'schedule' && scheduleRequest == ScheduleRequestState.pending;

  String _subtitle(AppLocalizations l10n) => _pending
      ? l10n.onboardingSchedulePending
      : waiting && state == OnboardingStepState.current
      ? l10n.onboardingAttendanceWaiting
      : step.text;

  Widget _board(BuildContext context, AssistjeTokens t) {
    final l10n = AppLocalizations.of(context);
    final title = _title;
    final subtitle = _subtitle(l10n);
    final upcoming = state == OnboardingStepState.upcoming;
    final titleStyle = TextStyle(
      fontSize: 16,
      height: 1.25,
      fontWeight: FontWeight.w700,
      color: upcoming ? t.muted : t.ink,
    );

    // De tekening in een crème vak met inkrand; een stap die nog moet
    // komen is gedimd.
    final tile = Opacity(
      opacity: upcoming ? 0.5 : 1,
      child: Container(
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
      ),
    );

    final Widget content;
    if (state == OnboardingStepState.done) {
      content = InkWell(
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
                        maxLines: 1,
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
                const Icon(
                  PhosphorIconsBold.caretRight,
                  size: 14,
                  color: AssistjeDesign.ink,
                ),
              ],
            ),
          ),
        ),
      );
    } else {
      final current = state == OnboardingStepState.current;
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
                        maxLines: current ? null : 1,
                        overflow: current ? null : TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: current ? 14 : 13,
                          height: 1.35,
                          color: current ? t.inkSoft : t.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (current && !waiting) ...[
              const SizedBox(height: 14),
              PrimaryButton(
                key: ValueKey('onboarding-step-${step.key}-cta'),
                label: step.cta,
                expand: true,
                onPressed: onOpen,
              ),
            ],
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
    if (!AssistjeDesign.of(context).dark) return _board(context, t);
    final l10n = AppLocalizations.of(context);
    final pending = _pending;
    final title = _title;
    final subtitle = _subtitle(l10n);

    final tile = Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: state == OnboardingStepState.upcoming
            ? t.raised
            : t.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Icon(
        _icon(step.key),
        size: 20,
        color: state == OnboardingStepState.upcoming ? t.muted : t.primary,
      ),
    );

    final Widget content;
    if (state == OnboardingStepState.done) {
      content = InkWell(
        key: ValueKey('onboarding-step-${step.key}-open'),
        onTap: onOpen,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                tile,
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 17, color: t.ink),
                      ),
                      if (pending)
                        Text(
                          subtitle,
                          style: TextStyle(fontSize: 13, color: t.muted),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  PhosphorIconsFill.checkCircle,
                  key: ValueKey('onboarding-step-${step.key}-done'),
                  size: 22,
                  color: t.primary,
                ),
                const SizedBox(width: 6),
                Icon(
                  PhosphorIconsBold.caretRight,
                  size: 14,
                  color: t.muted.withValues(alpha: 0.6),
                ),
              ],
            ),
          ),
        ),
      );
    } else {
      final current = state == OnboardingStepState.current;
      content = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                tile,
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 30,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: current
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: current ? t.ink : t.muted,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: current ? null : 1,
                        overflow: current ? null : TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.35,
                          color: current ? t.inkSoft : t.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (current && !waiting) ...[
              const SizedBox(height: 14),
              PrimaryButton(
                key: ValueKey('onboarding-step-${step.key}-cta'),
                label: step.cta,
                expand: true,
                onPressed: onOpen,
              ),
            ],
          ],
        ),
      );
    }

    return Semantics(
      container: true,
      child: Stack(
        key: ValueKey('onboarding-step-${step.key}'),
        children: [
          content,
          if (!first)
            Positioned(
              top: 0,
              left: 60,
              right: 0,
              child: Container(height: 1, color: t.lineSoft),
            ),
        ],
      ),
    );
  }
}

/// De noordster: de eerste wedstrijd met hoeveel er al gereageerd hebben
/// (`MatchRow` in de PWA).
///
/// Licht: een tikbare sticker (ronding 18, schaduw 4) met de titel 700 16
/// en een inkt-pijltje. Donker: de kaart van altijd.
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
    final dark = AssistjeDesign.of(context).dark;
    return AppCard(
      key: const ValueKey('onboarding-next-match'),
      radius: dark ? AssistjeTokens.radiusXl : AssistjeDesign.cardRadius,
      padding: dark
          ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
          : const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  match.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: dark ? 17 : 16,
                    height: dark ? null : 1.25,
                    fontWeight: dark ? FontWeight.w600 : FontWeight.w700,
                    color: t.ink,
                  ),
                ),
                if (moment.isNotEmpty)
                  Text(
                    moment,
                    style: TextStyle(fontSize: dark ? 15 : 13, color: t.muted),
                  ),
                SizedBox(height: dark ? 8 : 10),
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
                    color: dark ? t.muted : t.inkSoft,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (dark)
            Icon(
              PhosphorIconsBold.caretRight,
              size: 14,
              color: t.muted.withValues(alpha: 0.6),
            )
          else
            const Icon(
              PhosphorIconsBold.caretRight,
              size: 14,
              color: AssistjeDesign.ink,
            ),
        ],
      ),
    );
  }
}

/// Gedaan (licht): een veldgroen stickertje van 26 met inkrand en een
/// inkt-vinkje, zoals het vinkje bij Aanmelden. Het informeert alleen, dus
/// zonder schaduw.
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
