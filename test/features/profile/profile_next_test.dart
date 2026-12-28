import 'dart:math' as math;

import 'package:assistje/app.dart';
import 'package:assistje/core/push/push_messaging.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/profile/data/avatar_picker.dart';
import 'package:assistje/features/profile/presentation/widgets/settings_group.dart';
import 'package:assistje/features/settings/presentation/widgets/settings_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/field_names.dart';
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
  final backend = TestBackend(token: '12|abc');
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

Finder _key(String key) => find.byKey(ValueKey(key));

BoxDecoration _decoration(WidgetTester tester, Finder finder) =>
    tester.widget<Container>(finder).decoration! as BoxDecoration;

/// De vulling van de stickerknop onder [button] (`AppButtonBase`).
BoxDecoration _buttonFace(WidgetTester tester, Finder button) =>
    tester
            .widget<AnimatedContainer>(
              find
                  .descendant(
                    of: button,
                    matching: find.byType(AnimatedContainer),
                  )
                  .first,
            )
            .decoration!
        as BoxDecoration;

void main() {
  testWidgets('groepen met een label; Afwezig bovenaan, dan je gegevens', (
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

    // Vakantie en blessure zoek je vaker dan je eigen naam (scherm 11).
    const order = [
      'profile-group-absent',
      'profile-account',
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
    // R5/R6: de rode vorm uit Meer, zonder pijltje (er zit geen scherm
    // achter).
    expect(tester.widget(find.byKey(const Key('logout'))), isA<DangerButton>());
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('profile-group-account')),
        matching: find.byIcon(PhosphorIconsBold.caretRight),
      ),
      findsNothing,
    );
    expect(find.byKey(const Key('profile-team-name')), findsNothing);
  });

  testWidgets('velden met smal label, datum als tekst, camera-sticker', (
    tester,
  ) async {
    await _open(tester);
    expect(find.text('NAAM'), findsOneWidget);
    expect(find.text('E-MAILADRES'), findsOneWidget);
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

  testWidgets('vakantie van jaren: het jaartal staat erbij', (tester) async {
    await _open(
      tester,
      profile: ProfileFixtures.profile(
        vacations: [
          {
            'id': 5,
            'starts_on': '2026-12-26',
            'ends_on': '2029-12-26',
            'note': null,
          },
        ],
      ),
    );
    expect(find.text('26 DEC T/M 26 DEC 2029'), findsOneWidget);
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
      find.descendant(of: row, matching: find.text('20 DEC T/M 3 JAN')),
      findsOneWidget,
    );
    await _tap(tester, row);
    expect(find.byKey(const ValueKey('profile-vacation-sheet')), findsOne);
    expect(find.byKey(const ValueKey('profile-vacation-5')), findsOne);
    expect(find.text('Wintersport'), findsOneWidget);

    // Zonder datums wordt er niets verstuurd.
    await expectNamedFields(tester);
    await _tap(tester, find.byKey(const ValueKey('profile-vacation-add')));
    expect(find.byKey(const ValueKey('profile-vacation-error')), findsOne);
    expect(http.requestsTo('POST /teams/3/vacations'), isEmpty);

    // R5: weghalen is de rode prullenbak in een knop met rand.
    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('profile-vacation-remove-5')),
        matching: find.byType(StickerIconButton),
      ),
      findsOneWidget,
    );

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
      _top(tester, 'profile-push') <
          _top(tester, 'profile-notification-preferences'),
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

  testWidgets('zonder push geen toestelrij, wel de weg naar de soorten', (
    tester,
  ) async {
    await _open(tester);
    expect(find.byKey(const ValueKey('profile-push')), findsNothing);
    expect(find.byKey(const ValueKey('pref-duty_reminder')), findsNothing);
    await _tap(
      tester,
      find.byKey(const ValueKey('profile-notification-preferences')),
    );
    expect(find.byKey(const ValueKey('pref-duty_reminder')), findsOneWidget);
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
      find.descendant(
        of: find.byKey(const ValueKey('profile-player-number')),
        matching: find.text('8'),
      ),
      findsOne,
    );
    expect(find.byKey(const ValueKey('profile-player-remove')), findsOne);
  });

  testWidgets('speler wijzigt zelf zijn rugnummer; bezette staan er niet bij', (
    tester,
  ) async {
    const patch = 'PATCH /teams/3/profile/shirt-number';
    final (_, http) = await _open(
      tester,
      profile: ProfileFixtures.profile(
        player: ProfileFixtures.player()..['taken_shirt_numbers'] = [7, 9],
      ),
      setup: (http) => http.on(
        patch,
        200,
        ProfileFixtures.profile(
          player: ProfileFixtures.player()..['shirt_number'] = 10,
        ),
      ),
    );
    final pick = find.byKey(const ValueKey('profile-player-number-pick'));

    // Your own number again: nothing to save.
    await _tap(tester, pick);
    await tester.tap(find.byKey(const ValueKey('picker-done')));
    await tester.pumpAndSettle();
    expect(http.requestsTo(patch), isEmpty);

    // One further is 10: 9 is taken.
    await _tap(tester, pick);
    await tester.drag(
      find.byKey(const ValueKey('picker-wheel')),
      const Offset(0, -36),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('picker-done')));
    await tester.pumpAndSettle();
    expect(http.requestsTo(patch).single.body, {'shirt_number': 10});
    expect(find.text('Je hebt nu nummer 10'), findsOne);
  });

  testWidgets('een toeschouwer met een oud spelersprofiel kiest geen nummer', (
    tester,
  ) async {
    await _open(tester, teams: [ApiFixtures.membership(role: 'spectator')]);
    expect(find.byKey(const ValueKey('profile-player-number')), findsOne);
    expect(
      find.byKey(const ValueKey('profile-player-number-pick')),
      findsNothing,
    );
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

  group('bord Profiel (licht)', () {
    testWidgets('18 van de kant, 14 tussen de blokken', (tester) async {
      await _open(tester);
      final absent = tester.getRect(_key('profile-group-absent'));
      expect(absent.left, 18);
      final account = tester.getRect(_key('profile-account'));
      expect(account.left, 18);
      expect(account.top - absent.bottom, moreOrLessEquals(14));
    });

    testWidgets('avatar 68 wit met inkrand, naam Archivo Black 22', (
      tester,
    ) async {
      await _open(tester);
      final circle = _key('profile-avatar-circle');
      expect(tester.getSize(circle), const Size(68, 68));
      final avatar = tester.widget<Container>(circle);
      // Wit (`raised`), zoals elk rondje met voorletters (R9).
      expect(
        (avatar.decoration! as BoxDecoration).color,
        AssistjeTokens.of(tester.element(circle)).raised,
      );
      final ring =
          (avatar.foregroundDecoration! as BoxDecoration).border! as Border;
      expect(ring.top.color, AssistjeDesign.ink);
      expect(ring.top.width, AssistjeDesign.stickerBorder);
      final initials = tester.widget<Text>(_key('profile-avatar-initials'));
      expect(initials.data, 'SD');
      expect(initials.style!.fontFamily, 'ArchivoBlack');
      expect(initials.style!.fontSize, 22);

      final name = tester.widget<Text>(_key('profile-account-name'));
      expect(name.data, 'Sam de Vries');
      expect(name.style!.fontFamily, 'ArchivoBlack');
      expect(name.style!.fontSize, 22);
      expect(name.style!.height, 1.1);

      // "Foto verwijderen": Figtree 600 14 `muted`, tikvlak 44.
      final remove = _key('profile-avatar-remove');
      expect(tester.getSize(remove).height, greaterThanOrEqualTo(44));
      final link = tester.widget<Text>(find.text('Foto verwijderen'));
      expect(link.style!.fontSize, 14);
      expect(link.style!.fontWeight, FontWeight.w600);
      expect(
        link.style!.color,
        AssistjeTokens.of(tester.element(remove)).muted,
      );
    });

    testWidgets('camerasticker: ijs, ronding 11, schaduw 2, +8 graden, '
        'rechtsonder over de rand, tikvlak 44', (tester) async {
      await _open(tester);
      final sticker = _key('profile-avatar-sticker');
      expect(
        tester.getSemantics(sticker),
        isSemantics(isButton: true, hasTapAction: true),
      );
      final hit = tester.getRect(sticker);
      expect(hit.width, greaterThanOrEqualTo(44));
      expect(hit.height, greaterThanOrEqualTo(44));
      // `right: -10px; bottom: -6px`: het midden van 34 ligt 7 links en 11
      // boven de hoek rechtsonder van de avatar.
      final avatar = tester.getRect(_key('profile-avatar-circle'));
      expect(hit.center.dx, moreOrLessEquals(avatar.right + 10 - 17));
      expect(hit.center.dy, moreOrLessEquals(avatar.bottom + 6 - 17));

      final face = _key('profile-avatar-sticker-face');
      expect(tester.getSize(face), const Size(34, 34));
      final box =
          tester.widget<AnimatedContainer>(face).decoration! as BoxDecoration;
      expect(box.color, AssistjeDesign.ice);
      expect(box.borderRadius, BorderRadius.circular(11));
      final edge = box.border! as Border;
      expect(edge.top.color, AssistjeDesign.ink);
      expect(edge.top.width, AssistjeDesign.stickerBorder);
      expect(box.boxShadow!.single.offset, const Offset(0, 1));

      final tilt = tester.widget<Transform>(
        _key('profile-avatar-sticker-tilt'),
      );
      final angle = math.atan2(
        tilt.transform.entry(1, 0),
        tilt.transform.entry(0, 0),
      );
      expect(angle * 180 / math.pi, moreOrLessEquals(8, epsilon: 0.01));
    });

    testWidgets('velden: stippellijn erboven, label cond 12, invoer 600 17, '
        'en de hele rij is het veld', (tester) async {
      await _open(tester);
      final account = _key('profile-account');
      await Scrollable.ensureVisible(
        tester.element(_key('profile-name')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      // Bovenrij, naam, e-mail, geboortedatum: drie stippellijnen.
      expect(
        find.descendant(of: account, matching: find.byType(StickerDivider)),
        findsNWidgets(3),
      );
      for (final label in ['NAAM', 'E-MAILADRES', 'GEBOORTEDATUM']) {
        final style = tester.widget<Text>(find.text(label)).style!;
        expect(style.fontFamily, 'ArchivoNarrow', reason: label);
        expect(style.fontSize, 12, reason: label);
        expect(style.color, AssistjeDesign.ink, reason: label);
      }
      final name = _key('profile-name');
      final field = tester.widget<TextField>(name);
      expect(field.style!.fontSize, 17);
      expect(field.style!.fontWeight, FontWeight.w600);
      // Het label ligt in het veld: 10 erboven, 16 opzij.
      final fieldRect = tester.getRect(name);
      final labelRect = tester.getRect(find.text('NAAM'));
      expect(labelRect.top - fieldRect.top, moreOrLessEquals(10));
      expect(labelRect.left - fieldRect.left, moreOrLessEquals(16));
      expect(fieldRect.height, greaterThanOrEqualTo(44));
      // Tikken op het label zet de cursor in het veld.
      await tester.tapAt(labelRect.center);
      await tester.pump();
      final editable = tester.widget<EditableText>(
        find.descendant(of: name, matching: find.byType(EditableText)),
      );
      expect(editable.focusNode.hasFocus, isTrue);

      final birthdate = tester.widget<Text>(_key('profile-birthdate'));
      expect(birthdate.style!.fontSize, 17);
      expect(birthdate.style!.fontWeight, FontWeight.w600);
    });

    testWidgets('Opslaan: clubkleur, inkrand, schaduw 3, 52 hoog', (
      tester,
    ) async {
      await _open(tester);
      final save = _key('profile-save');
      expect(tester.getSize(save).height, 52);
      final face = _buttonFace(tester, save);
      final t = AssistjeTokens.of(tester.element(save));
      expect(face.color, t.primary);
      expect((face.border! as Border).top.color, AssistjeDesign.ink);
      expect(face.borderRadius, BorderRadius.circular(14));
      expect(face.boxShadow!.single.offset, const Offset(0, 2));
      // 14 onder de groep.
      final group = tester.getRect(
        find
            .descendant(
              of: _key('profile-account'),
              matching: find.byType(SettingsGroup),
            )
            .first,
      );
      expect(tester.getRect(save).top - group.bottom, moreOrLessEquals(14));
    });

    testWidgets('sectiekop cond 14, 4 van de kant en 7 tot de kaart', (
      tester,
    ) async {
      await _open(tester);
      final label = find.text('AFWEZIG');
      final style = tester.widget<Text>(label).style!;
      expect(style.fontFamily, 'ArchivoNarrow');
      expect(style.fontSize, 14);
      final group = tester.getRect(_key('profile-group-absent'));
      final head = tester.getRect(label);
      expect(head.left - group.left, 4);
      expect(head.top - group.top, 4);
      expect(_top(tester, 'profile-injury') - head.bottom, moreOrLessEquals(7));
    });

    testWidgets('afwezig: blessurerij met pleister en schakelaar, '
        'vakantie met ijs-pil, dichte inklijn ertussen', (tester) async {
      await _open(tester);
      final injury = _key('profile-injury');
      expect(
        find.descendant(
          of: injury,
          matching: find.byWidgetPredicate(
            (w) => w is Glyph && w.name == GlyphName.injury && w.size == 26,
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: injury, matching: find.byType(StickerSwitch)),
        findsOneWidget,
      );
      final title = tester.widget<Text>(
        find.descendant(of: injury, matching: find.text('Geblesseerd')),
      );
      expect(title.style!.fontSize, 16);
      expect(title.style!.fontWeight, FontWeight.w700);

      final vacation = _key('profile-vacations');
      expect(tester.getSize(vacation).height, greaterThanOrEqualTo(54));
      expect(
        find.descendant(
          of: vacation,
          matching: find.byWidgetPredicate(
            (w) => w is Glyph && w.name == GlyphName.vacation && w.size == 26,
          ),
        ),
        findsOneWidget,
      );
      final pill = _decoration(tester, _key('profile-vacation-pill'));
      expect(pill.color, AssistjeDesign.ice);
      expect((pill.border! as Border).top.color, AssistjeDesign.ink);
      final period = tester.widget<Text>(find.text('20 DEC T/M 3 JAN'));
      expect(period.style!.fontFamily, 'ArchivoNarrow');
      expect(period.style!.fontSize, 13);

      // Bord: een dichte lijn tussen de rijen in deze groep.
      expect(
        find.descendant(
          of: _key('profile-group-absent'),
          matching: _key('settings-ink-line'),
        ),
        findsNWidgets(2),
      );
      expect(
        find.descendant(
          of: _key('profile-group-absent'),
          matching: find.byType(StickerDivider),
        ),
        findsNothing,
      );
    });

    testWidgets('vaste dagen: aan roze met schaduw 2, uit wit zonder; '
        'zo breed als de dag', (tester) async {
      await _open(tester);
      BoxDecoration face(String key) =>
          tester.widget<AnimatedContainer>(_key(key)).decoration!
              as BoxDecoration;
      final on = face('profile-standing-2-face');
      expect(on.color, AssistjeDesign.chosenAbsent);
      expect(on.boxShadow!.single.offset, const Offset(0, 1));
      final off = face('profile-standing-4-face');
      expect(off.color, Colors.white);
      expect(off.boxShadow, isNull);
      expect((off.border! as Border).top.color, AssistjeDesign.ink);
      expect(
        tester.getSize(_key('profile-standing-2')).height,
        greaterThanOrEqualTo(44),
      );
      expect(tester.getSize(_key('profile-standing-2')).width, lessThan(100));
    });

    testWidgets('geblesseerd: de rij wordt roze, niet rood', (tester) async {
      await _open(
        tester,
        profile: ProfileFixtures.profile(
          player: ProfileFixtures.player(injured: true),
        ),
      );
      expect(
        find.descendant(
          of: _key('profile-injury'),
          matching: find.byWidgetPredicate(
            (w) => w is ColoredBox && w.color == AssistjeDesign.chosenAbsent,
          ),
        ),
        findsOneWidget,
      );
      final title = tester.widget<Text>(find.text('Je staat als geblesseerd'));
      expect(title.style!.color, AssistjeDesign.ink);
    });

    // De vakantie-sheet, het naamveld en de sheet "speel je mee" met een
    // fout, en de stijl van die foutletters.
    Future<List<TextStyle>> errorStyles(
      WidgetTester tester, {
      required bool dark,
    }) async {
      final (container, _) = await _open(
        tester,
        profile: ProfileFixtures.profile(withPlayer: false),
      );
      if (dark) {
        await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
        await tester.pumpAndSettle();
      }
      TextStyle style(Finder finder) => tester.widget<Text>(finder).style!;

      await tester.enterText(_key('profile-name'), '  ');
      await _tap(tester, _key('profile-save'));
      final styles = [style(find.text('Vul je naam in.'))];

      await _tap(tester, _key('profile-vacations'));
      // De hoofdknop over de volle breedte: 52 hoog.
      expect(tester.getSize(_key('profile-vacation-add')).height, 52);
      await _tap(tester, _key('profile-vacation-add'));
      styles.add(style(_key('profile-vacation-error')));
      Navigator.of(tester.element(_key('profile-vacation-sheet'))).pop();
      await tester.pumpAndSettle();

      await _tap(tester, _key('profile-player-activate'));
      // Het werkwoord uit de titel ("Spelersprofiel aanmaken"), 52 hoog.
      expect(
        find.descendant(
          of: _key('profile-player-save'),
          matching: find.text('Aanmaken'),
        ),
        findsOneWidget,
      );
      expect(tester.getSize(_key('profile-player-save')).height, 52);
      await tester.enterText(_key('profile-player-shirt'), '0');
      await _tap(tester, _key('profile-player-save'));
      styles.add(style(find.text('Kies een positie.')));
      return styles;
    }

    testWidgets('veldfouten klein in dangerText 600, geen rood van de web-'
        'tinten', (tester) async {
      for (final style in await errorStyles(tester, dark: false)) {
        expect(style.fontSize, 13);
        expect(style.fontWeight, FontWeight.w600);
        expect(style.color, AssistjeDesign.dangerText);
      }
      // Het rugnummer is een gewoon veld: zelfde letter, uit het veld.
      final shirt = tester.widget<TextField>(_key('profile-player-shirt'));
      expect(shirt.decoration!.errorText, isNotNull);
      expect(
        shirt.decoration!.errorStyle,
        SettingsHint.boardErrorStyle(
          tester.element(find.byType(Scaffold).first),
        ),
      );
    });
  });

  testWidgets('naam gewijzigd en niet opgeslagen: teruggaan vraagt eerst', (
    tester,
  ) async {
    await _open(tester);
    await tester.enterText(
      find.byKey(const ValueKey('profile-name')),
      'Andere naam',
    );
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Wijzigingen weggooien?'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('sheet-discard-back')));
    expect(find.text('Andere naam'), findsOneWidget);
  });
}
