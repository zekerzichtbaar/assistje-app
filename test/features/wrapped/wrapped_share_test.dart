import 'dart:convert';

import 'package:assistje/features/wrapped/data/wrapped_share.dart';
import 'package:flutter_test/flutter_test.dart';

/// Het contract met vogels3 `resources/js/lib/shareImage.ts`.
void main() {
  final png = [137, 80, 78, 71];

  test('leest naam, mime, titel en de bytes', () {
    final request = WrappedShareRequest.tryParse(
      jsonEncode({
        'name': 'jouw-seizoen.png',
        'mime': 'image/png',
        'data': base64Encode(png),
        'title': 'Jouw winterstop',
      }),
    );

    expect(request?.name, 'jouw-seizoen.png');
    expect(request?.mime, 'image/png');
    expect(request?.title, 'Jouw winterstop');
    expect(request?.bytes, png);
  });

  test('vult een ontbrekende naam en een vreemd mime-type in', () {
    final request = WrappedShareRequest.tryParse(
      jsonEncode({'data': base64Encode(png), 'mime': 'text/html'}),
    );

    expect(request?.name, 'jouw-seizoen.png');
    expect(request?.mime, 'image/png');
    expect(request?.title, isNull);
  });

  test('geen plaatje of geen JSON: niets delen', () {
    expect(WrappedShareRequest.tryParse('hallo'), isNull);
    expect(WrappedShareRequest.tryParse(jsonEncode({'name': 'x'})), isNull);
    expect(WrappedShareRequest.tryParse(jsonEncode({'data': '%%%'})), isNull);
  });
}
