import 'package:flutter/material.dart';

import '../theme/assistje_design.dart';

/// De ploegnaam onder een rondje op het lichte veld (agenda, wedstrijddetail
/// en live): cond 12 in hoofdletters op precies één regel, zodat de rondjes
/// van beide ploegen altijd op gelijke hoogte staan.
///
/// Past de naam niet, dan krimpt hij eerst tot [_minShrink]. Daarna kort hij
/// af, maar het teamnummer blijft staan: "HOOGLANDERV… 2", want zonder weet
/// je niet welk team het is. VoiceOver leest altijd de hele naam.
class TeamNameLine extends StatelessWidget {
  const TeamNameLine(this.name, {super.key});

  final String name;

  static const double _minShrink = 0.8;

  /// Grote tekst groeit tot hier mee; daarboven bleef er van een naam in de
  /// smalle kolom naast het bordje te weinig over.
  static const double _maxScale = 1.6;

  /// "VALLEIVOGELS 3" of "BEEK VOORUIT JO12-4": de naam en zijn teamnummer.
  static final RegExp _numbered = RegExp(r'^(.*\S)\s+(\S{0,6}\d\S{0,2})$');

  static TextStyle _style(double shrink) => DesignType.cond(
    fontSize: 12 * shrink,
    color: AssistjeDesign.ink,
    height: 1.15,
    letterSpacing: 12 * 0.06 * shrink,
  );

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxScale,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final (text, shrink) = _fit(
            name.trim().toUpperCase(),
            constraints.maxWidth,
            MediaQuery.textScalerOf(context),
            Directionality.of(context),
          );
          // De regel houdt de hoogte van 12, ook als de letters krimpen:
          // anders zakt het rondje van de ploeg met de langste naam.
          return Text(
            text,
            semanticsLabel: name,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: _style(shrink),
            strutStyle: StrutStyle.fromTextStyle(
              _style(1),
              forceStrutHeight: true,
            ),
          );
        },
      ),
    );
  }

  static (String, double) _fit(
    String text,
    double room,
    TextScaler scaler,
    TextDirection direction,
  ) {
    double width(String value, double shrink) {
      final painter = TextPainter(
        text: TextSpan(text: value, style: _style(shrink)),
        textScaler: scaler,
        textDirection: direction,
        maxLines: 1,
      )..layout();
      final result = painter.width;
      painter.dispose();
      return result;
    }

    // Een halve pixel speling voor afronding.
    final max = room - 0.5;
    final full = width(text, 1);
    if (full <= max) return (text, 1);
    final shrink = max / full * 0.99;
    if (shrink >= _minShrink) return (text, shrink);

    final match = _numbered.firstMatch(text);
    // Geen nummer: gewoon afkappen aan het eind (door [Text]).
    if (match == null) return (text, _minShrink);
    final base = match.group(1)!.characters;
    final number = match.group(2)!;
    for (var keep = base.length - 1; keep > 0; keep--) {
      final cut = '${base.take(keep).toString().trimRight()}… $number';
      if (width(cut, _minShrink) <= max) return (cut, _minShrink);
    }
    return (text, _minShrink);
  }
}
