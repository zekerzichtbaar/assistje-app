import 'dart:async';

import 'package:assistje/app.dart';
import 'package:assistje/core/api/api_client.dart';
import 'package:assistje/core/offline/offline_store.dart';
import 'package:assistje/core/push/push_messaging.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixture.dart';
import 'waits.dart';

/// Start de echte app zoals `main.dart`, maar altijd uitgelogd: de Keychain
/// (het API-token) overleeft een herinstallatie op de simulator, dus die en de
/// SharedPreferences (gekozen team, thema) gaan eerst leeg.
Future<ProviderContainer> startApp(WidgetTester tester) async {
  await const FlutterSecureStorage().deleteAll();
  await (await SharedPreferences.getInstance()).clear();
  (await openOfflineStore()).clear();
  return _launch(tester);
}

/// The next cold start: the same device, still signed in. [adapter] replaces
/// the network.
Future<ProviderContainer> restartApp(
  WidgetTester tester, {
  HttpClientAdapter? adapter,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  return _launch(tester, adapter: adapter);
}

Future<ProviderContainer> _launch(
  WidgetTester tester, {
  HttpClientAdapter? adapter,
}) async {
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(
        await SharedPreferences.getInstance(),
      ),
      offlineStoreProvider.overrideWithValue(await openOfflineStore()),
      // Geen Firebase in e2e: push staat uit, geen toestemmingsvraag.
      pushMessagingProvider.overrideWithValue(null),
      if (adapter != null) apiHttpAdapterProvider.overrideWithValue(adapter),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const AssistjeApp()),
  );
  return container;
}

/// Start de app en log in als [role] (`trainer`, `player`, `spectator`) via
/// het echte scherm: e-mailadres → code (verstuurt zichzelf bij 6 cijfers) →
/// Agenda.
Future<ProviderContainer> startSignedIn(
  WidgetTester tester, {
  required String role,
}) async {
  final container = await startApp(tester);
  final login = E2eLogin.forRole(role);

  await enterInto(
    tester,
    find.byKey(const ValueKey('login-email')),
    login.email,
  );
  await tapOn(tester, find.text('Stuur mij een code'));
  await enterInto(tester, find.byKey(const ValueKey('login-code')), login.code);
  // Een trainer van een team met open onboarding (of een speler die net
  // lid werd) krijgt eerst een intro: die slaan de e2e-tests over. Beide
  // intro's hebben dezelfde "Later"-knop (`intro-later`).
  await waitFor(
    tester,
    find.byWidgetPredicate(
      (w) =>
          w.key == const ValueKey('agenda-title') ||
          w.key == const ValueKey('intro-later'),
    ),
    timeout: const Duration(seconds: 30),
  );
  if (find.byKey(const ValueKey('intro-later')).evaluate().isNotEmpty) {
    await tapOn(tester, find.byKey(const ValueKey('intro-later')));
    await waitFor(
      tester,
      find.byKey(const ValueKey('agenda-title')),
      timeout: const Duration(seconds: 30),
    );
  }
  await acceptTerms(tester);
  return container;
}

/// A fresh account has to accept the terms first: that gate covers the whole
/// app and swallows every tap otherwise. Does nothing when it is not there.
Future<void> acceptTerms(WidgetTester tester) async {
  await pumpFor(tester, const Duration(seconds: 1));
  final accept = find.byKey(const Key('terms-accept'));
  if (accept.evaluate().isEmpty) return;
  await tapOn(tester, accept);
  await waitUntil(
    tester,
    () => accept.evaluate().isEmpty,
    what: 'voorwaarden geaccepteerd',
  );
}

/// Fills in "Ziek" when the team asks for a reason on declining (feature
/// "reden bij afmelden"). Does nothing without that sheet.
Future<void> giveAbsenceReason(WidgetTester tester) async {
  await pumpFor(tester, const Duration(seconds: 1));
  final quick = find.byKey(const ValueKey('reason-quick-Ziek'));
  final input = find.byKey(const ValueKey('reason-input'));
  if (quick.evaluate().isNotEmpty) {
    await tapOn(tester, quick);
  } else if (input.evaluate().isNotEmpty) {
    await enterInto(tester, input, 'Ziek');
  } else {
    return;
  }
  await tapOn(tester, find.byKey(const ValueKey('reason-submit')));
}

/// Opent een event: via de kaart in de agenda als die te vinden is, anders
/// direct via de router (zelfde scherm, bv. een live wedstrijd die al onder
/// "Verleden" staat).
Future<void> openEvent(
  WidgetTester tester,
  ProviderContainer container,
  int eventId,
) async {
  final card = find.byKey(ValueKey('e-$eventId'));
  final found = await scrollTo(
    tester,
    card,
    within: find.byKey(const ValueKey('agenda-screen')),
    required: false,
  );
  if (found) {
    // Linksboven tikken: midden op de kaart zitten de RSVP-knoppen.
    await tester.tapAt(tester.getTopLeft(card) + const Offset(24, 20));
    await tester.pump();
  } else {
    unawaited(container.read(routerProvider).push('/events/$eventId'));
  }
  await waitFor(tester, find.byKey(const ValueKey('event-detail-title')));
}

/// Naar een item onder de tab *Meer* (`menu-<naam>`).
Future<void> openFromMore(WidgetTester tester, String menuKey) async {
  await tapOn(tester, find.byKey(const ValueKey('tab-more')));
  final item = find.byKey(ValueKey(menuKey));
  await scrollTo(tester, item, within: find.byKey(const ValueKey('more-list')));
  await tapOn(tester, item);
}
