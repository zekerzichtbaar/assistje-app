import 'package:assistje/core/api/api_client.dart';
import 'package:assistje/core/api/api_exception.dart';
import 'package:assistje/features/wrapped/data/wrapped_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

void main() {
  late TestBackend backend;
  late WrappedRepository repository;

  setUp(() async {
    backend = TestBackend(token: '12|abc');
    await backend.init();
    final container = backend.container();
    addTearDown(container.dispose);
    repository = WrappedRepository(container.read(apiClientProvider));
  });

  test('fetch leest editie, seizoen en opened_at', () async {
    backend.http.on('GET /teams/3/wrapped', 200, {
      'data': {'edition': 'winter', 'season': '26/27', 'opened_at': null},
    });

    final status = await repository.fetch(3);

    expect(status?.isWinter, isTrue);
    expect(status?.season, '26/27');
    expect(status?.openedAt, isNull);
  });

  test('fetch: 404 betekent geen Wrapped, geen fout', () async {
    backend.http.on('GET /teams/3/wrapped', 404, {'message': 'Not Found'});

    expect(await repository.fetch(3), isNull);
  });

  test('session geeft de eenmalige inloglink', () async {
    backend.http.on('POST /teams/3/wrapped/session', 200, {
      'data': {
        'url': 'https://vogels-3.assistje.nl/magic/abc?next=%2Fwrapped',
        'expires_in': 1800,
      },
    });

    final url = await repository.session(3);

    expect(url.host, 'vogels-3.assistje.nl');
    expect(url.queryParameters['next'], '/wrapped');
  });

  test('session zonder Wrapped gooit NotFoundException', () async {
    backend.http.on('POST /teams/3/wrapped/session', 404, {
      'message': 'Not Found',
    });

    expect(repository.session(3), throwsA(isA<NotFoundException>()));
  });
}
