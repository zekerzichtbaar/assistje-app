import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/glyph.dart';
import 'package:assistje/core/widgets/presenter.dart';
import 'package:assistje/features/onboarding/application/onboarding_intro.dart';
import 'package:assistje/features/onboarding/presentation/widgets/intro_highlight.dart';
import 'package:assistje/features/player_management/application/share_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../player_management/pm_fixtures.dart';

const _link = 'GET /teams/3/teamlink';
const _create = 'POST /teams/3/teamlink';
const _url = 'https://vogels3.assistje.nl/meedoen/Xk3abc';
final _seenKey = OnboardingIntroStore.key(7, 3);

/// Neemt op wat er gedeeld en gekopieerd wordt.
class _FakeShare extends ShareService {
  final shared = <({String text, String? subject})>[];
  final copied = <String>[];

  @override
  Future<void> share(String text, {String? subject, Rect? origin}) async =>
      shared.add((text: text, subject: subject));

  @override
  Future<void> copy(String text) async => copied.add(text);
}

Map<String, dynamic> _trainer({bool demo = false, bool open = true}) {
  final membership = ApiFixtures.membership(
    role: 'trainer',
    onboardingOpen: open,
  );
  if (demo) {
    membership['team'] = {
      ...(membership['team'] as Map<String, dynamic>),
      'is_demo': true,
    };
  }
  return membership;
}

Finder _key(String key) => find.byKey(ValueKey(key));

/// Start ingelogd met de intro nog niet gezien en wacht op [until].
Future<(ProviderContainer, FakeHttpAdapter, _FakeShare)> _start(
  WidgetTester tester, {
  Map<String, dynamic>? membership,
  Map<String, dynamic>? teamLink,
  Map<String, Object>? prefs,
  void Function(FakeHttpAdapter http)? setup,
  Finder? until,
  AppDesign design = AppDesign.classic,
}) async {
  final share = _FakeShare();
  final (container, backend) = await pumpSignedIn(
    tester,
    design: design,
    teams: [membership ?? _trainer()],
    introSeen: false,
    prefs: prefs,
    overrides: [shareServiceProvider.overrideWithValue(share)],
    setup: (http) {
      http.on(_link, 200, teamLink ?? PmFixtures.teamLink());
      setup?.call(http);
    },
    waitFor: until ?? _key('intro-screen'),
  );
  return (container, backend.http, share);
}

String _location(ProviderContainer container) =>
    container.read(routerProvider).state.uri.path;

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pumpAndSettle();
  await tester.tap(_key(key));
  await tester.pumpAndSettle();
}

Future<void> _settleToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('nieuwe stijl: Daan loodst je erdoor, in plaats van het icoon', (
    tester,
  ) async {
    await _start(
      tester,
      design: AppDesign.next,
      until: _key('intro-invite-active'),
    );
    final daan = tester.widget<PresenterSays>(
      find.descendant(
        of: _key('intro-step-invite'),
        matching: find.byType(PresenterSays),
      ),
    );
    expect(daan.text, startsWith('Hoi, ik ben Daan.'));
    expect(
      find.descendant(
        of: _key('intro-step-invite'),
        matching: find.byType(IntroBadge),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _key('intro-step-invite'),
        matching: find.byType(Glyph),
      ),
      findsNothing,
    );
  });

  testWidgets('klassieke stijl: het icoon, geen Daan', (tester) async {
    await _start(tester, until: _key('intro-invite-active'));
    expect(find.byType(PresenterSays), findsNothing);
  });

  group('wanneer de intro opent', () {
    testWidgets('trainer met open onboarding: intro op stap 1, geen agenda', (
      tester,
    ) async {
      final (container, _, _) = await _start(
        tester,
        until: _key('intro-invite-active'),
      );

      expect(_location(container), AppRoutes.intro);
      expect(_key('intro-step-invite'), findsOneWidget);
      expect(find.text('Nodig je team uit'), findsOneWidget);
      expect(_key('intro-dots-0'), findsOneWidget);
      expect(_key('intro-later'), findsOneWidget);
      expect(_key('glass-tab-bar'), findsNothing);
      expect(find.byKey(const ValueKey('agenda-title')), findsNothing);
    });

    testWidgets('demo-team: geen intro, ook niet via de route', (tester) async {
      final (container, _, _) = await _start(
        tester,
        membership: _trainer(demo: true),
        until: find.byKey(const Key('glass-tab-bar')),
      );
      expect(_location(container), AppRoutes.agenda);
      expect(_key('intro-screen'), findsNothing);

      container.read(routerProvider).go(AppRoutes.intro);
      await tester.pumpAndSettle();
      expect(_location(container), AppRoutes.agenda);
    });

    testWidgets('onboarding al klaar: geen intro', (tester) async {
      final (container, _, _) = await _start(
        tester,
        membership: _trainer(open: false),
        until: find.byKey(const Key('glass-tab-bar')),
      );
      expect(_location(container), AppRoutes.agenda);
      expect(_key('intro-screen'), findsNothing);
    });

    testWidgets('speler van een nieuw team: geen trainer-intro', (
      tester,
    ) async {
      final (container, _, _) = await _start(
        tester,
        membership: ApiFixtures.membership(onboardingOpen: true),
        until: find.byKey(const Key('glass-tab-bar')),
      );
      expect(_location(container), AppRoutes.agenda);
      container.read(routerProvider).go(AppRoutes.intro);
      await tester.pumpAndSettle();
      expect(_location(container), AppRoutes.agenda);
    });

    testWidgets('al gezien: meteen de agenda', (tester) async {
      final (container, _, _) = await _start(
        tester,
        prefs: {_seenKey: true},
        until: find.byKey(const Key('glass-tab-bar')),
      );
      expect(_location(container), AppRoutes.agenda);
    });
  });

  group('stap 1: team uitnodigen', () {
    testWidgets('"Deel in WhatsApp" deelt het teamlinkbericht met de link', (
      tester,
    ) async {
      final (_, _, share) = await _start(
        tester,
        until: _key('intro-invite-active'),
      );

      await _tap(tester, 'intro-invite-share');

      expect(share.shared, hasLength(1));
      expect(share.shared.single.text, contains('Vogels 3'));
      expect(share.shared.single.text, endsWith(_url));
      expect(share.shared.single.subject, 'Doe mee met Vogels 3');
      expect(_key('intro-invite-how'), findsOneWidget);
    });

    testWidgets('kopiëren zet hetzelfde bericht klaar', (tester) async {
      final (_, _, share) = await _start(
        tester,
        until: _key('intro-invite-active'),
      );

      await _tap(tester, 'intro-invite-copy');

      expect(share.copied.single, endsWith(_url));
      expect(find.text('Gekopieerd'), findsOneWidget);
      await _settleToast(tester);
    });

    testWidgets('QR-code in een sheet', (tester) async {
      await _start(tester, until: _key('intro-invite-active'));

      await _tap(tester, 'intro-invite-qr');

      final qr = tester.widget<QrImageView>(_key('tl-qr'));
      expect(qr.semanticsLabel, 'QR-code naar de teamlink van Vogels 3');
    });

    for (final state in ['expired', 'none']) {
      testWidgets('geen werkende link ($state): aanmaken en dan delen', (
        tester,
      ) async {
        final (_, http, share) = await _start(
          tester,
          teamLink: PmFixtures.teamLink(state: state),
          setup: (http) => http.on(_create, 201, PmFixtures.teamLink()),
          until: _key('intro-invite-no-link'),
        );
        expect(_key('intro-invite-share'), findsNothing);

        await _tap(tester, 'intro-invite-create');

        expect(http.requestsTo(_create), hasLength(1));
        expect(_key('intro-invite-active'), findsOneWidget);
        await _tap(tester, 'intro-invite-share');
        expect(share.shared.single.text, endsWith(_url));
      });
    }

    testWidgets('ingetrokken link: eigen uitleg en aanmaken', (tester) async {
      await _start(
        tester,
        teamLink: PmFixtures.teamLink(state: 'revoked'),
        until: _key('intro-invite-revoked'),
      );
      expect(find.textContaining('ingetrokken'), findsOneWidget);
      expect(_key('intro-invite-create'), findsOneWidget);
    });

    testWidgets('aanmaken mislukt: fouttoast, knop blijft', (tester) async {
      await _start(
        tester,
        teamLink: PmFixtures.teamLink(state: 'expired'),
        setup: (http) =>
            http.on(_create, 500, const {'message': 'Server error'}),
        until: _key('intro-invite-no-link'),
      );

      await _tap(tester, 'intro-invite-create');

      expect(find.text('Dat lukte niet'), findsOneWidget);
      expect(_key('intro-invite-create'), findsOneWidget);
      await _settleToast(tester);
    });

    testWidgets('laden mislukt: foutmelding met opnieuw proberen', (
      tester,
    ) async {
      final (_, http, _) = await _start(
        tester,
        setup: (http) => http.on(_link, 500, const {'message': 'Kapot'}),
        until: _key('intro-invite-error'),
      );

      http.on(_link, 200, PmFixtures.teamLink());
      await _tap(tester, 'intro-invite-retry');

      expect(_key('intro-invite-active'), findsOneWidget);
    });
  });

  group('doorbladeren en overslaan', () {
    testWidgets('Volgende toont boetes & taken en opstelling & live, '
        'afronden gaat naar de agenda', (tester) async {
      final (container, http, _) = await _start(
        tester,
        until: _key('intro-invite-active'),
      );

      await _tap(tester, 'intro-next');
      expect(_key('intro-step-fines'), findsOneWidget);
      expect(find.text('Boetes en taken regelen zichzelf'), findsOneWidget);
      expect(_key('intro-dots-1'), findsOneWidget);
      expect(_key('intro-later'), findsOneWidget);

      await _tap(tester, 'intro-next');
      expect(_key('intro-step-lineup'), findsOneWidget);
      expect(find.text('Opstelling en live'), findsOneWidget);
      expect(find.text('Naar de app'), findsOneWidget);

      await _tap(tester, 'intro-next');
      await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));

      expect(_location(container), AppRoutes.agenda);
      final prefs = container.read(onboardingIntroStoreProvider);
      expect(prefs.isSeen(7, 3), isTrue);
      // De onboarding zelf blijft open.
      expect(http.requestsTo('POST /teams/3/onboarding/complete'), isEmpty);
    });

    for (final page in [0, 1, 2]) {
      testWidgets('"Later" op stap ${page + 1}: agenda, en na een herstart '
          'geen intro meer', (tester) async {
        final (container, _, _) = await _start(
          tester,
          until: _key('intro-invite-active'),
        );
        for (var i = 0; i < page; i++) {
          await _tap(tester, 'intro-next');
        }
        expect(_key('intro-dots-$page'), findsOneWidget);

        await _tap(tester, 'intro-later');
        await pumpUntilFound(tester, find.byKey(const Key('glass-tab-bar')));
        expect(_location(container), AppRoutes.agenda);

        // Herstart: een verse app met wat er in SharedPreferences staat.
        final saved = container.read(sharedPreferencesProvider);
        expect(saved.getBool(_seenKey), isTrue);
        final prefs = {for (final k in saved.getKeys()) k: saved.get(k)!};
        await tester.pumpWidget(const SizedBox());
        final (restarted, _, _) = await _start(
          tester,
          prefs: prefs,
          until: find.byKey(const Key('glass-tab-bar')),
        );
        expect(_location(restarted), AppRoutes.agenda);
        expect(_key('intro-screen'), findsNothing);
      });
    }

    testWidgets('gezien is per team: wisselen naar een ander nieuw team '
        'toont hem daar nog', (tester) async {
      final (container, backend) = await pumpSignedIn(
        tester,
        teams: [_trainer(), ApiFixtures.zwaluwenMembership()],
        introSeen: false,
        prefs: {_seenKey: true},
        setup: (http) =>
            http.on('GET /teams/9/teamlink', 200, PmFixtures.teamLink()),
      );
      expect(_location(container), AppRoutes.agenda);

      await container.read(currentTeamIdProvider.notifier).select(9);
      container.read(routerProvider).go(AppRoutes.home);
      await pumpUntilFound(tester, _key('intro-invite-active'));

      expect(_location(container), AppRoutes.intro);
      expect(backend.http.requestsTo('GET /teams/9/teamlink'), hasLength(1));
    });
  });
}
