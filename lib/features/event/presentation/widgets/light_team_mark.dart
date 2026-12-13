import 'package:flutter/material.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/theme/assistje_tokens.dart';
import '../../../../core/widgets/network_logo.dart';

/// Initialen voor een tegenstander zonder logo: "De Kwikstaarten 2" → "DK".
String matchFieldInitials(String name) {
  final words = name
      .replaceAll(RegExp(r'\b\d+\b'), '')
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty && RegExp(r'[A-Za-zÀ-ÿ]').hasMatch(w))
      .toList();
  if (words.length > 1) return (words[0][0] + words[1][0]).toUpperCase();
  final one = words.isEmpty ? '?' : words[0];
  return (one.length > 2 ? one.substring(0, 2) : one).toUpperCase();
}

/// Een ploeg op het lichte veld (bord Wedstrijd), bovenaan het
/// wedstrijddetail en op het live-scherm: rondje van 54 met inkrand en
/// daaronder de naam in smalle hoofdletters. Wij in de clubkleur met witte
/// initialen (of het clublogo op wit), de tegenstander wit met zijn logo of
/// initialen.
class LightTeamMark extends StatelessWidget {
  const LightTeamMark({
    super.key,
    required this.name,
    required this.own,
    this.logoUrl,
    this.logoFills = false,
  });

  static const double size = 54;

  final String name;
  final bool own;
  final String? logoUrl;
  final bool logoFills;

  @override
  Widget build(BuildContext context) {
    final t = AssistjeTokens.of(context);
    final logo = logoUrl;
    Widget initials(Color color) => Text(
      matchFieldInitials(name),
      style: DesignType.wide(fontSize: 15, color: color),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          key: ValueKey(own ? 'match-field-own' : 'match-field-opponent'),
          width: size,
          height: size,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: own && logo == null ? t.primary : Colors.white,
          ),
          // De rand óver het logo: eronder zou een vullend logo hem bedekken.
          foregroundDecoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AssistjeDesign.ink,
              width: AssistjeDesign.stickerBorder,
            ),
          ),
          alignment: Alignment.center,
          child: logo != null
              ? Padding(
                  padding: EdgeInsets.all(logoFills ? 0 : 11),
                  child: NetworkLogo(
                    logo,
                    fit: logoFills ? BoxFit.cover : BoxFit.contain,
                    width: double.infinity,
                    height: double.infinity,
                    fallback: initials(AssistjeDesign.ink),
                  ),
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: initials(own ? t.primaryContrast : AssistjeDesign.ink),
                ),
        ),
        const SizedBox(height: 6),
        // De naam groeit tot 1,6× mee: groter breekt hij midden in een
        // woord ("ARNH/EMIA"). Hij staat ook voluit in de titelbalk.
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.6,
          child: Text(
            name.toUpperCase(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: DesignType.cond(
              fontSize: 12,
              color: AssistjeDesign.ink,
              height: 1.15,
              letterSpacing: 0.72,
            ),
          ),
        ),
      ],
    );
  }
}
