import 'package:assistje/core/widgets/network_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('herkent een SVG aan het pad, ook met een query erachter', () {
    expect(
      NetworkLogo.isSvg('https://x.nl/storage/teams/1/logo-ab.svg'),
      isTrue,
    );
    expect(
      NetworkLogo.isSvg('https://x.nl/storage/teams/1/logo.SVG?v=3'),
      isTrue,
    );
    expect(NetworkLogo.isSvg('https://x.nl/storage/clubs/vv.png'), isFalse);
    expect(
      NetworkLogo.isSvg('https://x.nl/api/v1/app-icons/1/logo.png'),
      isFalse,
    );
  });

  testWidgets('een SVG-logo via flutter_svg, de rest via Image.network', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            SizedBox.square(
              dimension: 40,
              child: NetworkLogo('https://x.nl/storage/teams/1/logo-ab.svg'),
            ),
            SizedBox.square(
              dimension: 40,
              child: NetworkLogo('https://x.nl/storage/clubs/vv.png'),
            ),
          ],
        ),
      ),
    );
    expect(find.byType(SvgPicture), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });
}
