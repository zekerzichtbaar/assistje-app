import 'dart:async';

import 'package:assistje/core/deep_links/deep_link_handler.dart';
import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/widgets/app_sheet.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Een tik op een melding terwijl er iets over het scherm ligt.
void main() {
  late GoRouter router;
  NavigatorState root() => router.routerDelegate.navigatorKey.currentState!;
  String path() => router.state.uri.path;
  final question = find.text('Wijzigingen weggooien?');

  /// A form with something filled in.
  SheetGuard filled() => SheetGuard()..unsaved = () => true;
  Widget screen(String name, [SheetGuard? guard]) => guard == null
      ? Text(name)
      : LeaveGuard(
          guard: guard,
          unsaved: true,
          fallback: '/agenda',
          child: Text(name),
        );

  Future<void> pump(WidgetTester tester, {SheetGuard? settings}) async {
    router = GoRouter(
      initialLocation: '/savings',
      routes: [
        // One shell, as in the app: its page stays, so the router keeps what
        // lies on top of it open.
        ShellRoute(
          builder: (_, _, child) => child,
          routes: [
            for (final path in ['savings', 'agenda', 'fines'])
              GoRoute(path: '/$path', builder: (_, _) => Text(path)),
            GoRoute(
              path: '/settings',
              builder: (_, _) => screen('settings', settings),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.light(null),
        locale: const Locale('nl'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// A screen without a route of its own, as the savings form is.
  Future<void> push(
    WidgetTester tester,
    String name, [
    SheetGuard? guard,
  ]) async {
    unawaited(
      root().push(MaterialPageRoute<void>(builder: (_) => screen(name, guard))),
    );
    await tester.pumpAndSettle();
  }

  Future<({Future<Object?> closed})> sheet(
    WidgetTester tester,
    String name, [
    SheetGuard? guard,
  ]) async {
    final result = showAppSheet<Object?>(
      context: root().context,
      guard: guard,
      builder: (_) => Text(name),
    );
    await tester.pumpAndSettle();
    return (closed: result);
  }

  Future<void> link(WidgetTester tester, [String to = '/agenda']) async {
    unawaited(openOnTop(router, to));
    await tester.pumpAndSettle();
  }

  Future<void> answer(WidgetTester tester, {required bool discard}) async {
    await tester.tap(
      find.byKey(ValueKey(discard ? 'sheet-discard-ok' : 'sheet-discard-back')),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('het scherm van de melding komt in beeld', (tester) async {
    await pump(tester);
    await push(tester, 'pot');
    await sheet(tester, 'formulier', SheetGuard());
    await link(tester);
    expect(question, findsNothing);
    expect(find.text('pot'), findsNothing);
    expect(find.text('formulier'), findsNothing);
    expect(find.text('agenda').hitTestable(), findsOneWidget);
  });

  // Every kind of form there is: a sheet, a screen on top without a route of
  // its own, and a screen of the router.
  final kinds = <String, Future<void> Function(WidgetTester)>{
    'venster': (tester) async {
      await pump(tester);
      await push(tester, 'pot');
      await sheet(tester, 'formulier', filled());
    },
    'los scherm': (tester) async {
      await pump(tester);
      await push(tester, 'formulier', filled());
    },
    'scherm': (tester) async {
      await pump(tester, settings: filled());
      unawaited(router.push('/settings'));
      await tester.pumpAndSettle();
    },
    'scherm via een link': (tester) async {
      await pump(tester, settings: filled());
      router.go('/settings');
      await tester.pumpAndSettle();
    },
  };
  for (final MapEntry(key: kind, value: open) in kinds.entries) {
    testWidgets('$kind half ingevuld: verder invullen laat alles staan, '
        'weggooien opent de melding', (tester) async {
      await open(tester);
      final before = path();
      final form = kind.startsWith('scherm') ? 'settings' : 'formulier';

      // Twice: the second link must still ask and work.
      for (var i = 0; i < 2; i++) {
        await link(tester);
        expect(question, findsOneWidget);
        expect(path(), before);
        await answer(tester, discard: false);
        expect(question, findsNothing);
        expect(find.text(form).hitTestable(), findsOneWidget);
        expect(path(), before);
      }

      await link(tester);
      await answer(tester, discard: true);
      expect(find.text(form), findsNothing);
      expect(question, findsNothing);
      expect(path(), '/agenda');
      expect(find.text('agenda').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('een venster boven een formulier blijft ook staan', (
    tester,
  ) async {
    await pump(tester);
    await sheet(tester, 'formulier', filled());
    await sheet(tester, 'kiezer');
    await link(tester);
    await answer(tester, discard: false);
    expect(find.text('kiezer').hitTestable(), findsOneWidget);

    await link(tester);
    await answer(tester, discard: true);
    expect(find.text('kiezer'), findsNothing);
    expect(find.text('formulier'), findsNothing);
    expect(path(), '/agenda');
  });

  testWidgets('twee formulieren boven elkaar: elk zijn eigen vraag', (
    tester,
  ) async {
    await pump(tester);
    await sheet(tester, 'onder', filled());
    await sheet(tester, 'boven', filled());
    await link(tester);
    await answer(tester, discard: true);
    expect(find.text('boven'), findsNothing);
    expect(question, findsOneWidget);
    expect(path(), '/savings');
    await answer(tester, discard: false);
    expect(find.text('onder').hitTestable(), findsOneWidget);
    expect(path(), '/savings');
  });

  testWidgets('de vraag staat er al: dat antwoord geldt ook voor de melding', (
    tester,
  ) async {
    await pump(tester);
    final (:closed) = await sheet(tester, 'formulier', filled());
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await link(tester);
    expect(question, findsOneWidget);
    await answer(tester, discard: true);
    expect(await closed, isNull);
    expect(path(), '/agenda');
    expect(root().canPop(), isFalse);
  });

  testWidgets('net aan het opslaan: het formulier sluit als bewaard, dan pas '
      'de melding', (tester) async {
    await pump(tester);
    final (:closed) = await sheet(tester, 'formulier', filled());
    await link(tester);
    expect(question, findsOneWidget);
    // The form is done and closes what is on top: the question.
    root().pop('bewaard');
    await tester.pumpAndSettle();
    expect(await closed, 'bewaard');
    expect(find.text('formulier'), findsNothing);
    expect(path(), '/agenda');
  });

  testWidgets('net aan het opslaan, op een scherm', (tester) async {
    await pump(tester, settings: filled());
    final closed = router.push<Object?>('/settings');
    await tester.pumpAndSettle();
    await link(tester);
    router.pop('bewaard');
    await tester.pumpAndSettle();
    expect(await closed, 'bewaard');
    expect(path(), '/agenda');
  });

  testWidgets('verdwijnt het scherm onder de vraag, dan loopt niets vast', (
    tester,
  ) async {
    await pump(tester, settings: filled());
    unawaited(router.push('/settings'));
    await tester.pumpAndSettle();
    var done = false;
    unawaited(openOnTop(router, '/agenda').then((_) => done = true));
    await tester.pumpAndSettle();
    root().popUntil((route) => route.settings is Page);
    router.go('/savings');
    await tester.pumpAndSettle();
    expect(done, isTrue);
    await link(tester, '/fines');
    expect(find.text('fines').hitTestable(), findsOneWidget);
  });
}
