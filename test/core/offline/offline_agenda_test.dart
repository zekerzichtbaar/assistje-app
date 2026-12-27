import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:assistje/app.dart';
import 'package:assistje/core/auth/auth_controller.dart';
import 'package:assistje/core/offline/offline_store.dart';
import 'package:assistje/core/session/models/me.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:assistje/features/agenda/application/agenda_controller.dart';
import 'package:assistje/features/agenda/data/models/agenda_models.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_b4.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../../helpers/test_app.dart';

/// Opening the app without internet: the last agenda, only to read.
void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('offline_test'));
  tearDown(() => dir.deleteSync(recursive: true));

  const agendaPath = 'GET /teams/3/agenda';
  final agenda = ApiFixtures.agendaResponse(
    upcoming: [
      ApiFixtures.agendaEvent(
        type: 'training',
        title: 'Training op veld 2',
        myStatus: 'absent',
      ),
    ],
    upcomingDuties: const [],
    birthdays: const [],
  );

  void offline(FakeHttpAdapter http, String route) =>
      http.routes[route] = (request) => throw DioException(
        requestOptions: request.options,
        type: DioExceptionType.connectionError,
        error: const SocketException('geen verbinding'),
      );

  List<String> kept() =>
      [for (final f in dir.listSync()) f.uri.pathSegments.last]..sort();

  Future<(ProviderContainer, TestBackend)> start({
    bool online = true,
    List<Map<String, dynamic>>? teams,
    bool settle = true,
  }) async {
    final backend = TestBackend(token: '12|abc');
    await backend.init();
    if (online) {
      backend.http
        ..on('GET /me', 200, ApiFixtures.meResponse(teams: teams))
        ..on(agendaPath, 200, agenda);
    } else {
      offline(backend.http, 'GET /me');
      offline(backend.http, agendaPath);
    }
    final container = ProviderContainer(
      overrides: [
        ...backend.overrides,
        offlineStoreProvider.overrideWithValue(OfflineStore(dir)),
      ],
      retry: (_, _) => null,
    );
    addTearDown(container.dispose);
    container.listen(meProvider, (_, _) {});
    if (settle) {
      await pumpEventQueue(times: 50);
      container.listen(agendaControllerProvider(3), (_, _) {});
      await pumpEventQueue(times: 50);
    }
    return (container, backend);
  }

  AgendaState? agendaOf(ProviderContainer c) =>
      c.read(agendaControllerProvider(3)).value;

  test('de volgende start zonder internet toont de laatste agenda', () async {
    final (first, _) = await start();
    expect(agendaOf(first)!.copyFrom, isNull);
    first.dispose();

    final (second, backend) = await start(online: false);
    expect(second.read(meProvider).value?.teams.single.team.id, 3);
    final shown = agendaOf(second)!;
    expect(shown.copyFrom, isNotNull);
    expect(shown.data.upcoming.single.title, 'Training op veld 2');

    // No queue: an answer without internet fails and is put back.
    offline(
      backend.http,
      'PATCH /teams/3/events/${shown.data.upcoming.single.id}/attendance',
    );
    final outcome = await second
        .read(agendaControllerProvider(3).notifier)
        .rsvp(shown.data.upcoming.single.id, AttendanceStatus.present);
    expect((outcome as RsvpFailed).message, contains('Geen verbinding'));
    await pumpEventQueue();
    expect(
      agendaOf(second)!.data.upcoming.single.myStatus,
      AttendanceStatus.absent,
    );

    backend.http.on(agendaPath, 200, agenda);
    await second.read(agendaControllerProvider(3).notifier).refresh();
    expect(agendaOf(second)!.copyFrom, isNull);
  });

  test('zonder kopie blijft het foutscherm', () async {
    final (container, _) = await start(online: false);
    expect(container.read(meProvider).hasError, isTrue);
  });

  test('het adres van de agendafeed komt niet op het toestel', () async {
    final (container, _) = await start();
    final feed = agendaOf(container)!.data.agendaFeedUrl;
    expect(feed, isNotNull);
    for (final file in dir.listSync().cast<File>()) {
      expect(file.readAsStringSync(), isNot(contains(jsonEncode(feed))));
    }
  });

  final leaving = <String, Future<void> Function(AuthController)>{
    'uitloggen': (auth) => auth.logout(),
    'een verlopen sessie': (auth) async => auth.handleUnauthorized(),
    'een ander account': (auth) => auth.adoptToken('9|b'),
  };
  for (final MapEntry(key: name, value: leave) in leaving.entries) {
    test(
      '$name wist alles, ook van een antwoord dat nog onderweg was',
      () async {
        final (container, backend) = await start();
        expect(kept(), ['agenda-7-3.json', 'me.json']);
        final late_ = Completer<void>();
        backend.http.holds[agendaPath] = late_.future;
        final refresh = container
            .read(agendaControllerProvider(3).notifier)
            .refresh();
        await pumpEventQueue();
        // The next person has no connection either.
        offline(backend.http, 'GET /me');
        backend.http.on('POST /auth/logout', 204);
        await leave(container.read(authControllerProvider.notifier));
        late_.complete();
        await refresh;
        await pumpEventQueue(times: 50);
        expect(kept(), isEmpty);
        expect(container.read(meProvider), isNot(isA<AsyncData<Me>>()));
      },
    );
  }

  test('niet meer in een team: die agenda gaat weg', () async {
    final (container, backend) = await start(
      teams: [ApiFixtures.membership(), ApiFixtures.zwaluwenMembership()],
    );
    expect(kept(), contains('agenda-7-3.json'));
    backend.http.on(
      'GET /me',
      200,
      ApiFixtures.meResponse(teams: [ApiFixtures.zwaluwenMembership()]),
    );
    await container.read(meProvider.notifier).refreshQuietly();
    expect(kept(), ['me.json']);
  });

  for (final broken in [
    '',
    '{"v":1,"at":"20',
    '[]',
    '{"v":0}',
    '{"v":1,"at":"2026-12-26T10:00:00Z","body":{"user":5,"data":{"upcoming":[{}]}}}',
  ]) {
    test('beschadigd of oud bestand telt niet: $broken', () async {
      final (first, _) = await start();
      first.dispose();
      for (final file in dir.listSync().cast<File>()) {
        if (!file.path.endsWith('me.json')) file.writeAsStringSync(broken);
      }
      final (second, _) = await start(online: false);
      expect(second.read(agendaControllerProvider(3)).hasError, isTrue);

      File('${dir.path}/me.json').writeAsStringSync(broken);
      final (third, _) = await start(online: false);
      expect(third.read(meProvider).hasError, isTrue);
    });
  }

  testWidgets('trage lijn: eerst de kopie, daarna vanzelf de nieuwe', (
    tester,
  ) async {
    final (first, _) = (await tester.runAsync(start))!;
    first.dispose();
    final answer = Completer<void>();
    final (container, _) = await pumpSignedIn(
      tester,
      teams: [ApiFixtures.membership()],
      setup: (http) => http.holds[agendaPath] = answer.future,
      overrides: [offlineStoreProvider.overrideWithValue(OfflineStore(dir))],
    );
    final note = find.byKey(const ValueKey('agenda-copy-note'));
    // The skeleton keeps moving until the copy takes over.
    await pumpUntilFound(tester, note);
    expect(find.textContaining('Bijgewerkt om'), findsOneWidget);
    answer.complete();
    await tester.pumpAndSettle();
    expect(note, findsNothing);
    expect(container.read(agendaControllerProvider(3)).value!.copyFrom, isNull);
  });

  test('een wedstrijd die bezig was: geen klok en geen eindstand', () async {
    final live = ApiFixtures.agendaResponse(
      upcoming: [ApiFixtures.agendaEvent(isLive: true)],
    );
    final backend = TestBackend(token: '12|abc');
    await backend.init();
    backend.http
      ..on('GET /me', 200, ApiFixtures.meResponse())
      ..on(agendaPath, 200, live);
    final container = ProviderContainer(
      overrides: [
        ...backend.overrides,
        offlineStoreProvider.overrideWithValue(OfflineStore(dir)),
      ],
    );
    addTearDown(container.dispose);
    container.listen(meProvider, (_, _) {});
    await pumpEventQueue(times: 50);
    container.listen(agendaControllerProvider(3), (_, _) {});
    await pumpEventQueue(times: 50);
    expect(agendaOf(container)!.data.upcoming.single.isLive, isTrue);

    final (second, _) = await start(online: false);
    final event = agendaOf(second)!.data.upcoming.single;
    expect(event.isLive, isFalse);
    expect(event.homeScore, isNull);
    expect(event.awayScore, isNull);
  });

  testWidgets('internet terug: de agenda ververst zichzelf', (tester) async {
    final (first, _) = (await tester.runAsync(start))!;
    first.dispose();
    final (container, backend) = (await tester.runAsync(
      () => start(online: false, settle: false),
    ))!;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AssistjeApp(),
      ),
    );
    final note = find.byKey(const ValueKey('agenda-copy-note'));
    await pumpUntilFound(tester, note);
    // Only to read: answering waits for the real agenda.
    bool canAnswer() => tester
        .widgetList<B4RsvpDots>(find.byType(B4RsvpDots))
        .single
        .interactive(AttendanceStatus.present);
    expect(canAnswer(), isFalse);
    backend.http
      ..on('GET /me', 200, ApiFixtures.meResponse())
      ..on(agendaPath, 200, agenda);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(note, findsNothing);
    expect(canAnswer(), isTrue);
  });
}
