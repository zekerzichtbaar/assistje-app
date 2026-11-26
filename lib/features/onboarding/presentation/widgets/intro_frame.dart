import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';

/// Het kader van een schermvullende intro (trainer en speler): bovenaan de
/// stappenstreepjes en altijd "Later", in het midden de stappen als pager,
/// onderaan één hoofdknop.
///
/// De hoofdknop is "Volgende", op de laatste stap "Naar de app", en op een
/// meldingen-stap zonder antwoord ([askPush]) "Meldingen aanzetten".
/// Android-terug telt als "Later" ([onLeave]).
class IntroFrame extends StatelessWidget {
  const IntroFrame({
    super.key,
    required this.controller,
    required this.page,
    required this.steps,
    required this.onPageChanged,
    required this.onLeave,
    required this.onNext,
    this.askPush = false,
    this.asking = false,
    this.onAskPush,
    this.busy = false,
  });

  final PageController controller;
  final int page;
  final List<Widget> steps;
  final ValueChanged<int> onPageChanged;

  /// "Later", Android-terug.
  final VoidCallback onLeave;

  /// "Volgende" of, op de laatste stap, "Naar de app".
  final VoidCallback onNext;

  /// Op de meldingen-stap, nog zonder antwoord: de knop stelt de vraag.
  final bool askPush;
  final bool asking;
  final VoidCallback? onAskPush;

  /// Nog niet bekend hoeveel stappen er komen: de knop wacht even.
  final bool busy;

  bool get _isLast => page == steps.length - 1;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onLeave();
      },
      child: Scaffold(
        backgroundColor: t.sunken,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      // Eén stap: geen streepjes ("stap 1 van 1").
                      child: steps.length > 1
                          ? IntroStepDots(current: page, total: steps.length)
                          : const SizedBox.shrink(),
                    ),
                    TextButton(
                      key: const ValueKey('intro-later'),
                      onPressed: onLeave,
                      child: Text(
                        l10n.introLater,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: t.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView(
                  key: const ValueKey('intro-pages'),
                  controller: controller,
                  onPageChanged: onPageChanged,
                  children: steps,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: askPush
                    ? PrimaryButton(
                        key: const ValueKey('intro-push-enable'),
                        label: l10n.introPushEnable,
                        expand: true,
                        loading: asking,
                        icon: const PhosphorIcon(
                          PhosphorIconsBold.bellRinging,
                          size: 18,
                        ),
                        onPressed: onAskPush,
                      )
                    : PrimaryButton(
                        key: const ValueKey('intro-next'),
                        label: _isLast ? l10n.introFinish : l10n.introNext,
                        expand: true,
                        loading: busy,
                        icon: PhosphorIcon(
                          _isLast
                              ? PhosphorIconsBold.check
                              : PhosphorIconsBold.arrowRight,
                          size: 18,
                        ),
                        onPressed: onNext,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Naar de volgende stap van een intro-pager.
void nextIntroPage(PageController controller) {
  unawaited(Haptics.light());
  unawaited(
    controller.nextPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    ),
  );
}

/// "Stap 1 van 3" als drie streepjes; de huidige is breed en in de
/// teamkleur.
class IntroStepDots extends StatelessWidget {
  const IntroStepDots({super.key, required this.current, required this.total});

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: l10n.introStepOf(current + 1, total),
      excludeSemantics: true,
      child: Row(
        key: ValueKey('intro-dots-$current'),
        children: [
          for (var i = 0; i < total; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: i == current ? 24 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i <= current ? t.primary : t.line,
                borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
