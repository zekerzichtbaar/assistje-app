import 'package:assistje/features/team/application/sport_info.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a synonym is not offered twice, but still has its name', () {
    const sport = SportInfo({
      'positions': {'K': 'Keeper', 'ST': 'Spits', 'GK': 'Keeper'},
    });
    expect(sport.positions.keys, ['K', 'ST']);
    expect(sport.positionLabel('GK'), 'Keeper');
  });
}
