import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('een fout bovenaan het formulier komt vanzelf in beeld', (
    tester,
  ) async {
    var failed = false;
    late StateSetter rebuild;
    await tester.pumpWidget(
      MaterialApp(
        home: SingleChildScrollView(
          child: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return Column(
                children: [
                  if (failed) const ScrollIntoView(child: Text('Mislukt')),
                  const SizedBox(height: 2000),
                  const Text('Opslaan'),
                ],
              );
            },
          ),
        ),
      ),
    );
    await tester.drag(find.byType(Scrollable), const Offset(0, -3000));
    await tester.pump();
    rebuild(() => failed = true);
    await tester.pumpAndSettle();
    expect(find.text('Mislukt').hitTestable(), findsOneWidget);
  });
}
