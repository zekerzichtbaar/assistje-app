import 'package:flutter/widgets.dart';

import '../../../../core/widgets/widgets.dart';
import '../../data/models/profile_models.dart';

/// Shirt numbers 1–99, as the server allows them.
const _numbers = 99;

/// The wheel with the numbers that are still free, starting at your own (or
/// at 10). Returns `null` when cancelled.
Future<int?> showShirtNumberPicker(
  BuildContext context,
  OwnPlayer player,
) async {
  final taken = player.takenShirtNumbers.toSet()..remove(player.shirtNumber);
  final free = [
    for (var n = 1; n <= _numbers; n++)
      if (!taken.contains(n)) n,
  ];
  if (free.isEmpty) return null;
  final start = free.indexWhere((n) => n >= (player.shirtNumber ?? 10));
  final index = await showAppWheelPicker(
    context: context,
    labels: [for (final n in free) '$n'],
    initialIndex: start < 0 ? free.length - 1 : start,
  );
  return index == null ? null : free[index];
}
