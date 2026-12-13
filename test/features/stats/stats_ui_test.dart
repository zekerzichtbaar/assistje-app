import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/features/stats/presentation/widgets/stats_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('opkomstkleur: gras ≥ 80, geel ≥ 60, anders perzik', () {
    expect(attendanceStickerColor(100), AssistjeDesign.grass);
    expect(attendanceStickerColor(80), AssistjeDesign.grass);
    expect(attendanceStickerColor(79.6), AssistjeDesign.sun);
    expect(attendanceStickerColor(60), AssistjeDesign.sun);
    expect(attendanceStickerColor(59), AssistjeDesign.peach);
    expect(attendanceStickerColor(0), AssistjeDesign.peach);
  });
}
