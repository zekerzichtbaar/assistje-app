import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/notifications/presentation/widgets/notification_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/flat_card.dart';
import '../../helpers/shell.dart';
import 'notification_fixtures.dart';

const _list = 'GET /teams/3/notifications';
const _prefs = 'GET /notification-preferences';
const _patch = 'PATCH /notification-preferences';
const _id = NotificationFixtures.lineupId;

Future<void> _open(
  WidgetTester tester,
  String location, {
  required void Function(FakeHttpAdapter http) setup,
  bool hasPoule = false,
}) async {
  final (container, _) = await pumpSignedIn(
    tester,
    teams: [ApiFixtures.membership(unread: 2, hasPoule: hasPoule)],
    setup: setup,
  );
  container.read(routerProvider).go(location);
  await tester.pumpAndSettle();
}

/// De schermacties staan in de topbar onder de ⋯.
Future<void> _openActions(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('shell-actions')));
  await tester.pumpAndSettle();
}

void main() {
  group('Meldingen', () {
    testWidgets('lijst: ongelezen gemarkeerd, telling, alles gelezen', (
      tester,
    ) async {
      late FakeHttpAdapter api;
      await _open(
        tester,
        AppRoutes.notifications,
        setup: (http) {
          api = http;
          http.on(
            _list,
            200,
            NotificationFixtures.page(
              items: [
                NotificationFixtures.notification(),
                NotificationFixtures.notification(
                  id: 'old',
                  title: 'Oude melding',
                  read: true,
                ),
              ],
            ),
          );
          http.on(
            'POST /teams/3/notifications/read-all',
            200,
            NotificationFixtures.readAllResponse(marked: 1),
          );
        },
      );

      expect(find.text('Meldingen'), findsOneWidget);
      expect(find.text('De opstelling is bekend'), findsOneWidget);
      expect(find.text('Oude melding'), findsOneWidget);
      // Licht: een geel labeltje in hoofdletters (bord Meldingen).
      expect(find.text('1 ONGELEZEN'), findsOneWidget);
      expect(find.byKey(const ValueKey('notification-unread-$_id')), findsOne);
      expect(
        find.byKey(const ValueKey('notification-unread-old')),
        findsNothing,
      );
      expect(
        api.requestsTo(_list).single.options.uri.queryParameters['page'],
        '1',
      );

      await _openActions(tester);
      await tester.tap(find.byKey(const ValueKey('notifications-read-all')));
      await tester.pumpAndSettle();
      expect(
        api.requestsTo('POST /teams/3/notifications/read-all'),
        hasLength(1),
      );
      expect(
        find.byKey(const ValueKey('notification-unread-$_id')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('notifications-read-all')),
        findsNothing,
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    testWidgets('opnieuw openen haalt de lijst op; bel en lijst gelijk', (
      tester,
    ) async {
      final (container, backend) = await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership(unread: 1)],
        setup: (http) => http.on(_list, 200, NotificationFixtures.page()),
      );
      await tester.pumpAndSettle();
      final bell = find.byKey(const Key('shell-bell'));
      await tester.tap(bell);
      await tester.pumpAndSettle();
      expect(find.text('Nieuw bericht'), findsNothing);
      container.read(routerProvider).pop();
      await tester.pumpAndSettle();

      backend.http
        ..on(
          _list,
          200,
          NotificationFixtures.page(
            items: [
              NotificationFixtures.notification(
                id: 'new',
                title: 'Nieuw bericht',
              ),
              NotificationFixtures.notification(),
            ],
          ),
        )
        ..on(
          'GET /me',
          200,
          ApiFixtures.meResponse(teams: [ApiFixtures.membership(unread: 2)]),
        );
      await tester.tap(bell);
      await tester.pump();
      // De oude lijst staat er meteen, zonder laadscherm.
      expect(find.byType(NotificationsSkeleton), findsNothing);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Nieuw bericht')).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const ValueKey('notification-$_id'))).dy,
        ),
      );
      expect(find.text('2 ONGELEZEN'), findsOneWidget);
      expect(
        container.read(currentMembershipProvider)?.unreadNotificationsCount,
        2,
      );
    });

    testWidgets('tik: als gelezen en naar de app-route van de url', (
      tester,
    ) async {
      late FakeHttpAdapter api;
      final (container, _) = await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership(unread: 1)],
        setup: (http) {
          api = http;
          http.on(_list, 200, NotificationFixtures.page());
          http.on(
            'POST /teams/3/notifications/$_id/read',
            200,
            NotificationFixtures.readResponse(unread: 0),
          );
        },
      );
      final router = container.read(routerProvider);
      router.go(AppRoutes.notifications);
      await tester.pumpAndSettle();

      await tester.tap(find.text('De opstelling is bekend'));
      await tester.pumpAndSettle();

      expect(
        api.requestsTo('POST /teams/3/notifications/$_id/read'),
        hasLength(1),
      );
      expect(router.state.uri.path, '/events/123/lineup');
    });

    testWidgets('tik op een link die de app niet kent: blijft in de inbox', (
      tester,
    ) async {
      final (container, _) = await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership()],
        setup: (http) => http.on(
          _list,
          200,
          NotificationFixtures.page(
            items: [
              NotificationFixtures.notification(
                url: '/admin/teams',
                read: true,
              ),
            ],
          ),
        ),
      );
      final router = container.read(routerProvider);
      router.go(AppRoutes.notifications);
      await tester.pumpAndSettle();

      await tester.tap(find.text('De opstelling is bekend'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, AppRoutes.notifications);
    });

    testWidgets('vegen haalt weg (DELETE) met toast', (tester) async {
      late FakeHttpAdapter api;
      await _open(
        tester,
        AppRoutes.notifications,
        setup: (http) {
          api = http;
          http.on(
            _list,
            200,
            NotificationFixtures.page(items: NotificationFixtures.many(2)),
          );
          http.on('DELETE /teams/3/notifications/n-0', 204);
        },
      );

      await tester.fling(find.text('Melding 0'), const Offset(-500, 0), 1500);
      await tester.pumpAndSettle();
      // Na de veeg loopt de DELETE pas na de inklap-animatie.
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(api.requestsTo('DELETE /teams/3/notifications/n-0'), hasLength(1));
      expect(find.text('Melding 0'), findsNothing);
      expect(find.text('Melding 1'), findsOneWidget);
      expect(find.text('Melding verwijderd'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    testWidgets('alles verwijderen: bevestigen, DELETE, lijst leeg', (
      tester,
    ) async {
      late FakeHttpAdapter api;
      await _open(
        tester,
        AppRoutes.notifications,
        setup: (http) {
          api = http;
          http.on(
            _list,
            200,
            NotificationFixtures.page(items: NotificationFixtures.many(2)),
          );
          http.on('DELETE /teams/3/notifications', 204);
        },
      );
      const action = ValueKey('notifications-delete-all');

      // Annuleren laat alles staan.
      await _openActions(tester);
      await tester.tap(find.byKey(action));
      await tester.pumpAndSettle();
      expect(find.text('Alle meldingen verwijderen?'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('notifications-delete-all-cancel')),
      );
      await tester.pumpAndSettle();
      expect(api.requestsTo('DELETE /teams/3/notifications'), isEmpty);
      expect(find.text('Melding 0'), findsOneWidget);

      await _openActions(tester);
      await tester.tap(find.byKey(action));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('notifications-delete-all-ok')),
      );
      await tester.pumpAndSettle();
      expect(api.requestsTo('DELETE /teams/3/notifications'), hasLength(1));
      expect(find.text('Melding 0'), findsNothing);
      expect(find.byKey(const ValueKey('notifications-empty')), findsOne);
      // Lege lijst: geen prullenbak meer.
      expect(find.byKey(action), findsNothing);
    });

    testWidgets('alles verwijderen mislukt: lijst terug met toast', (
      tester,
    ) async {
      await _open(
        tester,
        AppRoutes.notifications,
        setup: (http) {
          http.on(
            _list,
            200,
            NotificationFixtures.page(items: NotificationFixtures.many(2)),
          );
          http.on('DELETE /teams/3/notifications', 403, {
            'message': 'Niet in de demo.',
          });
        },
      );

      await _openActions(tester);
      await tester.tap(find.byKey(const ValueKey('notifications-delete-all')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('notifications-delete-all-ok')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Melding 0'), findsOneWidget);
      expect(find.text('Melding 1'), findsOneWidget);
      expect(find.text('Verwijderen mislukt'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    testWidgets('bijladen via de knop onderaan (?page=2)', (tester) async {
      late FakeHttpAdapter api;
      await _open(
        tester,
        AppRoutes.notifications,
        setup: (http) {
          api = http;
          http.routes[_list] = (request) {
            final page = request.options.uri.queryParameters['page'];
            return FakeResponse(
              200,
              page == '2'
                  ? NotificationFixtures.page(
                      items: NotificationFixtures.many(1, offset: 3),
                      currentPage: 2,
                      lastPage: 2,
                    )
                  : NotificationFixtures.page(
                      items: NotificationFixtures.many(3),
                      lastPage: 2,
                    ),
            );
          };
        },
      );

      // Er komt nog meer: Daan sluit de lijst nog niet af.
      expect(find.byKey(const ValueKey('notifications-daan')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('notifications-more')));
      await tester.pumpAndSettle();
      expect(api.requestsTo(_list), hasLength(2));
      expect(find.text('Melding 3'), findsOneWidget);
      expect(find.byKey(const ValueKey('notifications-more')), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('notifications-daan')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const ValueKey('notifications-daan')), findsOneWidget);
    });

    testWidgets('Daan: "Je bent bij!" alleen als er niets ongelezen is', (
      tester,
    ) async {
      await _open(
        tester,
        AppRoutes.notifications,
        setup: (http) => http.on(
          _list,
          200,
          NotificationFixtures.page(
            items: [NotificationFixtures.notification(read: true)],
          ),
        ),
      );
      final daan = find.byKey(const ValueKey('notifications-daan'));
      expect(daan, findsOneWidget);
      expect(
        find.descendant(
          of: daan,
          matching: find.text('Dat was alles. Je bent bij!'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('notifications-unread-tag')),
        findsNothing,
      );
    });

    testWidgets('Daan blijft bij ongelezen meldingen, met een kloppende zin', (
      tester,
    ) async {
      await _open(
        tester,
        AppRoutes.notifications,
        setup: (http) => http.on(_list, 200, NotificationFixtures.page()),
      );
      final daan = find.byKey(const ValueKey('notifications-daan'));
      expect(find.text('1 ONGELEZEN'), findsOneWidget);
      expect(daan, findsOneWidget);
      expect(
        find.descendant(
          of: daan,
          matching: find.text('Dat was alles. Nog 1 ongelezen.'),
        ),
        findsOneWidget,
      );
      expect(find.text('Dat was alles. Je bent bij!'), findsNothing);
    });

    testWidgets('Daan telt meervoud: nog 2 ongelezen', (tester) async {
      await _open(
        tester,
        AppRoutes.notifications,
        setup: (http) => http.on(
          _list,
          200,
          NotificationFixtures.page(items: NotificationFixtures.many(2)),
        ),
      );
      expect(find.text('Dat was alles. Nog 2 ongelezen.'), findsOneWidget);
      expect(find.text('Dat was alles. Je bent bij!'), findsNothing);
    });

    testWidgets('⋯ → "Meldingen instellen" opent de pushvoorkeuren; terug is '
        'weer de inbox', (tester) async {
      final (container, _) = await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership(unread: 1)],
        setup: (http) => http
          ..on(_list, 200, NotificationFixtures.page())
          ..on(_prefs, 200, NotificationFixtures.preferences()),
      );
      final router = container.read(routerProvider);
      router.go(AppRoutes.notifications);
      await tester.pumpAndSettle();
      // Een vervolgscherm: geen bel rechtsboven, alleen de ⋯ van dit scherm.
      expect(find.byKey(const Key('shell-bell')), findsNothing);

      await _openActions(tester);
      final settings = find.byKey(const ValueKey('notifications-settings'));
      expect(
        find.descendant(
          of: settings,
          matching: find.text('Meldingen instellen'),
        ),
        findsOneWidget,
      );
      await tester.tap(settings);
      await tester.pumpAndSettle();
      expect(router.state.uri.path, AppRoutes.notificationPreferences);

      router.pop();
      await tester.pumpAndSettle();
      expect(router.state.uri.path, AppRoutes.notifications);
      expect(find.text('De opstelling is bekend'), findsOneWidget);
    });

    testWidgets('lege inbox: "Meldingen instellen" staat er nog steeds', (
      tester,
    ) async {
      await _open(
        tester,
        AppRoutes.notifications,
        setup: (http) =>
            http.on(_list, 200, NotificationFixtures.page(items: const [])),
      );
      // De enige actie: als eigen knop in de balk, zonder ⋯-sheet.
      expect(
        find.byKey(const ValueKey('notifications-settings')),
        findsOneWidget,
      );
    });

    testWidgets('leeg', (tester) async {
      await _open(
        tester,
        AppRoutes.notifications,
        setup: (http) =>
            http.on(_list, 200, NotificationFixtures.page(items: const [])),
      );
      expect(find.byKey(const ValueKey('notifications-empty')), findsOneWidget);
      expect(find.text('Geen meldingen'), findsOneWidget);
    });

    testWidgets('fout + opnieuw proberen', (tester) async {
      late FakeHttpAdapter api;
      await _open(
        tester,
        AppRoutes.notifications,
        setup: (http) {
          api = http;
          http.on(_list, 500, {'message': 'Kapot'});
        },
      );
      expect(find.byKey(const ValueKey('notifications-error')), findsOneWidget);

      api.on(_list, 200, NotificationFixtures.page());
      await tester.tap(find.byKey(const ValueKey('notifications-retry')));
      await tester.pumpAndSettle();
      expect(find.text('De opstelling is bekend'), findsOneWidget);
    });
  });

  group('bord Meldingen (licht)', () {
    Finder inTile(String id, Finder matching) => find.descendant(
      of: find.byKey(ValueKey('notification-$id')),
      matching: matching,
    );

    Future<ProviderContainer> openTwo(WidgetTester tester) async {
      final (container, _) = await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership(unread: 1)],
        setup: (http) => http.on(
          _list,
          200,
          NotificationFixtures.page(
            items: [
              NotificationFixtures.notification(),
              NotificationFixtures.notification(
                id: 'old',
                title: 'Oude melding',
                read: true,
              ),
            ],
          ),
        ),
      );
      container.read(routerProvider).go(AppRoutes.notifications);
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('ongelezen: tikbare sticker, plat met inkrand, en groen '
        'stipje; gelezen: plat, halfdoorzichtig, zachte rand', (tester) async {
      await openTwo(tester);

      // Ongelezen: een tikbare stickerkaart met inkrand, zonder schaduw.
      final card = inTile(_id, find.byType(AppCard));
      expect(card, findsOneWidget);
      expectFlatCard(tester, card);
      expect(tester.widget<AppCard>(card).onTap, isNotNull);
      final dot = tester.widget<Container>(
        find.byKey(const ValueKey('notification-unread-$_id')),
      );
      final dotDecoration = dot.decoration! as BoxDecoration;
      expect(dotDecoration.color, AssistjeDesign.grass);
      expect(dotDecoration.shape, BoxShape.circle);
      expect(
        tester.getSize(find.byKey(const ValueKey('notification-unread-$_id'))),
        const Size(12, 12),
      );

      // Gelezen: geen stickerkaart, geen stip, wit op 55 % met inkt op 45 %.
      expect(inTile('old', find.byType(AppCard)), findsNothing);
      final face = tester.widget<Material>(
        inTile('old', find.byKey(const ValueKey('notification-read-face'))),
      );
      expect(face.color, NotificationTile.readFill);
      expect(
        (face.shape! as RoundedRectangleBorder).side.color,
        NotificationTile.readBorder,
      );

      // Het gele labeltje boven de lijst.
      final tag = tester.widget<Container>(
        find.byKey(const ValueKey('notifications-unread-tag')),
      );
      expect((tag.decoration! as BoxDecoration).color, AssistjeDesign.sun);
    });
  });

  group('Pushvoorkeuren', () {
    testWidgets('catalogus op volgorde; poule verborgen zonder poule', (
      tester,
    ) async {
      await _open(
        tester,
        AppRoutes.notificationPreferences,
        setup: (http) =>
            http.on(_prefs, 200, NotificationFixtures.preferences()),
      );
      expect(find.text('Pushmeldingen'), findsOneWidget);
      expect(find.text('Diensten'), findsOneWidget);
      expect(find.text('Uitleg bij Diensten.'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('pref-duty_unavailable')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('pref-poule_results')), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) => w is StickerSwitch && w.key.toString().contains('pref-'),
        ),
        findsNWidgets(16),
      );
    });

    testWidgets('met poule: ook de poule-categorie', (tester) async {
      await _open(
        tester,
        AppRoutes.notificationPreferences,
        hasPoule: true,
        setup: (http) =>
            http.on(_prefs, 200, NotificationFixtures.preferences()),
      );
      expect(find.byKey(const ValueKey('pref-poule_results')), findsOneWidget);
    });

    testWidgets('schakelen stuurt PATCH; fout draait terug', (tester) async {
      late FakeHttpAdapter api;
      await _open(
        tester,
        AppRoutes.notificationPreferences,
        setup: (http) {
          api = http;
          http.on(_prefs, 200, NotificationFixtures.preferences());
          http.on(
            _patch,
            200,
            NotificationFixtures.preferences(overrides: {'lineup': false}),
          );
        },
      );
      StickerSwitch lineup() => tester.widget<StickerSwitch>(
        find.byKey(const ValueKey('pref-lineup')),
      );
      expect(lineup().value, isTrue);

      await tester.tap(find.byKey(const ValueKey('pref-lineup')));
      await tester.pumpAndSettle();
      expect(api.requestsTo(_patch).single.body, {
        'key': 'lineup',
        'enabled': false,
      });
      expect(lineup().value, isFalse);

      api.on(_patch, 500, {'message': 'Kapot'});
      // The text beside the switch works too.
      await tester.tap(find.text('Opstelling'));
      await tester.pumpAndSettle();
      expect(lineup().value, isFalse);
      expect(find.text('Opslaan mislukt'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    testWidgets('fout bij laden', (tester) async {
      await _open(
        tester,
        AppRoutes.notificationPreferences,
        setup: (http) => http.on(_prefs, 500, {'message': 'Kapot'}),
      );
      expect(
        find.byKey(const ValueKey('notification-preferences-error')),
        findsOneWidget,
      );
    });
  });
}
