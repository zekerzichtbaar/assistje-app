import 'package:assistje/core/auth/auth_controller.dart';
import 'package:assistje/core/session/models/team.dart';
import 'package:assistje/features/join/application/pending_join.dart';
import 'package:assistje/features/join/data/models/join_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';
import 'join_fixtures.dart';

/// De opslag van een lopende join (bestaand account, code nog niet
/// ingevuld): wat erin gaat, wat eruit komt, en wanneer hij vervalt.

final _now = DateTime.utc(2026, 9, 1, 19, 30);

final _link = JoinLink(team: Team.fromJson(JoinFixtures.team()));

Future<(ProviderContainer, TestBackend)> _container({String? token}) async {
  final backend = TestBackend(token: token);
  await backend.init();
  final container = ProviderContainer(
    overrides: [
      ...backend.overrides,
      pendingJoinClockProvider.overrideWithValue(() => _now),
    ],
  );
  addTearDown(container.dispose);
  return (container, backend);
}

/// Wacht tot het token gelezen is (status niet meer onbekend).
Future<void> _settle(ProviderContainer container) async {
  for (var i = 0; i < 10; i++) {
    if (container.read(authControllerProvider) != AuthStatus.unknown) return;
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test('opslaan en teruglezen: zelfde keuze, pad naar de teamlink', () async {
    final (container, backend) = await _container();
    container.read(pendingJoinProvider);
    await container
        .read(pendingJoinProvider.notifier)
        .save(
          token: JoinFixtures.token,
          email: 'jeroen@example.com',
          link: _link,
          role: JoinRole.player,
          playerId: 12,
          name: '  ',
        );

    final raw = backend.prefs.getString(PendingJoinNotifier.storageKey);
    final parsed = PendingJoin.tryParse(raw)!;
    expect(parsed.token, JoinFixtures.token);
    expect(parsed.email, 'jeroen@example.com');
    expect(parsed.teamId, 3);
    expect(parsed.teamName, 'Vogels 3');
    expect(parsed.role, JoinRole.player);
    expect(parsed.playerId, 12);
    expect(parsed.name, isNull);
    expect(parsed.savedAt, _now);
    expect(parsed.path, '/meedoen/${JoinFixtures.token}');
  });

  test('een toeschouwer bewaart nooit een gekozen naam', () async {
    final (container, _) = await _container();
    container.read(pendingJoinProvider);
    await container
        .read(pendingJoinProvider.notifier)
        .save(
          token: JoinFixtures.token,
          email: 'oma@example.com',
          link: _link,
          role: JoinRole.spectator,
          playerId: 12,
          name: ' Oma ',
        );
    final pending = container.read(pendingJoinProvider)!;
    expect(pending.playerId, isNull);
    expect(pending.name, 'Oma');
  });

  test('kapotte of onvolledige opslag telt als niets', () {
    expect(PendingJoin.tryParse(null), isNull);
    expect(PendingJoin.tryParse(''), isNull);
    expect(PendingJoin.tryParse('{kapot'), isNull);
    expect(PendingJoin.tryParse('[]'), isNull);
    expect(
      PendingJoin.tryParse(
        '{"token":"t","email":"a@b.nl","team_id":3,"role":"keeper",'
        '"saved_at":"2026-09-01T19:30:00Z"}',
      ),
      isNull,
    );
  });

  test('uitloggen ruimt hem op, opstarten met een token niet', () async {
    final (container, backend) = await _container(token: '1|abc');
    container.read(pendingJoinProvider);
    await _settle(container);
    expect(container.read(authControllerProvider), AuthStatus.signedIn);

    await container
        .read(pendingJoinProvider.notifier)
        .save(
          token: JoinFixtures.token,
          email: 'jeroen@example.com',
          link: _link,
          role: JoinRole.player,
        );
    expect(container.read(pendingJoinProvider), isNotNull);

    container.read(authControllerProvider.notifier).handleUnauthorized();
    await Future<void>.delayed(Duration.zero);
    expect(container.read(pendingJoinProvider), isNull);
    expect(backend.prefs.containsKey(PendingJoinNotifier.storageKey), isFalse);
  });
}
