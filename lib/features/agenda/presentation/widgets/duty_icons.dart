import 'package:flutter/widgets.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../../core/theme/assistje_design.dart';
import '../../../../core/widgets/glyph.dart';

/// Het icoon van een diensttype (`duty_types.icon`), als duotone.
///
/// De PWA slaat de Phosphor-componentnaam op (`TShirt`), de API-voorbeelden
/// tonen kebab-case (`t-shirt`); beide worden hier genormaliseerd. Legacy-rijen
/// zonder icoon vallen terug op hun `duty_type` (canteen/field/wash), en al het
/// andere op een kalender.
IconData dutyIconFor(String? icon, [String? dutyType]) {
  final key = _normalize(icon) ?? _legacy[_normalize(dutyType)];
  return _icons[key] ?? PhosphorIconsDuotone.calendar;
}

String? _normalize(String? value) {
  if (value == null || value.isEmpty) return null;
  return value.replaceAll(RegExp(r'[-_\s]'), '').toLowerCase();
}

const Map<String?, String> _legacy = {
  'canteen': 'beerstein',
  'field': 'flag',
  'wash': 'tshirt',
  'laundry': 'tshirt',
};

final Map<String, IconData> _icons = {
  'beerstein': PhosphorIconsDuotone.beerStein,
  'coffee': PhosphorIconsDuotone.coffee,
  'forkknife': PhosphorIconsDuotone.forkKnife,
  'orange': PhosphorIconsDuotone.orange,
  'cookie': PhosphorIconsDuotone.cookie,
  'flag': PhosphorIconsDuotone.flag,
  'soccerball': PhosphorIconsDuotone.soccerBall,
  'courtbasketball': PhosphorIconsDuotone.courtBasketball,
  'megaphone': PhosphorIconsDuotone.megaphone,
  'tshirt': PhosphorIconsDuotone.tShirt,
  'washingmachine': PhosphorIconsDuotone.washingMachine,
  'broom': PhosphorIconsDuotone.broom,
  'drop': PhosphorIconsDuotone.drop,
  'trash': PhosphorIconsDuotone.trash,
  'car': PhosphorIconsDuotone.car,
  'bicycle': PhosphorIconsDuotone.bicycle,
  'firstaidkit': PhosphorIconsDuotone.firstAidKit,
  'key': PhosphorIconsDuotone.key,
  'money': PhosphorIconsDuotone.money,
  'ticket': PhosphorIconsDuotone.ticket,
  'toolbox': PhosphorIconsDuotone.toolbox,
  'wrench': PhosphorIconsDuotone.wrench,
  'usersthree': PhosphorIconsDuotone.usersThree,
  'clipboardtext': PhosphorIconsDuotone.clipboardText,
  'camera': PhosphorIconsDuotone.camera,
  'gift': PhosphorIconsDuotone.gift,
  'cake': PhosphorIconsDuotone.cake,
  'confetti': PhosphorIconsDuotone.confetti,
  'calendar': PhosphorIconsDuotone.calendar,
};

/// Het getekende icoon van een diensttype in de nieuwe stijl (`DUTY_GLYPHS`
/// in vogels3 `resources/js/lib/dutyIcons.tsx`). Elke sleutel uit de picker
/// heeft er een, ook de oude emoji-sleutels; een onbekende sleutel valt op
/// het getekende klembord. Zonder icoon beslist het oude `duty_type`
/// (`LEGACY_DUTY_ICON`), en anders ook het klembord.
GlyphName dutyGlyphFor(String? icon, [String? dutyType]) {
  final emoji = _emojiGlyphs[icon];
  if (emoji != null) return emoji;
  final key = _normalize(icon) ?? _legacy[_normalize(dutyType)];
  return _glyphs[key] ?? GlyphName.clipboard;
}

/// Oude emoji-sleutels uit de tijd vóór de picker. Kantine is meer dan bier
/// (een biertje is gek bij een jeugdteam), terreindienst gaat over doelen.
const Map<String, GlyphName> _emojiGlyphs = {
  '🍺': GlyphName.fries,
  '🧹': GlyphName.goal,
  '🧺': GlyphName.shirt,
  '👕': GlyphName.shirt,
  '🚩': GlyphName.flag,
  '☕': GlyphName.coffee,
  '🚗': GlyphName.car,
};

const Map<String, GlyphName> _glyphs = {
  'beerstein': GlyphName.beer,
  'coffee': GlyphName.coffee,
  'forkknife': GlyphName.food,
  'orange': GlyphName.orange,
  'cookie': GlyphName.cookie,
  'flag': GlyphName.flag,
  'soccerball': GlyphName.football,
  'courtbasketball': GlyphName.court,
  'megaphone': GlyphName.megaphone,
  'tshirt': GlyphName.shirt,
  'washingmachine': GlyphName.shirt,
  'broom': GlyphName.broom,
  'drop': GlyphName.drop,
  'trash': GlyphName.bin,
  'car': GlyphName.car,
  'bicycle': GlyphName.bike,
  'wrench': GlyphName.wrench,
  'toolbox': GlyphName.toolbox,
  'key': GlyphName.key,
  'firstaidkit': GlyphName.injury,
  'clipboardtext': GlyphName.clipboard,
  'calendar': GlyphName.agenda,
  'money': GlyphName.piggy,
  'ticket': GlyphName.ticket,
  'camera': GlyphName.camera,
  'gift': GlyphName.gift,
  'cake': GlyphName.cake,
  'confetti': GlyphName.party,
  'usersthree': GlyphName.team,
  'fries': GlyphName.fries,
  'goal': GlyphName.goal,
};

/// Het icoon van een dienst, per vormgeving: in de nieuwe stijl de getekende
/// [Glyph] (`dutyIconFor` op het web tekent hem 2 px groter dan gevraagd),
/// klassiek het Phosphor-duotone-icoon in [color].
class DutyIcon extends StatelessWidget {
  const DutyIcon({
    super.key,
    required this.icon,
    this.dutyType,
    this.size = 16,
    this.color,
  });

  final String? icon;
  final String? dutyType;
  final double size;

  /// Alleen klassiek; de tekening heeft haar eigen kleuren.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (AssistjeDesign.isNextOf(context)) {
      return Glyph(dutyGlyphFor(icon, dutyType), size: size + 2);
    }
    return PhosphorIcon(dutyIconFor(icon, dutyType), size: size, color: color);
  }
}
