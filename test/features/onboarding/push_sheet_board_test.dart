import 'dart:convert';

import 'package:assistje/core/api/api_client.dart';
import 'package:assistje/core/push/device_repository.dart';
import 'package:assistje/core/push/local_notifier.dart';
import 'package:assistje/core/push/push_messaging.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/daan_bubble.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_b4.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../core/push/fake_push.dart';
import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/shell.dart';

/// De echte fonts (Figtree, Archivo), zodat de maten kloppen met het bord.
Future<void> _loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

Finder _key(String key) => find.byKey(ValueKey(key));

const _devices = 'POST /devices';

/// Push "geconfigureerd" met [push] als pushdienst.
List<Override> _pushOverrides(FakePushMessaging push) => [
  pushMessagingProvider.overrideWithValue(push),
  localNotifierProvider.overrideWithValue(FakeLocalNotifier()),
  deviceRepositoryProvider.overrideWith(
    (ref) => DeviceRepository(
      ref.watch(apiClientProvider),
      platform: TargetPlatform.iOS,
    ),
  ),
];

void _devicesRoute(FakeHttpAdapter http) => http.on(_devices, 201, {
  'data': {'id': 42, 'platform': 'ios', 'app_version': '1.0.0+1'},
});

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

BoxDecoration _animated(WidgetTester tester, Finder finder) =>
    tester.widget<AnimatedContainer>(finder).decoration! as BoxDecoration;

const _buttonShadow = [
  BoxShadow(color: AssistjeDesign.ink, offset: Offset(0, 3)),
];

/// De meldingenvraag op het bord: Daan boven een sticker-sheet. De oude
/// speler-intro (met een meldingen-stap) bestaat niet meer; de uitleg over
/// aan- en afmelden geeft Daan nu in de agenda (agenda_rsvp_tip_test.dart).
void main() {
  setUpAll(_loadFonts);

  group('meldingen-sheet na een aan- of afmelding', () {
    Future<ProviderContainer> rsvp(
      WidgetTester tester, {
      bool dark = false,
    }) async {
      final push = FakePushMessaging(status: PushPermissionStatus.undecided);
      final (container, _) = await pumpSignedIn(
        tester,
        teams: [ApiFixtures.membership()],
        agenda: ApiFixtures.agendaResponse(),
        overrides: _pushOverrides(push),
        setup: (http) {
          _devicesRoute(http);
          http.on(
            'PATCH /teams/3/events/412/attendance',
            200,
            ApiFixtures.attendanceResponse(status: 'present', reason: null),
          );
        },
      );
      if (dark) {
        await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
      }
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is B4EventRow && w.event.id == 412,
          ),
          matching: _key('b4-rsvp-present'),
        ),
      );
      await tester.pumpAndSettle();
      final note = find.byKey(const Key('presenter-note'));
      if (note.evaluate().isNotEmpty) {
        await tester.tap(note);
        await tester.pumpAndSettle();
      }
      expect(_key('push-prompt-sheet'), findsOneWidget);
      return container;
    }

    testWidgets('licht: Daan boven de sheet, grote titel, stickerknoppen', (
      tester,
    ) async {
      await rsvp(tester);

      final above = _key('app-sheet-above');
      expect(above, findsOneWidget);
      final daan = find.descendant(
        of: above,
        matching: _key('push-prompt-daan'),
      );
      expect(daan, findsOneWidget);
      expect(
        tester.widget<DaanBubble>(daan).title,
        'Zal ik je een seintje geven?',
      );
      final title = tester.widget<Text>(_key('push-prompt-title'));
      expect(title.style!.fontFamily, 'ArchivoBlack');
      expect(title.data, 'Meldingen aanzetten?');
      expect(
        find.textContaining('Je telefoon vraagt daarna om toestemming.'),
        findsOneWidget,
      );
      for (final key in ['push-prompt-enable', 'push-prompt-later']) {
        final face = find.descendant(
          of: _key(key),
          matching: find.byType(AnimatedContainer),
        );
        expect(tester.getSize(face).height, greaterThanOrEqualTo(52));
        expect(_animated(tester, face).boxShadow, _buttonShadow);
      }

      await _tap(tester, _key('push-prompt-later'));
      expect(_key('push-prompt-sheet'), findsNothing);
    });
  });
}
