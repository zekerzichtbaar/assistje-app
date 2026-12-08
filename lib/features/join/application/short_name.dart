/// "Jeroen Bakker" → "Jeroen B.", zoals de teamlink namen toont (vogels3
/// `App\Support\ShortName`; houd die twee gelijk). Zo herkent het
/// aanmeldscherm een ingetypte volledige naam in de verkorte lijst.
String shortName(String name) {
  final parts = name.trim().split(RegExp(r'\s+'))
    ..removeWhere((p) => p.isEmpty);
  if (parts.length < 2) return parts.isEmpty ? '' : parts.first;
  return '${parts.first} ${parts.last.substring(0, 1).toUpperCase()}.';
}
