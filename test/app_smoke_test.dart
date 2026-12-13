import 'package:assistje/app.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/api_fixtures.dart';
import 'helpers/pump.dart';
import 'helpers/shell.dart';
import 'helpers/test_app.dart';

void main() {
  testWidgets('verse start zonder token toont het inlogscherm', (tester) async {
    final backend = TestBackend();
    await backend.init();

    await tester.pumpWidget(
      ProviderScope(
        overrides: backend.overrides,
        retry: (_, _) => null,
        child: const AssistjeApp(),
      ),
    );
    await pumpUntilFound(tester, find.text('Log in bij je team'));

    expect(find.text('Stuur mij een code'), findsOneWidget);
    expect(backend.http.requests, isEmpty);
  });

  testWidgets('ingelogd: tabshell, thema, Nederlandse copy en themawissel', (
    tester,
  ) async {
    final backend = TestBackend(token: '12|abc');
    await backend.init();
    backend.http.on('GET /me', 200, ApiFixtures.meResponse());

    await tester.pumpWidget(
      ProviderScope(
        overrides: backend.overrides,
        retry: (_, _) => null,
        child: const AssistjeApp(),
      ),
    );
    await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));

    // Na inloggen: de Agenda-tab.
    expect(find.text('Agenda'), findsWidgets);
    expect(find.text('Meer'), findsOneWidget);

    await openProfile(tester);
    final themeGroup = find.byKey(const ValueKey('profile-theme'));
    expect(themeGroup, findsOneWidget);

    final context = tester.element(themeGroup);
    expect(Theme.of(context).extension<AssistjeTokens>(), isNotNull);
    expect(Theme.of(context).colorScheme.primary, const Color(0xFF006837));

    // De themakeuze: segmenten in hoofdletters.
    await tester.tap(find.text('DONKER'));
    await tester.pumpAndSettle();

    final darkContext = tester.element(themeGroup);
    expect(Theme.of(darkContext).brightness, Brightness.dark);
    expect(Theme.of(darkContext).colorScheme.primary, const Color(0xFF13EC86));
    expect(backend.prefs.getString(ThemeModeNotifier.storageKey), 'dark');
  });
}
