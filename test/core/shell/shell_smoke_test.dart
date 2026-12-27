import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/profile/profile_fixtures.dart';
import '../../helpers/api_fixtures.dart';
import '../../helpers/shell.dart';
import '../../helpers/test_app.dart';

void main() {
  final player = ApiFixtures.membership(
    features: {'stats': true, 'fines': true, 'wheel': true},
    unread: 2,
  );
  final trainer = ApiFixtures.membership(
    teamId: 9,
    name: 'Zwaluwen VR1',
    role: 'trainer',
    features: {'stats': true},
    hasPoule: true,
  );

  testWidgets('landt op de agenda; tabs wisselen en onthouden', (tester) async {
    final (container, _) = await pumpSignedIn(tester, teams: [player]);
    final router = container.read(routerProvider);

    expect(router.state.uri.path, '/agenda');
    expect(find.byKey(const Key('agenda-title')).hitTestable(), findsOneWidget);
    expect(find.byKey(const Key('tab-pill')), findsOneWidget);
    expect(find.byKey(const Key('shell-home')), findsOneWidget);

    await tester.tap(find.byKey(const Key('tab-stats')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/stats');
    expect(currentTitle(tester), 'Statistieken');

    await tester.tap(find.byKey(const Key('tab-hallOfFame')));
    await tester.pumpAndSettle();
    expect(currentTitle(tester), 'Ranking');

    await tester.tap(find.byKey(const Key('tab-more')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/more');

    // Profiel duwt binnen de Meer-tab: de tabbalk blijft staan.
    await tester.tap(find.byKey(const ValueKey('menu-profile')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/profile');
    expect(find.byKey(const ValueKey('profile-theme')), findsOneWidget);
    expect(find.byKey(const Key('tab-more')).hitTestable(), findsOneWidget);
    await tester.tap(find.byKey(const Key('shell-back')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/more');

    await tester.tap(find.byKey(const Key('tab-agenda')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('agenda-title')).hitTestable(), findsOneWidget);
  });

  testWidgets('bel met badge opent meldingen; terug-pil gaat terug', (
    tester,
  ) async {
    final (container, _) = await pumpSignedIn(tester, teams: [player]);
    final router = container.read(routerProvider);

    expect(
      find.descendant(
        of: find.byKey(const Key('shell-bell-badge')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('shell-bell')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/notifications');
    expect(currentTitle(tester), 'Meldingen');
    expect(find.byKey(const Key('shell-back')), findsOneWidget);

    await tester.tap(find.byKey(const Key('shell-back')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/agenda');
    expect(find.byKey(const Key('shell-home')), findsOneWidget);
  });

  testWidgets('Meer-tab toont alleen wat geen tab heeft en duwt het scherm', (
    tester,
  ) async {
    final (container, _) = await pumpSignedIn(tester, teams: [player]);
    final router = container.read(routerProvider);

    await openMenu(tester);
    expect(find.text('Sam de Vries'), findsOneWidget);
    expect(find.byKey(const ValueKey('menu-wheel')), findsOneWidget);
    // Agenda, Stats en Ranking zitten al in de tabbalk.
    expect(find.byKey(const ValueKey('menu-agenda')), findsNothing);
    expect(find.byKey(const ValueKey('menu-stats')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('menu-wheel')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/wheel');
    expect(currentTitle(tester), 'Radje');

    await tester.tap(find.byKey(const Key('shell-back')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/more');
  });

  testWidgets('teamwissel op de Meer-tab wisselt team, kleur en tabs', (
    tester,
  ) async {
    final (container, backend) = await pumpSignedIn(
      tester,
      teams: [player, trainer],
    );
    final router = container.read(routerProvider);
    expect(find.byKey(const Key('tab-poule')), findsNothing);

    await openMenu(tester);
    expect(find.text('Wissel van team'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('team-9')));
    await tester.pumpAndSettle();

    expect(container.read(currentMembershipProvider)?.team.id, 9);
    expect(backend.prefs.getInt('current_team_id'), 9);
    expect(router.state.uri.path, '/agenda');
    expect(find.byKey(const Key('tab-poule')), findsOneWidget);
    expect(find.byKey(const Key('menu-team')), findsNothing);

    await openMenu(tester);
    expect(find.byKey(const Key('menu-players')), findsOneWidget);
  });

  testWidgets('teamwissel: een ouder ziet per team welk kind er speelt', (
    tester,
  ) async {
    await pumpSignedIn(
      tester,
      teams: [
        {...player, 'player_name': 'Sam'},
        {...trainer, 'player_name': 'Kim'},
      ],
    );
    await openMenu(tester);
    expect(find.textContaining('· Sam'), findsOneWidget);
    expect(find.textContaining('· Kim'), findsOneWidget);
  });

  testWidgets(
    'route-guard: verboden pad → agenda; diep pad → terug naar ouder',
    (tester) async {
      final (container, _) = await pumpSignedIn(tester, teams: [player]);
      final router = container.read(routerProvider);

      router.go('/settings');
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/agenda');

      router.go('/poule');
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/agenda');

      router.go('/');
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/agenda');

      router.go('/events/7/lineup');
      await tester.pumpAndSettle();
      expect(currentTitle(tester), 'Opstelling');
      await tester.tap(find.byKey(const Key('shell-back')));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/events/7');
      expect(currentTitle(tester), 'Activiteit');
      await tester.tap(find.byKey(const Key('shell-back')));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/agenda');
    },
  );

  testWidgets(
    'systeem-terug na een deep link gaat naar de ouder, niet de app uit',
    (tester) async {
      final (container, _) = await pumpSignedIn(tester, teams: [player]);
      final router = container.read(routerProvider);

      // Zoals DeepLinkHandler: go(), dus niets om te poppen.
      router.go('/events/7');
      await tester.pumpAndSettle();
      expect(router.canPop(), isFalse);

      // true = de app heeft terug zelf afgehandeld (Android sluit niet).
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/agenda');

      // Op een tabwortel mag terug de app wel verlaten.
      expect(await tester.binding.handlePopRoute(), isFalse);
    },
  );

  testWidgets(
    'Android weet op elk scherm of terug binnen de app blijft',
    (tester) async {
      // Android 13+ only asks the app about back when the last report said so.
      // handlePopRoute() skips that step, so it cannot catch this (B-042).
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      bool? staysInApp;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
          staysInApp = call.arguments as bool;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final (container, _) = await pumpSignedIn(tester, teams: [player]);
      final router = container.read(routerProvider);

      Future<void> back() async {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }

      Future<void> openDialog({required bool root}) async {
        final screen = tester.element(find.byType(Scaffold).last);
        unawaited(
          showDialog<void>(
            context: screen,
            useRootNavigator: root,
            builder: (_) => const Text('dialog'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('dialog'), findsOneWidget);
      }

      for (final root in ['/agenda', '/more']) {
        router.go(root);
        await tester.pumpAndSettle();
        expect(staysInApp, isFalse, reason: root);
        for (final useRoot in [true, false]) {
          await openDialog(root: useRoot);
          expect(staysInApp, isTrue, reason: 'dialog on $root');
          await back();
          expect(find.text('dialog'), findsNothing);
          expect(staysInApp, isFalse, reason: 'dialog closed on $root');
        }

        for (final path in [
          '/events/7',
          '/events/7/lineup',
          '/profile',
          '/profile/notifications',
          '/diensten',
          '/wheel',
          '/notifications',
        ]) {
          unawaited(router.push<void>(path));
          await tester.pumpAndSettle();
          expect(staysInApp, isTrue, reason: '$path from $root');
          await openDialog(root: true);
          await back();
          expect(router.state.uri.path, path);
          expect(staysInApp, isTrue, reason: 'dialog closed on $path');
          await back();
          expect(router.state.uri.path, isNot(path));

          // Like DeepLinkHandler: nothing to pop.
          router.go(path);
          await tester.pumpAndSettle();
          expect(staysInApp, isTrue, reason: 'deep link $path');

          router.go(root);
          await tester.pumpAndSettle();
        }
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'back on a tab leaves the app, also with a screen open in another tab',
    (tester) async {
      var closed = 0;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemNavigator.pop') closed++;
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final (container, _) = await pumpSignedIn(tester, teams: [player]);
      final router = container.read(routerProvider);

      for (final (tab, screen, other) in [
        ('/more', '/profile', 'Agenda'),
        ('/agenda', '/events/7', 'Meer'),
      ]) {
        router.go(tab);
        await tester.pumpAndSettle();
        unawaited(router.push<void>(screen));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('glass-tab-bar')),
            matching: find.text(other),
          ),
        );
        await tester.pumpAndSettle();
        closed = 0;
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(closed, 1, reason: '$screen open under $other');
        router.go(tab);
        await tester.pumpAndSettle();
      }

      // A link opened in one tab while the other still has a screen open.
      unawaited(router.push<void>('/profile'));
      await tester.pumpAndSettle();
      router.go('/events/7');
      await tester.pumpAndSettle();
      closed = 0;
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/agenda');
      expect(closed, 0);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('uitloggen via de Meer-tab', (tester) async {
    final (_, backend) = await pumpSignedIn(tester, teams: [player]);
    backend.http.on('POST /auth/logout', 204);

    await openMenu(tester);
    await tester.tap(find.byKey(const Key('menu-logout')));
    await tester.pumpAndSettle();
    expect(find.text('Log in bij je team'), findsOneWidget);
    expect(backend.tokens.token, isNull);
  });

  group('uitloggen zonder e-mailadres vraagt eerst', () {
    Future<TestBackend> open(
      WidgetTester tester, {
      String? pendingEmail,
    }) async {
      final me = ApiFixtures.meResponse(teams: [player]);
      final user =
          (me['data'] as Map<String, dynamic>)['user'] as Map<String, dynamic>;
      user['email'] = null;
      user['pending_email'] = pendingEmail;
      // As vogels3 `UserResource` does it: a claimed address counts.
      user['profile_missing'] = {'email': pendingEmail == null};
      final (_, backend) = await pumpSignedIn(
        tester,
        teams: [player],
        setup: (http) => http
          ..on('GET /me', 200, me)
          ..on('POST /auth/logout', 204)
          ..on(
            'GET /teams/3/profile',
            200,
            ProfileFixtures.profile(user: ProfileFixtures.account(email: null)),
          ),
      );
      await openMenu(tester);
      await tester.tap(find.byKey(const Key('menu-logout')));
      await tester.pumpAndSettle();
      return backend;
    }

    testWidgets('wegtikken houdt je ingelogd', (tester) async {
      final backend = await open(tester);
      expect(
        find.text('Zonder e-mailadres kom je niet meer terug'),
        findsOneWidget,
      );
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('logout-anyway')), findsNothing);
      expect(find.byKey(const Key('menu-logout')), findsOneWidget);
      expect(backend.tokens.token, isNotNull);
    });

    testWidgets('adres invullen opent je profiel; daar zet dezelfde vraag de '
        'cursor in het veld', (tester) async {
      final backend = await open(tester);
      await tester.tap(find.byKey(const Key('logout-add-email')));
      await tester.pumpAndSettle();
      final email = find.byKey(const ValueKey('profile-email'));
      expect(email, findsOneWidget);

      final logout = find.byKey(const Key('logout'));
      await Scrollable.ensureVisible(tester.element(logout), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(logout);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('logout-add-email')));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(email).focusNode!.hasFocus, isTrue);
      expect(backend.tokens.token, isNotNull);
    });

    testWidgets('toch uitloggen', (tester) async {
      final backend = await open(tester);
      await tester.tap(find.byKey(const Key('logout-anyway')));
      await tester.pumpAndSettle();
      expect(find.text('Log in bij je team'), findsOneWidget);
      expect(backend.tokens.token, isNull);
    });

    testWidgets('een adres dat nog bevestigd moet worden is genoeg', (
      tester,
    ) async {
      final backend = await open(tester, pendingEmail: 'sam@example.com');
      expect(find.text('Log in bij je team'), findsOneWidget);
      expect(backend.tokens.token, isNull);
    });
  });

  testWidgets('iPad: de inhoud blijft in het midden, niet uitgerekt', (
    tester,
  ) async {
    await pumpSignedIn(tester, teams: [player]);
    double left() => tester.getRect(find.byKey(const Key('shell-home'))).left;
    // Phone and small tablet: the full width.
    tester.view.physicalSize = const Size(2100, 4200);
    await tester.pumpAndSettle();
    expect(left(), lessThan(40));

    tester.view.physicalSize = const Size(3540, 2460);
    await tester.pumpAndSettle();
    expect(left(), greaterThan(200));
  });
}
