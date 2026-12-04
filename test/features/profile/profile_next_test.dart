import 'package:assistje/app.dart';
import 'package:assistje/core/push/push_messaging.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/profile/data/avatar_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/test_app.dart';
import '../notifications/notification_fixtures.dart';
import 'profile_fixtures.dart';

const _profile = 'GET /teams/3/profile';

/// Push zonder Firebase: geeft [permission] terug en telt de vragen.
class _FakePush implements PushMessaging {
  _FakePush(this.permission);

  PushPermission permission;
  int asked = 0;

  @override
  Future<PushPermission> requestPermission() async {
    asked++;
    return permission;
  }

  @override
  Future<PushPermissionStatus> permissionStatus() async =>
      permission == PushPermission.granted
      ? PushPermissionStatus.granted
      : PushPermissionStatus.denied;

  @override
  Future<String?> getToken() async => null;

  @override
  Stream<String> get onTokenRefresh => const Stream.empty();

  @override
  Stream<PushMessage> get onMessage => const Stream.empty();

  @override
  Stream<PushMessage> get onMessageOpenedApp => const Stream.empty();

  @override
  Future<PushMessage?> getInitialMessage() async => null;
}

/// De Mij-tab in de nieuwe stijl, met profiel en pushvoorkeuren.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  void Function(FakeHttpAdapter http)? setup,
  List<Map<String, dynamic>>? teams,
  PushMessaging? push,
  Map<String, dynamic>? profile,
}) async {
  tester.view
    ..physicalSize = const Size(1800, 6000)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final backend = TestBackend(token: '12|abc', design: AppDesign.next);
  await backend.init();
  backend.http
    ..on(
      'GET /me',
      200,
      ApiFixtures.meResponse(
        teams:
            teams ??
            [
              ApiFixtures.membership(
                features: const {
                  'injuries': true,
                  'vacations': true,
                  'standing_absences': true,
                },
              ),
            ],
      ),
    )
    ..on('GET /teams/3/agenda', 200, ApiFixtures.emptyAgendaResponse())
    ..on(_profile, 200, profile ?? ProfileFixtures.profile())
    ..on(
      'GET /notification-preferences',
      200,
      NotificationFixtures.preferences(),
    );
  setup?.call(backend.http);
  final container = ProviderContainer(
    overrides: [
      ...backend.overrides,
      avatarPickerProvider.overrideWithValue(FakeAvatarPicker()),
      if (push != null) pushMessagingProvider.overrideWithValue(push),
    ],
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));
  container.read(routerProvider).go(AppRoutes.profile);
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  // In het midden, niet bovenaan: daar ligt de zwevende kop eroverheen.
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

double _top(WidgetTester tester, String key) =>
    tester.getTopLeft(find.byKey(ValueKey(key))).dy;

void main() {
  testWidgets('groepen met een label, in de volgorde van het web', (
    tester,
  ) async {
    await _open(
      tester,
      teams: [
        ApiFixtures.membership(
          features: const {
            'injuries': true,
            'vacations': true,
            'standing_absences': true,
          },
        ),
        ApiFixtures.membership(teamId: 4, name: 'Vogels 4'),
      ],
    );

    const order = [
      'profile-account',
      'profile-group-absent',
      'profile-group-notifications',
      'profile-theme',
      'profile-group-player',
      'profile-teams',
      'profile-group-app',
      'profile-group-account',
      'profile-privacy',
    ];
    for (final key in order) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }
    for (var i = 1; i < order.length; i++) {
      expect(
        _top(tester, order[i - 1]) < _top(tester, order[i]),
        isTrue,
        reason: '${order[i - 1]} staat boven ${order[i]}',
      );
    }
    // Het label staat bóven de kaart, in smalle hoofdletters.
    for (final label in [
      'AFWEZIG',
      'MELDINGEN',
      'WEERGAVE',
      'SPELER',
      'MIJN TEAMS',
      'ACCOUNT',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    // Blessure, vakantie en vaste dagen zitten in "Afwezig".
    for (final key in [
      'profile-injury',
      'profile-vacations',
      'profile-standing',
    ]) {
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('profile-group-absent')),
          matching: find.byKey(ValueKey(key)),
        ),
        findsOneWidget,
        reason: key,
      );
    }
    // Uitloggen kan altijd; de klassieke teamkaart is er niet meer.
    expect(find.byKey(const Key('logout')), findsOneWidget);
    expect(find.byKey(const Key('profile-team-name')), findsNothing);
  });

  testWidgets('velden met smal label, datum als tekst, camera-sticker', (
    tester,
  ) async {
    await _open(tester);
    expect(find.text('NAAM'), findsOneWidget);
    expect(find.text('E-MAIL'), findsOneWidget);
    expect(find.text('GEBOORTEDATUM'), findsOneWidget);
    final birthdate = tester.widget<Text>(
      find.byKey(const ValueKey('profile-birthdate')),
    );
    expect(birthdate.data, '5 april 2001');
    expect(find.byKey(const ValueKey('profile-avatar-sticker')), findsOne);
    expect(find.text('Foto verwijderen'), findsOneWidget);
  });

  testWidgets('zonder features geen groep "Afwezig"', (tester) async {
    await _open(tester, teams: [ApiFixtures.membership()]);
    expect(find.byKey(const ValueKey('profile-group-absent')), findsNothing);
    expect(find.text('AFWEZIG'), findsNothing);
  });

  testWidgets('vakantie: de rij opent een sheet met de periodes', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on('DELETE /teams/3/vacations/5', 204),
    );

    final row = find.byKey(const ValueKey('profile-vacations'));
    expect(
      find.descendant(of: row, matching: find.text('20 dec – 3 jan')),
      findsOneWidget,
    );
    await _tap(tester, row);
    expect(find.byKey(const ValueKey('profile-vacation-sheet')), findsOne);
    expect(find.byKey(const ValueKey('profile-vacation-5')), findsOne);
    expect(find.text('Wintersport'), findsOneWidget);

    // Zonder datums wordt er niets verstuurd.
    await _tap(tester, find.byKey(const ValueKey('profile-vacation-add')));
    expect(find.byKey(const ValueKey('profile-vacation-error')), findsOne);
    expect(http.requestsTo('POST /teams/3/vacations'), isEmpty);

    // Weghalen vraagt eerst om bevestiging.
    await _tap(tester, find.byKey(const ValueKey('profile-vacation-remove-5')));
    await _tap(tester, find.byKey(const ValueKey('vacation-remove-confirm')));
    expect(http.requestsTo('DELETE /teams/3/vacations/5'), hasLength(1));
  });

  testWidgets('pushschakelaar staat in de meldingengroep', (tester) async {
    final push = _FakePush(PushPermission.granted);
    await _open(tester, push: push);

    final group = find.byKey(const ValueKey('profile-group-notifications'));
    final row = find.descendant(
      of: group,
      matching: find.byKey(const ValueKey('profile-push')),
    );
    expect(row, findsOneWidget);
    expect(
      find.descendant(of: row, matching: find.text('Op dit toestel')),
      findsOneWidget,
    );
    expect(find.descendant(of: row, matching: find.text('Aan')), findsOne);
    // Boven de eerste categorie.
    expect(
      _top(tester, 'profile-push') < _top(tester, 'profile-pref-duty_reminder'),
      isTrue,
    );
    final toggle = tester.widget<StickerSwitch>(
      find.byKey(const ValueKey('profile-push-switch')),
    );
    expect(toggle.value, isTrue);

    // Uitzetten gaat via de telefoon; de rij zegt dat.
    await _tap(tester, find.byKey(const ValueKey('profile-push-switch')));
    expect(find.byKey(const ValueKey('profile-push-hint')), findsOne);
  });

  testWidgets('push geweigerd: uitleg en een schakelaar die uit staat', (
    tester,
  ) async {
    await _open(tester, push: _FakePush(PushPermission.denied));
    expect(find.byKey(const ValueKey('profile-push-hint')), findsOne);
    final toggle = tester.widget<StickerSwitch>(
      find.byKey(const ValueKey('profile-push-switch')),
    );
    expect(toggle.value, isFalse);
    expect(toggle.onChanged, isNull);
  });

  testWidgets('zonder push geen toestelrij, wel de categorieën', (
    tester,
  ) async {
    await _open(tester);
    expect(find.byKey(const ValueKey('profile-push')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('profile-group-notifications')),
        matching: find.byKey(const ValueKey('pref-duty_reminder')),
      ),
      findsOneWidget,
    );
  });

  testWidgets('weergave: licht, donker en systeem als segmenten', (
    tester,
  ) async {
    final (container, _) = await _open(tester);
    final group = find.byKey(const ValueKey('profile-theme'));
    expect(
      find.descendant(of: group, matching: find.byType(AppTabPills<ThemeMode>)),
      findsOneWidget,
    );
    for (final label in ['LICHT', 'DONKER', 'SYSTEEM']) {
      expect(
        find.descendant(of: group, matching: find.text(label)),
        findsOneWidget,
      );
    }
    await _tap(
      tester,
      find.descendant(of: group, matching: find.text('DONKER')),
    );
    expect(container.read(themeModeProvider), ThemeMode.dark);
  });

  testWidgets('speler: "Je speelt mee" met positie en rugnummer', (
    tester,
  ) async {
    await _open(tester);
    final row = find.byKey(const ValueKey('profile-player'));
    expect(
      find.descendant(of: row, matching: find.text('Je speelt mee')),
      findsOne,
    );
    expect(
      find.descendant(of: row, matching: find.textContaining('#8')),
      findsOne,
    );
    expect(find.byKey(const ValueKey('profile-player-remove')), findsOne);
  });

  testWidgets('account verwijderen klapt open in de rij', (tester) async {
    await _open(tester);
    expect(find.byKey(const ValueKey('profile-delete-confirm')), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('profile-delete-open')));
    expect(find.byKey(const ValueKey('profile-delete-confirm')), findsOne);
    final submit = tester.widget<AppButtonBase>(
      find.descendant(
        of: find.byKey(const ValueKey('profile-delete-submit')),
        matching: find.byType(AppButtonBase),
      ),
    );
    expect(submit.onPressed, isNull);
  });

  testWidgets('blessure aan: de rij kleurt rood en de titel verandert', (
    tester,
  ) async {
    await _open(
      tester,
      profile: ProfileFixtures.profile(
        player: ProfileFixtures.player(injured: true),
      ),
    );
    expect(find.text('Je staat als geblesseerd'), findsOneWidget);
  });
}
