import 'package:assistje/core/shell/app_shell.dart';
import 'package:assistje/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (screen, content) in [(375.0, 375.0), (1024.0, 720.0)]) {
    testWidgets('screen of $screen wide: content $content, in the middle', (
      tester,
    ) async {
      tester.view.physicalSize = Size(screen, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(null),
          home: const PhoneWidth(child: SizedBox.expand(key: Key('content'))),
        ),
      );
      final rect = tester.getRect(find.byKey(const Key('content')));
      expect(rect.width, content);
      expect(rect.center.dx, screen / 2);
    });
  }
}
