import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../auth/presentation/widgets/door_board.dart';
import 'intro_board.dart';

/// Het kader van een schermvullende intro (trainer en speler): bovenaan de
/// stappenstreepjes en altijd "Later", in het midden de stappen als pager,
/// onderaan één hoofdknop.
///
/// De grond is die van de deur (het bord Inloggen): het veld met middenlijn
/// en middencirkel, vast aan het scherm, altijd licht. Zo lopen inloggen,
/// aanmelden, meedoen en de intro als één traject door.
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
    final l10n = AppLocalizations.of(context);
    final Widget nextButton = askPush
        ? DoorBoardButton(
            key: const ValueKey('intro-push-enable'),
            label: l10n.introPushEnable,
            busy: asking,
            icon: PhosphorIconsBold.bellRinging,
            onPressed: onAskPush,
          )
        : DoorBoardButton(
            key: const ValueKey('intro-next'),
            label: _isLast ? l10n.introFinish : l10n.introNext,
            busy: busy,
            onPressed: onNext,
          );
    const inset = DoorBoardScaffold.cardInset;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onLeave();
      },
      // De deur zet zelf het lichte thema neer, ook als de app donker is.
      child: DoorBoardGround(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(inset, 8, inset, 0),
                child: Row(
                  children: [
                    Expanded(
                      // Eén stap: geen streepjes ("stap 1 van 1").
                      child: steps.length > 1
                          ? IntroStepDots(current: page, total: steps.length)
                          : const SizedBox.shrink(),
                    ),
                    const SizedBox(width: 12),
                    IntroLaterButton(
                      key: const ValueKey('intro-later'),
                      label: l10n.introLater,
                      onPressed: onLeave,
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
                padding: const EdgeInsets.fromLTRB(inset, 8, inset, 16),
                child: nextButton,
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

/// "Stap 1 van 3" als drie streepjes met een inkrand; de huidige is breed,
/// wat al geweest is inkt, wat nog komt wit.
class IntroStepDots extends StatelessWidget {
  const IntroStepDots({super.key, required this.current, required this.total});

  final int current;
  final int total;

  static const double height = 10;

  @override
  Widget build(BuildContext context) {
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
              key: ValueKey('intro-dot-$i'),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: i == current ? 26 : height,
              height: height,
              decoration: BoxDecoration(
                color: i <= current ? AssistjeDesign.ink : Colors.white,
                borderRadius: BorderRadius.circular(AssistjeTokens.radiusFull),
                border: Border.all(
                  color: AssistjeDesign.ink,
                  width: AssistjeDesign.stickerBorder,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
