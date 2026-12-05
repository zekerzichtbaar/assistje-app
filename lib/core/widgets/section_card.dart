import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';
import '../theme/assistje_tokens.dart';
import 'app_card.dart';
import 'app_icon.dart';
import 'glyph.dart';

/// Een sectie in de nieuwe stijl: het label staat bóven een witte kaart, in
/// de smalle hoofdletter van de dagkop (Archivo Narrow, zwart), met rechts
/// een telling of actie. Vervangt de oude kaartkop (grijze balk met grijze
/// hoofdletters ín de kaart), zodat werkschermen en instellingen dezelfde
/// opbouw hebben als de agenda.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.glyph,
    this.icon,
    this.titleColor,
    this.iconColor,
    this.count,
  });

  final String title;
  final Widget child;

  /// Een telling gedempt achter het label ("DIENSTEN  4").
  final int? count;

  /// Rechts naast het label: een telling, een tijd of een kleine knop.
  final Widget? trailing;

  /// Het getekende icoon vóór het label (gaat voor [icon]).
  final GlyphName? glyph;
  final IconData? icon;

  /// De kleur van [icon]; zonder: die van het label.
  final Color? iconColor;

  /// Alleen als het label zelf iets zegt (bijv. amber bij een stemming).
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(
          title,
          trailing: trailing,
          glyph: glyph,
          icon: icon,
          color: titleColor,
          iconColor: iconColor,
          count: count,
        ),
        AppCard(padding: EdgeInsets.zero, child: child),
      ],
    );
  }
}

/// Alleen het label van een [SectionCard], voor een sectie die zelf haar
/// kaart(en) tekent.
class SectionLabel extends StatelessWidget {
  const SectionLabel(
    this.title, {
    super.key,
    this.trailing,
    this.glyph,
    this.icon,
    this.color,
    this.iconColor,
    this.count,
  });

  final String title;
  final Widget? trailing;
  final GlyphName? glyph;
  final IconData? icon;
  final Color? color;
  final Color? iconColor;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final color = this.color ?? t.ink;
    final glyph = this.glyph;
    final icon = this.icon;
    return ConstrainedBox(
      // Ook zonder telling even hoog, zodat kaarten onder elkaar gelijk
      // beginnen.
      constraints: const BoxConstraints(minHeight: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Row(
          children: [
            if (glyph != null) ...[
              Glyph(glyph, size: 20),
              const SizedBox(width: 8),
            ] else if (icon != null) ...[
              AppIcon(icon, size: 16, color: iconColor ?? color),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Semantics(
                header: true,
                child: Text.rich(
                  TextSpan(
                    text: title.toUpperCase(),
                    children: [
                      if (count case final count?)
                        TextSpan(
                          text: '  $count',
                          style: TextStyle(color: t.muted),
                        ),
                    ],
                  ),
                  style: DesignType.cond(
                    fontSize: 13,
                    color: color,
                    height: 1.2,
                    letterSpacing: 13 * 0.1,
                  ),
                ),
              ),
            ),
            if (trailing case final trailing?) ...[
              const SizedBox(width: 8),
              trailing,
            ],
          ],
        ),
      ),
    );
  }
}
