import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/attribution/install_referrer.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../application/onboarding_source.dart';

/// "Hoe ken je Assistje?" op "Aan de slag": Daan vraagt het één keer, met de
/// keuzes als tikbare pillen en een kale knop om over te slaan. Eén tik is
/// het antwoord; daarna bedankt Daan (tot je het scherm verlaat) en komt de
/// vraag niet meer terug. Overslaan haalt het blok meteen weg.
///
/// Versturen gebeurt op de achtergrond ([OnboardingSource.answer]); mislukt
/// het, dan merk je daar niets van: geen foutmelding voor een gunst.
class OnboardingSourceQuestion extends ConsumerStatefulWidget {
  const OnboardingSourceQuestion({
    super.key,
    required this.userId,
    required this.teamId,
  });

  final int userId;
  final int teamId;

  @override
  ConsumerState<OnboardingSourceQuestion> createState() =>
      _OnboardingSourceQuestionState();
}

enum _Stage { asking, thanked, gone }

class _OnboardingSourceQuestionState
    extends ConsumerState<OnboardingSourceQuestion> {
  _Stage _stage = _Stage.asking;

  OnboardingSource get _source => ref.read(onboardingSourceProvider);

  void _answer(SignupSource source) {
    unawaited(Haptics.light());
    setState(() => _stage = _Stage.thanked);
    unawaited(_source.answer(widget.userId, widget.teamId, source));
  }

  void _skip() {
    setState(() => _stage = _Stage.gone);
    unawaited(_source.skip(widget.userId, widget.teamId));
  }

  static String _label(AppLocalizations l10n, SignupSource source) =>
      switch (source) {
        SignupSource.instagram => l10n.onboardingSourceInstagram,
        SignupSource.tiktok => l10n.onboardingSourceTiktok,
        SignupSource.daan => l10n.onboardingSourceDaanBoom,
        SignupSource.otherTeam => l10n.onboardingSourceOtherTeam,
        SignupSource.other => l10n.onboardingSourceOther,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final child = switch (_stage) {
      _Stage.gone => const SizedBox(
        key: ValueKey('onboarding-source-gone'),
        width: double.infinity,
      ),
      _Stage.thanked => Padding(
        key: const ValueKey('onboarding-source-thanks'),
        padding: const EdgeInsets.only(top: 24),
        child: Semantics(
          liveRegion: true,
          child: DaanBubble(text: l10n.onboardingSourceThanks, size: 72),
        ),
      ),
      _Stage.asking => Padding(
        key: const ValueKey('onboarding-source'),
        padding: const EdgeInsets.only(top: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DaanBubble(text: l10n.onboardingSourceQuestion, size: 72),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 2,
              children: [
                for (final source in SignupSource.values)
                  StickerChoicePill(
                    key: ValueKey('onboarding-source-${source.name}'),
                    label: _label(l10n, source),
                    selected: false,
                    onTap: () => _answer(source),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: GhostButton(
                key: const ValueKey('onboarding-source-skip'),
                label: l10n.onboardingSourceSkip,
                onPressed: _skip,
              ),
            ),
          ],
        ),
      ),
    };
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: child,
      ),
    );
  }
}
