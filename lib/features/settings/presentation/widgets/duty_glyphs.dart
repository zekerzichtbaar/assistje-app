import '../../../../core/widgets/glyph.dart';

/// De sleutels van de iconenkiezer in de nieuwe stijl, in grid-volgorde
/// (`DUTY_ICON_KEYS` in `lib/dutyIcons.tsx`): met "Fries" en "Goal", die
/// alleen als getekend icoon bestaan.
const List<String> nextDutyIconKeys = [
  'Fries',
  'BeerStein',
  'Coffee',
  'ForkKnife',
  'Orange',
  'Cookie',
  'Goal',
  'Flag',
  'SoccerBall',
  'CourtBasketball',
  'Megaphone',
  'TShirt',
  'WashingMachine',
  'Broom',
  'Drop',
  'Trash',
  'Car',
  'Bicycle',
  'Wrench',
  'Toolbox',
  'Key',
  'FirstAidKit',
  'ClipboardText',
  'Calendar',
  'Money',
  'Ticket',
  'Camera',
  'Gift',
  'Cake',
  'Confetti',
  'UsersThree',
];

/// Het getekende icoon van een diensttype (`DUTY_GLYPHS` + `dutyIconFor` op
/// het web). Elke sleutel uit de kiezer heeft er een, en ook de oude
/// emoji-sleutels en de legacy-`duty_type`s landen hier; de rest valt op het
/// klembord (bewust geen vlag: die betekent in een sportapp iets).
GlyphName dutyGlyphFor(String? icon, [String? dutyType]) {
  if (icon != null && icon.isNotEmpty) {
    final emoji = _emoji[icon];
    if (emoji != null) return emoji;
    final glyph = _glyphs[_normalize(icon)];
    if (glyph != null) return glyph;
    return GlyphName.clipboard;
  }
  return _legacy[_normalize(dutyType)] ?? GlyphName.clipboard;
}

String? _normalize(String? value) {
  if (value == null || value.isEmpty) return null;
  return value.replaceAll(RegExp(r'[-_\s]'), '').toLowerCase();
}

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

/// Oude emoji-sleutels uit de tijd vóór de kiezer. Kantine is meer dan
/// bier; terreindienst gaat over doelen en vlaggen, niet over vegen.
const Map<String, GlyphName> _emoji = {
  '🍺': GlyphName.fries,
  '🧹': GlyphName.goal,
  '🧺': GlyphName.shirt,
  '👕': GlyphName.shirt,
  '🚩': GlyphName.flag,
  '☕': GlyphName.coffee,
  '🚗': GlyphName.car,
};

/// Rijen zonder icoon: hun `duty_type` (canteen/field/wash), net als de
/// emoji's die daar vroeger bij hoorden.
const Map<String?, GlyphName> _legacy = {
  'canteen': GlyphName.fries,
  'field': GlyphName.goal,
  'wash': GlyphName.shirt,
  'laundry': GlyphName.shirt,
};
