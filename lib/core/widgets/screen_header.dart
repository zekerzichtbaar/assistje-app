import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';

/// De grote schermtitel met optionele acties rechts ervan.
///
/// In licht is hij Archivo Black van 34, zonder markeerstreep. In het donker
/// blijft hij de vette titel van 28 die hij was.
///
/// Past het niet naast elkaar (grote tekst, smal toestel), dan zakken de
/// acties onder de titel in plaats van de titel letter voor letter af te
/// breken.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.titleKey,
    this.actions = const [],
    this.fontSize = 34,
  });

  final String title;
  final Key? titleKey;
  final List<Widget> actions;

  /// De lettergrootte van de titel (licht): 34, kleiner dan de 46 van het
  /// bord Agenda (keuze van de gebruiker).
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final dark = AssistjeDesign.of(context).dark;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        Semantics(
          header: true,
          child: dark
              ? Text(
                  title,
                  key: titleKey,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: t.ink,
                  ),
                )
              : MarkedTitle(title, key: titleKey, fontSize: fontSize),
        ),
        if (actions.isNotEmpty)
          Wrap(spacing: 8, runSpacing: 8, children: actions),
      ],
    );
  }
}

/// Een schermtitel in Archivo Black, zonder markeerstreep.
class MarkedTitle extends StatelessWidget {
  const MarkedTitle(this.text, {super.key, this.fontSize = 34, this.color});

  final String text;
  final double fontSize;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: DesignType.wide(
      fontSize: fontSize,
      height: 1,
      color: color ?? AssistjeTokens.of(context).ink,
    ).copyWith(letterSpacing: -0.01 * fontSize),
  );
}
