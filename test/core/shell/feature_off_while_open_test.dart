import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/shell.dart';

/// Someone else switches a feature off while you are looking at it: the tab
/// goes, and you end up on the agenda instead of on an error.
void main() {
  for (final path in [AppRoutes.stats, AppRoutes.hallOfFame]) {
    testWidgets('statistieken uit terwijl $path openstaat', (tester) async {
      final (container, backend) = await pumpSignedIn(
        tester,
        teams: [
          ApiFixtures.membership(features: {'stats': true}),
        ],
      );
      final router = container.read(routerProvider)..go(path);
      await tester.pumpAndSettle();
      expect(router.state.uri.path, path);

      backend.http.on(
        'GET /me',
        200,
        ApiFixtures.meResponse(
          teams: [
            ApiFixtures.membership(features: {'stats': false}),
          ],
        ),
      );
      container.invalidate(meProvider);
      await tester.pumpAndSettle();

      expect(router.state.uri.path, AppRoutes.home);
      expect(find.byKey(const Key('tab-stats')), findsNothing);
      expect(find.byKey(const Key('tab-hallOfFame')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
