import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/features/settings/presentation/widgets/settings_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/field_names.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'schedule_fixtures.dart';

const _options = 'GET /teams/3/schedule/options';
const _create = 'POST /teams/3/schedule';

/// Start ingelogd als trainer en opent [path] (vanaf de agenda gepusht).
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  String path = AppRoutes.schedule,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [ApiFixtures.membership(role: 'trainer')],
    setup: (http) {
      http.on(_options, 200, ScheduleFixtures.options());
      setup?.call(http);
    },
  );
  unawaited(container.read(routerProvider).push(path));
  await pumpUntilFound(tester, find.byKey(const ValueKey('schedule-form')));
  return (container, backend.http);
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('"Wedstrijd inplannen" begint met Wedstrijd gekozen', (
    tester,
  ) async {
    await _open(tester, path: AppRoutes.scheduleMatch);
    expect(find.byKey(const ValueKey('schedule-opponent')), findsOneWidget);
  });

  testWidgets('nieuw: training op een gekozen dag; terug naar de agenda', (
    tester,
  ) async {
    final (container, http) = await _open(
      tester,
      setup: (http) => http.on(
        _create,
        201,
        ScheduleFixtures.write(ScheduleFixtures.trainingData(), {
          'created_ids': [498],
          'adopted_ids': <int>[],
        }),
      ),
    );

    expect(currentTitle(tester), 'Nieuw in de agenda');
    expect(find.text('Training'), findsWidgets);
    expect(find.text('19:00'), findsOneWidget);
    // Nieuwe training: wekelijks herhalen, geen "alle volgende".
    expect(find.byKey(const ValueKey('schedule-recurring')), findsOneWidget);
    expect(find.byKey(const ValueKey('schedule-following-true')), findsNothing);

    // Zonder datum: niets versturen.
    await _tap(tester, 'schedule-submit');
    expect(find.byKey(const ValueKey('schedule-form-error')), findsOneWidget);
    expect(http.requestsTo(_create), isEmpty);

    await _tap(tester, 'schedule-date');
    await tester.tap(find.text('15'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('schedule-title')),
      'Conditie',
    );
    await tester.enterText(
      find.byKey(const ValueKey('schedule-venue')),
      'Veld 3',
    );
    await _tap(tester, 'schedule-submit');

    final body = http.requestsTo(_create).single.body! as Map;
    final now = DateTime.now();
    final starts = DateTime.parse(body['starts_at'] as String).toLocal();
    expect(starts.day, 15);
    expect(starts.month, now.month);
    expect((starts.hour, starts.minute), (19, 0));
    expect(body['type'], 'training');
    expect(body['title'], 'Conditie');
    expect(body['venue'], 'Veld 3');
    expect(body.containsKey('recur_until'), isFalse);

    // Terug op de agenda, met een melding.
    expect(container.read(routerProvider).state.uri.path, AppRoutes.agenda);
    expect(find.text('Training staat in de agenda'), findsOneWidget);
  });

  testWidgets('wekelijks herhalen vraagt een einddatum', (tester) async {
    final (_, http) = await _open(tester);

    await _tap(tester, 'schedule-date');
    await tester.tap(find.text('15'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await _tap(tester, 'schedule-recurring');
    expect(find.byKey(const ValueKey('schedule-recur-until')), findsOneWidget);

    await _tap(tester, 'schedule-submit');
    // At the field and said by Daan, because the field can be out of view.
    expect(
      find.text('Kies tot wanneer de training herhaalt.'),
      findsNWidgets(2),
    );
    expect(http.requestsTo(_create), isEmpty);
  });

  testWidgets('noemt alles wat ontbreekt en gaat naar het eerste foute veld', (
    tester,
  ) async {
    final (_, http) = await _open(tester);
    tester.view.physicalSize = const Size(375 * 3, 500 * 3);
    await _tap(tester, 'schedule-type-match');
    await _tap(tester, 'schedule-submit');

    String? daan() => tester
        .widget<SettingsDaan>(find.byKey(const ValueKey('schedule-form-error')))
        .text;
    expect(daan(), contains('Kies een datum'));
    expect(daan(), contains('tegen wie jullie spelen'));
    // De tegenstander staat bovenaan, dus daar begint het.
    expect(
      find.byKey(const ValueKey('schedule-opponent')).hitTestable(),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const ValueKey('schedule-opponent')),
      'SV Merel 2',
    );
    await _tap(tester, 'schedule-submit');
    expect(
      find.byKey(const ValueKey('schedule-date')).hitTestable(),
      findsOneWidget,
    );
    expect(http.requestsTo(_create), isEmpty);
  });

  testWidgets('andere soort: wedstrijdvelden en toeschouwers', (tester) async {
    await _open(tester);

    await _tap(tester, 'schedule-type-match');
    expect(find.byKey(const ValueKey('schedule-opponent')), findsOneWidget);
    expect(find.byKey(const ValueKey('schedule-meet')), findsOneWidget);
    // Geen vak "Onze ploeg"; wat moet staat boven wat mag.
    expect(find.text('Valleivogels 3'), findsNothing);
    double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;
    expect(top('schedule-opponent'), lessThan(top('schedule-home-true')));
    expect(top('schedule-home-true'), lessThan(top('schedule-date')));
    expect(top('schedule-date'), lessThan(top('schedule-start')));
    expect(top('schedule-start'), lessThan(top('schedule-end')));
    expect(top('schedule-end'), lessThan(top('schedule-venue')));
    expect(top('schedule-venue'), lessThan(top('schedule-competition-cup')));
    expect(top('schedule-competition-cup'), lessThan(top('schedule-notes')));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('schedule-more')),
        matching: find.byKey(const ValueKey('schedule-meet')),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('schedule-competition-cup')), findsOne);
    expect(find.byKey(const ValueKey('schedule-title')), findsNothing);
    expect(find.byKey(const ValueKey('schedule-recurring')), findsNothing);

    await _tap(tester, 'schedule-type-activity');
    expect(find.byKey(const ValueKey('schedule-spectators')), findsOneWidget);
    expect(find.text('NAAM'), findsOneWidget);
    // Verzamelen kan ook bij een activiteit; alleen een training kent het
    // niet.
    expect(find.byKey(const ValueKey('schedule-meet')), findsOneWidget);
    await _tap(tester, 'schedule-type-training');
    expect(find.byKey(const ValueKey('schedule-meet')), findsNothing);
    // Bij een training komt herhalen vóór titel en opmerking.
    expect(
      top('schedule-recur-card'),
      allOf(greaterThan(top('schedule-start')), lessThan(top('schedule-end'))),
    );
    expect(top('schedule-recur-card'), lessThan(top('schedule-title')));
  });

  testWidgets('een fout op een veld dat niet in beeld staat zegt het '
      'formulier zelf', (tester) async {
    await _open(
      tester,
      path: '${AppRoutes.schedule}?event=498',
      setup: (http) => http
        ..on(
          'GET /teams/3/events/498',
          200,
          ScheduleFixtures.write(ScheduleFixtures.trainingData()),
        )
        ..on('PATCH /teams/3/schedule/498', 422, {
          'message': 'Ongeldig.',
          'errors': {
            'meet_at': ['Verzamelen kan niet na de aanvang.'],
          },
        }),
    );
    await _tap(tester, 'schedule-submit');
    expect(find.byKey(const ValueKey('schedule-form-error')), findsOneWidget);
    expect(find.text('Verzamelen kan niet na de aanvang.'), findsOneWidget);
  });

  testWidgets('bewerken: velden ingevuld, ook alle volgende → PATCH', (
    tester,
  ) async {
    final (container, http) = await _open(
      tester,
      path: '${AppRoutes.schedule}?event=498',
      setup: (http) => http
        ..on(
          'GET /teams/3/events/498',
          200,
          ScheduleFixtures.write(ScheduleFixtures.trainingData()),
        )
        ..on(
          'PATCH /teams/3/schedule/498',
          200,
          ScheduleFixtures.write(ScheduleFixtures.trainingData(), {
            'following_updated': 6,
          }),
        ),
    );

    expect(currentTitle(tester), 'Training bewerken');
    expect(find.text('Conditie'), findsOneWidget);
    expect(find.text('Veld 3'), findsOneWidget);
    expect(find.text('Bidon mee'), findsOneWidget);
    expect(find.byKey(const ValueKey('schedule-recurring')), findsNothing);

    await _tap(tester, 'schedule-following-true');
    expect(
      find.byKey(const ValueKey('schedule-following-hint')),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('schedule-title')),
      'Kracht',
    );
    await _tap(tester, 'schedule-submit');

    final body =
        http.requestsTo('PATCH /teams/3/schedule/498').single.body! as Map;
    expect(body['title'], 'Kracht');
    expect(body['apply_to_following'], isTrue);
    expect(
      DateTime.parse(
        body['starts_at'] as String,
      ).isAtSameMomentAs(DateTime.parse('2099-11-12T19:30:00+01:00')),
      isTrue,
    );
    expect(
      DateTime.parse(
        body['ends_at'] as String,
      ).isAtSameMomentAs(DateTime.parse('2099-11-12T21:00:00+01:00')),
      isTrue,
    );
    expect(container.read(routerProvider).state.uri.path, AppRoutes.agenda);
    expect(
      find.text('Opgeslagen, ook op 6 volgende trainingen'),
      findsOneWidget,
    );
  });

  testWidgets('bewerken wedstrijd: uit, 422 komt bij het veld', (tester) async {
    final (_, http) = await _open(
      tester,
      path: '${AppRoutes.schedule}?event=512',
      setup: (http) => http
        ..on(
          'GET /teams/3/events/512',
          200,
          ScheduleFixtures.write(ScheduleFixtures.matchData()),
        )
        ..on('PATCH /teams/3/schedule/512', 422, {
          'message': 'De tegenstander is verplicht.',
          'errors': {
            'home_team': ['De tegenstander is verplicht.'],
          },
        }),
    );

    expect(find.text('DVS 33'), findsOneWidget);
    // Een wedstrijd heeft geen "alle volgende".
    expect(find.byKey(const ValueKey('schedule-following-true')), findsNothing);

    await _tap(tester, 'schedule-home-false');
    await _tap(tester, 'schedule-competition-cup');
    await expectNamedFields(tester);
    await tester.enterText(find.byKey(const ValueKey('schedule-opponent')), '');
    await _tap(tester, 'schedule-submit');
    // Without an opponent nothing is sent.
    expect(find.text('Vul in tegen wie jullie spelen.'), findsNWidgets(2));
    expect(http.requestsTo('PATCH /teams/3/schedule/512'), isEmpty);
    await tester.enterText(
      find.byKey(const ValueKey('schedule-opponent')),
      'X',
    );
    await _tap(tester, 'schedule-submit');

    final body =
        http.requestsTo('PATCH /teams/3/schedule/512').single.body! as Map;
    expect(body['is_home'], isFalse);
    expect(body['competition'], 'cup');
    expect(body['away_team'], 'Valleivogels 3');
    expect(body['home_team'], 'X');
    expect(find.text('De tegenstander is verplicht.'), findsNWidgets(2));
    expect(find.byKey(const ValueKey('schedule-form')), findsOneWidget);
  });

  testWidgets('opties laden mislukt: fout met opnieuw proberen', (
    tester,
  ) async {
    final (container, backend) = await pumpSignedIn(
      tester,
      teams: [ApiFixtures.membership(role: 'trainer')],
      setup: (http) => http.on(_options, 500, {'message': 'Kapot.'}),
    );
    unawaited(container.read(routerProvider).push(AppRoutes.schedule));
    await pumpUntilFound(tester, find.byKey(const ValueKey('schedule-error')));

    backend.http.on(_options, 200, ScheduleFixtures.options());
    await tester.tap(find.byKey(const ValueKey('schedule-retry')));
    await pumpUntilFound(tester, find.byKey(const ValueKey('schedule-form')));
  });

  testWidgets('bewerken van iets dat weg is: geen opnieuw proberen', (
    tester,
  ) async {
    final (container, _) = await pumpSignedIn(
      tester,
      teams: [ApiFixtures.membership(role: 'trainer')],
      setup: (http) => http
        ..on(_options, 200, ScheduleFixtures.options())
        ..on('GET /teams/3/events/512', 404, {'message': 'Not found.'}),
    );
    unawaited(
      container.read(routerProvider).push('${AppRoutes.schedule}?event=512'),
    );
    await pumpUntilFound(tester, find.byKey(const ValueKey('schedule-error')));

    expect(find.text('Niet meer te vinden'), findsOneWidget);
    expect(find.text('Formulier laden mislukt'), findsNothing);
    expect(find.byKey(const ValueKey('schedule-retry')), findsNothing);
  });

  testWidgets('leaving a filled-in form asks first, whichever way you leave', (
    tester,
  ) async {
    final (container, http) = await _open(tester);
    String path() => container.read(routerProvider).state.uri.path;
    final discard = find.text('Wijzigingen weggooien?');

    // Only looking at the types is nothing to lose.
    await _tap(tester, 'schedule-type-match');
    await tester.tap(find.byKey(const Key('shell-back')));
    await tester.pumpAndSettle();
    expect(discard, findsNothing);
    expect(path(), AppRoutes.agenda);

    unawaited(container.read(routerProvider).push(AppRoutes.schedule));
    await pumpUntilFound(tester, find.byKey(const ValueKey('schedule-form')));
    await tester.enterText(
      find.byKey(const ValueKey('schedule-venue')),
      'Veld 3',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('shell-back')));
    await tester.pumpAndSettle();
    expect(discard, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('sheet-discard-back')));
    await tester.pumpAndSettle();
    expect(find.text('Veld 3'), findsOneWidget);

    // The Android button.
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(discard, findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('sheet-discard-ok')));
    await tester.pumpAndSettle();
    expect(path(), AppRoutes.agenda);
    expect(http.requestsTo(_create), isEmpty);
  });
}
