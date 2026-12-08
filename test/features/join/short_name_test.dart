import 'package:assistje/features/join/application/short_name.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('verkort zoals de teamlink (vogels3 ShortName)', () {
    expect(shortName('Jeroen van der Bakker'), 'Jeroen B.');
    expect(shortName('  linda   de lange '), 'linda L.');
    expect(shortName('Cher'), 'Cher');
    expect(shortName(''), '');
  });
}
