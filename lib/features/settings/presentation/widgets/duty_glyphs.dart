/// De sleutels van de iconenkiezer, in grid-volgorde
/// (`DUTY_ICON_KEYS` in `lib/dutyIcons.tsx`): met "Fries" en "Goal", die
/// alleen als getekend icoon bestaan. De sleutel wordt op `duty_types.icon`
/// opgeslagen.
final List<String> dutyIconKeys = [..._names.keys];

/// What a screen reader says for icon [key].
String dutyIconName(String key) => _names[key] ?? key;

const Map<String, String> _names = {
  'Fries': 'Friet',
  'BeerStein': 'Bier',
  'Coffee': 'Koffie',
  'ForkKnife': 'Eten',
  'Orange': 'Sinaasappel',
  'Cookie': 'Koekje',
  'Goal': 'Doel',
  'Flag': 'Vlag',
  'SoccerBall': 'Bal',
  'CourtBasketball': 'Veld',
  'Megaphone': 'Megafoon',
  'TShirt': 'Shirt',
  'WashingMachine': 'Wasmachine',
  'Broom': 'Bezem',
  'Drop': 'Druppel',
  'Trash': 'Prullenbak',
  'Car': 'Auto',
  'Bicycle': 'Fiets',
  'Wrench': 'Steeksleutel',
  'Toolbox': 'Gereedschapskist',
  'Key': 'Sleutel',
  'FirstAidKit': 'EHBO-koffer',
  'ClipboardText': 'Klembord',
  'Calendar': 'Kalender',
  'Money': 'Geld',
  'Ticket': 'Kaartje',
  'Camera': 'Camera',
  'Gift': 'Cadeau',
  'Cake': 'Taart',
  'Confetti': 'Confetti',
  'UsersThree': 'Groep mensen',
};
