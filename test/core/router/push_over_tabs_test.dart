import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/event/event_fixtures.dart';
import '../../helpers/api_fixtures.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';

/// A screen inside the tabs opened from a screen on top of the tabs (inbox,
/// "Aan de slag", spaarpot): the tab shell may not end up in the stack twice.
void main() {
  for (final cover in [AppRoutes.notifications, AppRoutes.onboarding]) {
    testWidgets('event openen vanaf $cover en weer terug', (tester) async {
      final (container, _) = await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership(role: 'trainer', onboardingOpen: true)],
        setup: (http) => http.on(
          'GET /teams/3/events/412',
          200,
          EventFixtures.eventDetail(),
        ),
      );
      final router = container.read(routerProvider);
      unawaited(router.push(cover));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(router.state.uri.path, cover);

      unawaited(router.push(AppRoutes.event(412)));
      await pumpUntilFound(
        tester,
        find.byKey(const ValueKey('event-detail-screen')),
      );
      expect(tester.takeException(), isNull);

      await tester.pump(const Duration(seconds: 1));
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(seconds: 1));
      expect(router.state.uri.path, AppRoutes.agenda);
    });
  }

  testWidgets('agenda en profiel openen over een gepusht scherm heen', (
    tester,
  ) async {
    final (container, _) = await pumpSignedIn(
      tester,
      teams: [ApiFixtures.membership(onboardingOpen: true)],
    );
    final router = container.read(routerProvider);
    for (final path in [AppRoutes.agenda, AppRoutes.profile]) {
      unawaited(router.push(AppRoutes.notifications));
      await tester.pump(const Duration(seconds: 1));
      unawaited(router.push(path));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(router.state.uri.path, path);
    }
    await tester.pump(const Duration(seconds: 10)); // last timers
  });
}
