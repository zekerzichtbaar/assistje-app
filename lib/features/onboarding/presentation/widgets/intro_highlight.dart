import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/widgets.dart';

/// Eén regel op een highlight-kaart: icoon + korte zin.
class IntroPoint {
  const IntroPoint(this.icon, this.text);

  final IconData icon;
  final String text;
}

/// Groot icoon in een vlak in de teamkleur, bovenaan een intro-stap.
class IntroBadge extends StatelessWidget {
  const IntroBadge({super.key, required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    // Align: in een ListView zou het vlak anders de hele breedte pakken.
    return Align(alignment: AlignmentDirectional.centerStart, child: _badge(t));
  }

  Widget _badge(AssistjeTokens t) {
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        color: t.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(22),
      ),
      alignment: Alignment.center,
      child: PhosphorIcon(icon, size: 38, color: t.primary),
    );
  }
}

/// Kop en uitleg van een intro-stap.
class IntroHeading extends StatelessWidget {
  const IntroHeading({super.key, required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 28,
            height: 1.15,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: t.ink,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          body,
          style: TextStyle(fontSize: 16, height: 1.4, color: t.inkSoft),
        ),
      ],
    );
  }
}

/// Een highlight-stap van de intro: wat de app al kan, in drie regels op
/// een kaart (bestaande functies, niets nieuws).
class IntroHighlight extends StatelessWidget {
  const IntroHighlight({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.points,
    this.footer,
  });

  final IconData icon;
  final String title;
  final String body;
  final List<IntroPoint> points;

  /// Onder de kaart, bijv. de uitkomst van de meldingenvraag.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      children: [
        IntroBadge(icon: icon),
        const SizedBox(height: 20),
        IntroHeading(title: title, body: body),
        const SizedBox(height: 24),
        AppCard(
          child: Column(
            children: [
              for (var i = 0; i < points.length; i++) ...[
                if (i > 0) Divider(height: 24, color: t.lineSoft),
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: t.raised,
                        borderRadius: BorderRadius.circular(
                          AssistjeTokens.radiusXl,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: PhosphorIcon(
                        points[i].icon,
                        size: 22,
                        color: t.primary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        points[i].text,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.35,
                          color: t.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (footer != null) ...[const SizedBox(height: 16), footer!],
      ],
    );
  }
}
