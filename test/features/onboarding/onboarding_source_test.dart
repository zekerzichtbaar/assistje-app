import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:assistje/core/attribution/install_referrer.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/daan_bubble.dart';
import 'package:assistje/features/onboarding/application/onboarding_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../player_management/pm_fixtures.dart';
import 'onboarding_fixtures.dart';

/// "Hoe ken je Assistje?": Daan vraagt het één keer op "Aan de slag"; een
/// keuze gaat als `attribution` naar `POST onboarding/attribution`.

const _show = 'GET /teams/3/onboarding';
const _attribution = 'POST /teams/3/onboarding/attribution';

/// Gebruiker 7 (`ApiFixtures.meResponse`), team 3.
final _asked = OnboardingSource.askedKey(7, 3);
final _pending = OnboardingSource.pendingKey(7, 3);

Finder _key(String key) => find.byKey(ValueKey(key));

class _FakeReferrer implements InstallReferrerSource {
  const _FakeReferrer(this.raw);

  final String? raw;

  @override
  Future<String?> read() async => raw;
}

/// Een winkellink die pas later gelezen is (bijvoorbeeld na een herstart
/// vanaf het codescherm, zonder het inlogscherm).
class _SlowReferrer implements InstallReferrerSource {
  final completer = Completer<String?>();

  @override
  Future<String?> read() => completer.future;
}

Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  Map<String, Object>? prefs,
  String? referrer,
  InstallReferrerSource? referrerSource,
  Map<String, dynamic>? membership,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [
      membership ??
          ApiFixtures.membership(role: 'trainer', onboardingOpen: true),
    ],
    prefs: prefs,
    overrides: [
      installReferrerSourceProvider.overrideWithValue(
        referrerSource ?? _FakeReferrer(referrer),
      ),
    ],
    setup: (http) {
      http
        ..on(
          _show,
          200,
          OnboardingFixtures.checklist(
            teamDone: false,
            scheduleDone: false,
            withMatch: false,
          ),
        )
        ..on('GET /teams/3/teamlink', 200, PmFixtures.teamLink())
        ..on(_attribution, 200, {
          'data': {'saved': true},
        });
      setup?.call(http);
    },
  );
  // Zoals bij de echte app: de winkellink is bij het opstarten meestal al
  // gelezen.
  if (referrerSource == null) {
    await container.read(installReferrerProvider.future);
  }
  container.read(routerProvider).go(AppRoutes.onboarding);
  await pumpUntilFound(tester, _key('onboarding-steps'));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Even naar de agenda en weer terug naar "Aan de slag".
Future<void> _revisit(WidgetTester tester, ProviderContainer container) async {
  container.read(routerProvider).go(AppRoutes.home);
  await tester.pumpAndSettle();
  container.read(routerProvider).go(AppRoutes.onboarding);
  await pumpUntilFound(tester, _key('onboarding-steps'));
  await tester.pumpAndSettle();
}

void _expectNoErrorText() {
  expect(find.textContaining('Exception'), findsNothing);
  expect(find.textContaining('mislukt'), findsNothing);
  expect(find.textContaining('500'), findsNothing);
}

void main() {
  testWidgets('Daan vraagt het onderaan, met de vijf keuzes en overslaan', (
    tester,
  ) async {
    await _open(tester);

    final question = _key('onboarding-source');
    expect(question, findsOneWidget);
    final daan = tester.widget<DaanBubble>(
      find.descendant(of: question, matching: find.byType(DaanBubble)),
    );
    expect(daan.text, contains('Hoe ken je Assistje?'));
    for (final (name, label) in [
      ('instagram', 'Instagram'),
      ('tiktok', 'TikTok'),
      ('daan', 'Via Daan Boom'),
      ('otherTeam', 'Via een ander team'),
      ('other', 'Anders'),
    ]) {
      expect(
        find.descendant(
          of: _key('onboarding-source-$name'),
          matching: find.text(label),
        ),
        findsOneWidget,
      );
      // Tikvlak minstens 44 hoog.
      expect(
        tester.getSize(_key('onboarding-source-$name')).height,
        greaterThanOrEqualTo(44),
      );
    }
    expect(_key('onboarding-source-skip'), findsOneWidget);
    // Onder de stappen, boven de afrondknop.
    expect(
      tester.getTopLeft(question).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(_key('onboarding-steps')).dy),
    );
    expect(
      tester.getBottomLeft(question).dy,
      lessThan(tester.getTopLeft(_key('onboarding-later')).dy),
    );
  });

  testWidgets('een keuze stuurt de bron als attribution; Daan bedankt en de '
      'vraag komt niet terug', (tester) async {
    final (container, http) = await _open(tester);

    await _tap(tester, _key('onboarding-source-instagram'));

    final requests = http.requestsTo(_attribution);
    expect(requests, hasLength(1));
    expect(requests.single.body, {
      'attribution': {
        'utm_source': 'instagram',
        'utm_medium': 'zelf-opgegeven',
      },
    });
    expect(_key('onboarding-source'), findsNothing);
    expect(_key('onboarding-source-thanks'), findsOneWidget);
    expect(
      find.text('Dank je! Zo weten we hoe trainers ons vinden.'),
      findsOne,
    );

    final prefs = container.read(sharedPreferencesProvider);
    expect(prefs.getBool(_asked), isTrue);
    expect(prefs.getString(_pending), isNull);

    await _revisit(tester, container);
    expect(_key('onboarding-source'), findsNothing);
    expect(_key('onboarding-source-thanks'), findsNothing);
    expect(http.requestsTo(_attribution), hasLength(1));
  });

  for (final source in SignupSource.values) {
    testWidgets('${source.name} reist als utm_source ${source.utmSource}', (
      tester,
    ) async {
      final (_, http) = await _open(tester);
      await _tap(tester, _key('onboarding-source-${source.name}'));
      final body = http.requestsTo(_attribution).single.body! as Map;
      expect((body['attribution'] as Map)['utm_source'], source.utmSource);
    });
  }

  testWidgets('overslaan: geen request, de vraag is weg en komt niet terug', (
    tester,
  ) async {
    final (container, http) = await _open(tester);

    await _tap(tester, _key('onboarding-source-skip'));

    expect(_key('onboarding-source'), findsNothing);
    expect(_key('onboarding-source-thanks'), findsNothing);
    expect(http.requestsTo(_attribution), isEmpty);
    expect(container.read(sharedPreferencesProvider).getBool(_asked), isTrue);

    await _revisit(tester, container);
    expect(_key('onboarding-source'), findsNothing);
    expect(http.requestsTo(_attribution), isEmpty);
  });

  testWidgets('na een herstart (al gevraagd) komt de vraag niet terug', (
    tester,
  ) async {
    final (_, http) = await _open(tester, prefs: {_asked: true});

    expect(_key('onboarding-source'), findsNothing);
    expect(http.requestsTo(_attribution), isEmpty);
  });

  testWidgets('een serverfout: geen rode balk of technische tekst, en niet '
      'blijven zeuren', (tester) async {
    final (container, http) = await _open(
      tester,
      setup: (http) => http.on(_attribution, 500, {'message': 'Server Error'}),
    );

    await _tap(tester, _key('onboarding-source-tiktok'));

    expect(http.requestsTo(_attribution), hasLength(1));
    expect(_key('onboarding-source-thanks'), findsOneWidget);
    _expectNoErrorText();
    final prefs = container.read(sharedPreferencesProvider);
    expect(prefs.getBool(_asked), isTrue);
    expect(prefs.getString(_pending), isNull);

    await _revisit(tester, container);
    expect(_key('onboarding-source'), findsNothing);
    expect(http.requestsTo(_attribution), hasLength(1));
  });

  testWidgets('een netwerkfout: de keuze blijft bewaard en gaat bij het '
      'volgende bezoek stil alsnog mee', (tester) async {
    final (container, http) = await _open(
      tester,
      setup: (http) =>
          http.routes[_attribution] = (request) => throw DioException(
            requestOptions: request.options,
            type: DioExceptionType.connectionError,
            error: const SocketException('geen verbinding'),
          ),
    );

    await _tap(tester, _key('onboarding-source-daan'));

    expect(_key('onboarding-source-thanks'), findsOneWidget);
    _expectNoErrorText();
    final prefs = container.read(sharedPreferencesProvider);
    expect(prefs.getBool(_asked), isTrue);
    expect(jsonDecode(prefs.getString(_pending)!), {
      'utm_source': 'daan-boom',
      'utm_medium': 'zelf-opgegeven',
    });

    // Volgende bezoek, verbinding terug: de vraag niet, het antwoord wel.
    http.on(_attribution, 200, {
      'data': {'saved': true},
    });
    await _revisit(tester, container);
    expect(_key('onboarding-source'), findsNothing);
    expect(http.requestsTo(_attribution), hasLength(2));
    expect(http.requestsTo(_attribution).last.body, {
      'attribution': {
        'utm_source': 'daan-boom',
        'utm_medium': 'zelf-opgegeven',
      },
    });
    expect(prefs.getString(_pending), isNull);
  });

  testWidgets('na een herstart gaat een bewaarde keuze stil alsnog mee', (
    tester,
  ) async {
    final (container, http) = await _open(
      tester,
      prefs: {
        _asked: true,
        _pending: jsonEncode({
          'utm_source': 'tiktok',
          'utm_medium': 'zelf-opgegeven',
        }),
      },
    );

    expect(_key('onboarding-source'), findsNothing);
    expect(http.requestsTo(_attribution).single.body, {
      'attribution': {'utm_source': 'tiktok', 'utm_medium': 'zelf-opgegeven'},
    });
    expect(
      container.read(sharedPreferencesProvider).getString(_pending),
      isNull,
    );
  });

  testWidgets('wist de winkellink het al, dan vraagt Daan het niet', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      referrer: 'utm_source=instagram&utm_campaign=daan-promo',
    );

    expect(_key('onboarding-source'), findsNothing);
    expect(http.requestsTo(_attribution), isEmpty);
  });

  testWidgets('winkellink nog niet gelezen: Daan wacht, en vraagt het niet '
      'als die een bron blijkt te hebben', (tester) async {
    final slow = _SlowReferrer();
    final (container, http) = await _open(tester, referrerSource: slow);
    expect(_key('onboarding-source'), findsNothing);

    slow.completer.complete('utm_source=instagram&utm_campaign=daan-promo');
    await tester.pumpAndSettle();
    expect(_key('onboarding-source'), findsNothing);

    await _revisit(tester, container);
    expect(_key('onboarding-source'), findsNothing);
    expect(http.requestsTo(_attribution), isEmpty);
  });

  testWidgets('winkellink nog niet gelezen en zonder bron: daarna vraagt '
      'Daan het gewoon', (tester) async {
    final slow = _SlowReferrer();
    await _open(tester, referrerSource: slow);
    expect(_key('onboarding-source'), findsNothing);

    slow.completer.complete(null);
    await tester.pumpAndSettle();
    expect(_key('onboarding-source'), findsOneWidget);
  });

  testWidgets('wat de winkellink verder meegaf reist mee met de keuze', (
    tester,
  ) async {
    final (_, http) = await _open(tester, referrer: 'gclid=abc123');

    await _tap(tester, _key('onboarding-source-other'));

    expect(http.requestsTo(_attribution).single.body, {
      'attribution': {
        'gclid': 'abc123',
        'utm_source': 'anders',
        'utm_medium': 'zelf-opgegeven',
      },
    });
  });

  testWidgets('op een demo-team vraagt Daan het niet', (tester) async {
    final membership = ApiFixtures.membership(
      role: 'trainer',
      onboardingOpen: true,
    );
    (membership['team'] as Map<String, dynamic>)['is_demo'] = true;
    final (_, http) = await _open(tester, membership: membership);

    expect(_key('onboarding-source'), findsNothing);
    expect(http.requestsTo(_attribution), isEmpty);
  });

  testWidgets('VoiceOver leest de keuzes als knoppen', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester);

    final pill = _key('onboarding-source-instagram');
    await tester.ensureVisible(pill);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(pill),
      matchesSemantics(
        label: 'Instagram',
        isButton: true,
        hasTapAction: true,
        hasSelectedState: true,
      ),
    );
    handle.dispose();
  });
}
