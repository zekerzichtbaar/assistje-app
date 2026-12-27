import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'fines_fixtures.dart';

const _overview = 'GET /teams/3/fines';
const _give = 'POST /teams/3/fines';
const _pot = 'POST /teams/3/fine-pot';
const _pay = 'POST /teams/3/fines/pay';
const _player17 = 'GET /teams/3/fines/players/17';

Finder _key(String key) => find.byKey(ValueKey(key));

Future<FakeHttpAdapter> _open(
  WidgetTester tester,
  void Function(FakeHttpAdapter http) setup,
) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [
      ApiFixtures.membership(abilities: ['fines'], features: {'fines': true}),
    ],
    setup: (http) {
      http.on(_overview, 200, FinesFixtures.treasurerOverview());
      setup(http);
    },
  );
  unawaited(container.read(routerProvider).push(AppRoutes.fines));
  await pumpUntilFound(tester, _key('fines-screen'));
  await tester.pumpAndSettle();
  return backend.http;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The connection drops the first time; after that [answer].
FakeHandler _dropsOnce(FakeResponse answer) {
  var first = true;
  return (request) {
    if (!first) return answer;
    first = false;
    throw DioException(
      requestOptions: request.options,
      type: DioExceptionType.receiveTimeout,
    );
  };
}

List<Object?> _keys(FakeHttpAdapter http, String route) => [
  for (final r in http.requestsTo(route)) r.options.headers['Idempotency-Key'],
];

Map<String, dynamic> _fine(int id, int cents, String status) => {
  ...FinesFixtures.fine501(status: status),
  'id': id,
  'amount_cents': cents,
};

Map<String, dynamic> _person(
  List<Map<String, dynamic>> fines, {
  bool canPayAll = true,
}) {
  final body = FinesFixtures.player(canManage: true, fines: fines);
  (body['data'] as Map<String, dynamic>)['can_pay_all'] = canPayAll;
  return body;
}

void main() {
  Future<void> fill(WidgetTester tester) async {
    await _tap(tester, _key('fines-give'));
    await _tap(tester, _key('fine-form-person-p17'));
    await _tap(tester, _key('fine-form-type-35'));
    await _tap(tester, _key('fine-form-submit'));
  }

  testWidgets('opnieuw proberen stuurt dezelfde sleutel, een nieuw formulier '
      'een andere', (tester) async {
    final http = await _open(
      tester,
      (http) => http.routes[_give] = _dropsOnce(
        FakeResponse(201, FinesFixtures.recorded()),
      ),
    );

    await fill(tester);
    expect(_key('fine-form-error'), findsOneWidget);
    await _tap(tester, _key('fine-form-submit'));
    expect(_key('fine-form-submit'), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    await fill(tester);
    final keys = _keys(http, _give);
    expect(keys, hasLength(3));
    expect(keys.first, isA<String>());
    expect(keys[1], keys[0]);
    expect(keys[2], isNot(keys[0]));
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('was de boete toch al bewaard, dan zegt het formulier dat en '
      'staat hij in het overzicht', (tester) async {
    const message = 'Dit was de vorige keer toch al opgeslagen.';
    final http = await _open(
      tester,
      (http) => http.routes[_give] = _dropsOnce(
        const FakeResponse(409, {'message': message}),
      ),
    );

    await fill(tester);
    final before = http.requestsTo(_overview).length;
    await _tap(tester, _key('fine-form-submit'));
    expect(find.text(message), findsOneWidget);
    expect(http.requestsTo(_overview).length, before + 1);
  });

  testWidgets('geld in de pot: ook daar dezelfde sleutel', (tester) async {
    final http = await _open(
      tester,
      (http) => http.routes[_pot] = _dropsOnce(
        FakeResponse(201, FinesFixtures.potEntryResponse()),
      ),
    );

    await _tap(tester, _key('fines-add-pot'));
    await tester.enterText(_key('pot-form-amount'), '12,50');
    await tester.enterText(_key('pot-form-description'), 'Krat bier');
    await _tap(tester, _key('pot-form-save'));
    expect(_key('pot-form-error'), findsOneWidget);
    await _tap(tester, _key('pot-form-save'));

    final keys = _keys(http, _pot);
    expect(keys, hasLength(2));
    expect(keys.first, isA<String>());
    expect(keys[1], keys[0]);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('alles betaald: noemt bedrag en periode, en stuurt alleen wat '
      'open in beeld stond', (tester) async {
    final http = await _open(tester, (http) {
      http
        ..on(
          _player17,
          200,
          _person([
            _fine(501, 500, 'open'),
            _fine(502, 250, 'open'),
            _fine(503, 900, 'paid'),
            _fine(504, 800, 'waived'),
          ]),
        )
        ..on(_pay, 200, {
          'data': {'count': 2},
        });
    });

    await _tap(tester, _key('fines-row-p17'));
    await _tap(tester, _key('person-fines-pay-all'));
    final question = find.textContaining('Op betaald zetten?');
    final text = tester.widget<Text>(question).data!;
    expect(text, contains('2 open boetes van Sam de Vries in Q4 2026'));
    expect(text, contains('7,50'));

    // Cancelled: nothing is sent.
    await _tap(tester, _key('fines-confirm-cancel'));
    expect(http.requestsTo(_pay), isEmpty);

    await _tap(tester, _key('person-fines-pay-all'));
    // Someone else adds one while the question is open.
    http.on(_player17, 200, _person([_fine(505, 100, 'open')]));
    await _tap(tester, _key('fines-confirm-ok'));

    expect(http.requestsTo(_pay).single.body, {
      'fine_ids': [501, 502],
      'total_cents': 750,
    });
    expect(_key('fine-505'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('alles betaald terwijl er iets veranderde: melding en de nieuwe '
      'stand', (tester) async {
    final http = await _open(tester, (http) {
      http
        ..on(_player17, 200, _person([_fine(501, 500, 'open')]))
        ..on(_pay, 409, {'message': 'Er is net iets veranderd.'});
    });

    await _tap(tester, _key('fines-row-p17'));
    await _tap(tester, _key('person-fines-pay-all'));
    http.on(_player17, 200, _person([_fine(501, 900, 'open')]));
    await tester.tap(_key('fines-confirm-ok'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Er is net iets veranderd.'), findsOneWidget);
    expect(find.textContaining('9,00'), findsWidgets);
    await tester.pump(const Duration(seconds: 8));
  });

  testWidgets('geen knop zonder open boetes of bij een oudere server', (
    tester,
  ) async {
    final http = await _open(
      tester,
      (http) => http.on(
        _player17,
        200,
        _person([_fine(501, 500, 'open')], canPayAll: false),
      ),
    );
    await _tap(tester, _key('fines-row-p17'));
    expect(_key('fine-501'), findsOneWidget);
    expect(_key('person-fines-pay-all'), findsNothing);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    http.on(_player17, 200, _person([_fine(501, 500, 'paid')]));
    await _tap(tester, _key('fines-row-p17'));
    expect(_key('person-fines-pay-all'), findsNothing);
  });
}
