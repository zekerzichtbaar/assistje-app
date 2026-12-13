import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/notifications/application/notification_preferences_controller.dart';
import 'package:assistje/features/notifications/data/models/notification_models.dart';
import 'package:assistje/features/profile/presentation/widgets/settings_group.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/shell.dart';
import 'notification_fixtures.dart';

const _prefs = 'GET /notification-preferences';
const _footer =
    'Uit betekent geen ping op je telefoon. In de app blijven berichten '
    'gewoon zichtbaar.';

Finder _key(String key) => find.byKey(ValueKey(key));

Future<ProviderContainer> _open(
  WidgetTester tester, {
  void Function(FakeHttpAdapter http)? setup,
  List<Override> overrides = const [],
  bool settle = true,
}) async {
  final (container, _) = await pumpSignedIn(
    tester,
    teams: [ApiFixtures.membership()],
    overrides: overrides,
    setup:
        setup ??
        (http) => http.on(_prefs, 200, NotificationFixtures.preferences()),
  );
  container.read(routerProvider).go(AppRoutes.notificationPreferences);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    // Het skeleton glanst door: niet wachten tot alles stilstaat.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
  return container;
}

/// Laadt nooit: het scherm blijft in zijn skeleton.
class _Loading extends NotificationPreferencesController {
  @override
  Future<NotificationPreferences> build() =>
      Completer<NotificationPreferences>().future;
}

void main() {
  group('pushvoorkeuren (licht)', () {
    testWidgets('18 van de kant; rijen uit SettingsRow met StickerSwitch; '
        'Daan sluit af met de voetnoot', (tester) async {
      await _open(tester);
      final list = _key('notification-preferences-list');
      expect(tester.getRect(list).left, 18);
      expect(
        find.descendant(of: list, matching: find.byType(SettingsRow)),
        findsNWidgets(16),
      );
      expect(
        find.descendant(of: list, matching: find.byType(StickerSwitch)),
        findsNWidgets(16),
      );
      final title = tester.widget<Text>(
        find.descendant(of: list, matching: find.text('Diensten')),
      );
      expect(title.style!.fontSize, 16);
      expect(title.style!.fontWeight, FontWeight.w700);

      // De voetnoot staat niet meer klein onder de kaart: Daan zegt hem.
      expect(find.byType(SettingsFooter), findsNothing);
      final daan = _key('notification-preferences-daan');
      expect(tester.widget(daan), isA<DaanBubble>());
      expect(
        find.descendant(of: daan, matching: find.text(_footer)),
        findsOneWidget,
      );
      expect(find.byType(DaanBubble), findsOneWidget);
      expect(
        tester.getRect(daan).top - tester.getRect(list).bottom,
        moreOrLessEquals(14),
      );
    });

    testWidgets('fout bij laden: Daan via de lege staat', (tester) async {
      await _open(
        tester,
        setup: (http) => http.on(_prefs, 500, {'message': 'Kapot'}),
      );
      final error = _key('notification-preferences-error');
      expect(error, findsOneWidget);
      expect(
        find.descendant(of: error, matching: _key('empty-state-daan')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: error,
          matching: find.text('De pushvoorkeuren konden niet geladen worden.'),
        ),
        findsOneWidget,
      );
      expect(_key('notification-preferences-retry'), findsOneWidget);
    });

    testWidgets('laden: kaart met ronding 18 zonder schaduw', (tester) async {
      await _open(
        tester,
        overrides: [
          notificationPreferencesControllerProvider.overrideWith(_Loading.new),
        ],
        settle: false,
      );
      final skeleton = _key('notification-preferences-skeleton');
      expect(skeleton, findsOneWidget);
      final card = tester.widget<AppCard>(skeleton);
      // De kaartronding van het thema (18 in licht).
      expect(card.radius, isNull);
      expect(card.lifted, isFalse);
      expect(tester.getRect(skeleton).left, 18);
    });

    testWidgets('donker: de oude vorm', (tester) async {
      final container = await _open(tester);
      await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
      await tester.pumpAndSettle();

      final list = _key('notification-preferences-list');
      expect(tester.getRect(list).left, 12);
      expect(_key('notification-preferences-daan'), findsNothing);
      expect(find.byType(DaanBubble), findsNothing);
      expect(
        find.descendant(of: list, matching: find.byType(SettingsFooter)),
        findsOneWidget,
      );
      expect(find.text(_footer), findsOneWidget);
      final title = tester.widget<Text>(
        find.descendant(of: list, matching: find.text('Diensten')),
      );
      expect(title.style!.fontSize, 15);

      await container.read(themeModeProvider.notifier).set(ThemeMode.light);
      await tester.pumpAndSettle();
    });
  });
}
