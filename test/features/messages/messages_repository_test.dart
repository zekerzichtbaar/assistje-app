import 'package:assistje/core/api/api_client.dart';
import 'package:assistje/core/api/api_exception.dart';
import 'package:assistje/features/messages/data/messages_repository.dart';
import 'package:assistje/features/messages/data/models/messages_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';
import 'messages_fixtures.dart';

void main() {
  late FakeHttpAdapter http;
  late MessagesRepository repository;

  setUp(() {
    http = FakeHttpAdapter();
    repository = MessagesRepository(
      ApiClient(
        buildApiDio(
          baseUrl: 'https://assistje.test/api/v1',
          readToken: () async => '12|abc',
          onUnauthorized: () {},
          adapter: http,
        ),
      ),
    );
  });

  test('GET leest berichten, instellingen, historie en links', () async {
    http.on('GET /teams/3/messages', 200, MessagesFixtures.overview());

    final overview = await repository.fetch(3);

    final message = overview.messages.single;
    expect(message.id, 31);
    expect(message.title, 'Training afgelast');
    expect(message.link, '/events/412');
    expect(message.recipientsCount, 18);
    expect(message.senderName, 'Coach Ronald');
    expect(message.sentAtTime, DateTime.utc(2026, 10, 9, 15, 42, 10).toLocal());

    expect(overview.autoSettings.map((s) => s.key), [
      'birthday',
      'rsvp_late_cancel',
    ]);
    final birthday = overview.autoSettings.first;
    expect(birthday.enabled, isTrue);
    expect(birthday.templated, isTrue);
    expect(birthday.placeholderTokens, ['{naam}', '{age}']);
    expect(birthday.isCustomized, isFalse);
    expect(overview.autoSettings.last.templated, isFalse);

    final history = overview.autoHistory.single;
    expect(history.label, 'Verjaardag');
    expect(history.title, 'Gefeliciteerd Sam!');
    expect(history.recipientsCount, 17);

    expect(overview.linkTargets.map((g) => g.label), [
      'Pagina',
      'Uit de agenda',
    ]);
    expect(overview.linkLabel('/team'), 'Teamgenoten');
    expect(overview.linkLabel('/onbekend'), isNull);
    expect(overview.spectatorsCount, 0);
  });

  test('GET leest spectators_count', () async {
    http.on(
      'GET /teams/3/messages',
      200,
      MessagesFixtures.overview(spectators: 4),
    );
    expect((await repository.fetch(3)).spectatorsCount, 4);
  });

  test('placeholders met accolades blijven enkel', () async {
    http.on('GET /teams/3/messages', 200, {
      'data': {
        'auto_settings': [
          MessagesFixtures.setting(placeholders: ['{name}']),
        ],
      },
    });
    final overview = await repository.fetch(3);
    expect(overview.messages, isEmpty);
    expect(overview.autoSettings.single.placeholderTokens, ['{naam}']);
  });

  test('POST stuurt getrimde velden; lege url valt weg', () async {
    http.on('POST /teams/3/messages', 201, MessagesFixtures.sent());

    final sent = await repository.send(
      3,
      const MessageDraft(title: ' Bal mee ', body: 'Iedereen ', url: '  '),
    );

    // Toeschouwers standaard niet.
    expect(http.requests.single.body, {
      'title': 'Bal mee',
      'body': 'Iedereen',
      'include_spectators': false,
    });
    expect(sent.id, 32);
    expect(sent.link, '/agenda');

    await repository.send(
      3,
      const MessageDraft(
        title: 'A',
        body: 'B',
        url: '/agenda',
        includeSpectators: true,
      ),
    );
    expect(http.requests.last.body, {
      'title': 'A',
      'body': 'B',
      'url': '/agenda',
      'include_spectators': true,
    });
  });

  test('PATCH settings stuurt alleen meegegeven velden', () async {
    http.on(
      'PATCH /teams/3/messages/settings',
      200,
      MessagesFixtures.settingRow(),
    );

    final row = await repository.updateSetting(3, 'birthday', enabled: false);
    expect(http.requests.single.body, {'key': 'birthday', 'enabled': false});
    expect(row.enabled, isFalse);
    expect(row.key, 'birthday');

    await repository.updateSetting(
      3,
      'birthday',
      titleTemplate: ' Hoera {name} ',
      bodyTemplate: '  ',
    );
    expect(http.requests.last.body, {
      'key': 'birthday',
      'title_template': 'Hoera {name}',
      'body_template': null,
    });
  });

  test('422, 403 en 404 komen als ApiException', () async {
    http
      ..on('POST /teams/3/messages', 422, {
        'message': 'Vul een titel in.',
        'errors': {
          'title': ['Vul een titel in.'],
        },
      })
      ..on('PATCH /teams/3/messages/settings', 403, {'message': 'Demo.'})
      ..on('GET /teams/3/messages', 404, {'message': 'Niet gevonden.'});

    await expectLater(
      repository.send(3, const MessageDraft(title: '', body: 'x')),
      throwsA(
        isA<ValidationException>().having(
          (e) => e.fieldError('title'),
          'title',
          'Vul een titel in.',
        ),
      ),
    );
    await expectLater(
      repository.updateSetting(3, 'birthday', enabled: true),
      throwsA(isA<ForbiddenException>()),
    );
    await expectLater(repository.fetch(3), throwsA(isA<NotFoundException>()));
  });

  group('invulwoorden', () {
    AutoMessageSetting setting() => AutoMessageSetting.fromJson(
      MessagesFixtures.setting(placeholders: ['name', 'kind', 'title']),
    );

    test('Nederlands op het scherm, die van de server bij bewaren', () {
      const server = '{kind}: {title} voor {name} {other}';
      const shown = '{soort}: {titel} voor {naam} {other}';
      expect(setting().toDutch(server), shown);
      expect(setting().toServer(shown), server);
      // Someone who types the server word keeps it.
      expect(setting().toServer(server), server);
      expect(setting().preview('Hoi {naam}'), 'Hoi Sam');
    });

    test('een woord dat niet bestaat of niet af is, wordt gevonden', () {
      expect(setting().brokenWord('Hoi {naam}, {soort}'), isNull);
      expect(setting().brokenWord('Hoi {name}'), isNull);
      expect(setting().brokenWord('Hoi {knd}'), '{knd}');
      expect(setting().brokenWord('Hoi {naam'), '{naam');
      expect(setting().brokenWord('Hoi naam}'), 'naam}');
      expect(setting().brokenWord('Hoi {}'), '{}');
      expect(setting().brokenWord('Hoi { naam }'), '{');
    });
  });

  test('wie het mist: leeg bij een oudere server', () {
    final old = MessagesOverview.fromJson(const {});
    expect(old.missing.withoutAccount, isEmpty);
    final overview = MessagesOverview.fromJson(const {
      'missing': {
        'without_account': ['Sam'],
        'without_push': ['Noor'],
      },
    });
    expect(overview.missing.withoutAccount, ['Sam']);
    expect(overview.missing.withoutPush, ['Noor']);
  });
}
