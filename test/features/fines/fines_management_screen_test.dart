import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/widgets/sticker_chevron.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'fines_fixtures.dart';

const _overview = 'GET /teams/3/fines';

final Map<String, dynamic> _player = ApiFixtures.membership(
  features: {'fines': true},
);
final Map<String, dynamic> _treasurer = ApiFixtures.membership(
  abilities: ['fines'],
  features: {'fines': true},
);

Future<FakeHttpAdapter> _open(
  WidgetTester tester, {
  required Map<String, dynamic> membership,
  Map<String, dynamic>? overview,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [membership],
    setup: (http) {
      http.on(_overview, 200, overview ?? FinesFixtures.treasurerOverview());
      setup?.call(http);
    },
  );
  unawaited(container.read(routerProvider).push(AppRoutes.fines));
  await pumpUntilFound(tester, find.byKey(const ValueKey('fines-screen')));
  await tester.pumpAndSettle();
  return backend.http;
}

/// Opent het ⋯-menu in de topbar (daar staan de schermacties).
Future<void> _openActions(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('shell-actions')));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _manage(WidgetTester tester, String action) async {
  await _openActions(tester);
  await _tap(tester, find.byKey(ValueKey(action)));
}

void main() {
  testWidgets('speler ziet geen beheer en geen afsluiten', (tester) async {
    await _open(
      tester,
      membership: _player,
      overview: FinesFixtures.overview(),
    );

    expect(find.byKey(const ValueKey('fines-summary')), findsOneWidget);
    expect(find.byKey(const Key('shell-actions')), findsNothing);
    expect(find.byKey(const ValueKey('fines-close-period')), findsNothing);
    // Licht: één regel in cond, de naam staat al in de periodekiezer.
    final dates = tester.widget<Text>(
      find.byKey(const ValueKey('fines-period-dates')),
    );
    expect(dates.data, startsWith('DEZE PERIODE · LOOPT SINDS DO 1 OKT'));
  });

  group('penningmeester', () {
    testWidgets('periode afsluiten zit alleen achter het tandwiel, met een '
        'voorgestelde naam', (tester) async {
      final http = await _open(
        tester,
        membership: _treasurer,
        setup: (http) => http.on(
          'POST /teams/3/fine-periods',
          201,
          FinesFixtures.periodResponse(),
        ),
      );
      // Niet meer op de kaart boven "Boete uitdelen".
      expect(find.byKey(const ValueKey('fines-summary')), findsOneWidget);
      expect(find.byKey(const ValueKey('fines-close-period')), findsNothing);
      expect(find.text('Afsluiten'), findsNothing);

      await _openActions(tester);
      expect(find.text('Periode afsluiten en nieuwe beginnen'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('fines-manage-new-period')));

      // Het naamvenster, met de kwartaalnaam alvast ingevuld en de uitleg
      // over uitslagen en afmeldingen.
      expect(find.text('Periode afsluiten'), findsOneWidget);
      final suggested = tester
          .widget<TextField>(find.byKey(const ValueKey('period-form-name')))
          .controller!
          .text;
      expect(suggested, matches(r'^Q[1-4] 20\d\d( \(\d\))?$'));
      expect(
        find.textContaining('Vul eerst de uitslagen en afmeldingen in'),
        findsOneWidget,
      );
      expect(find.text('Afsluiten en beginnen'), findsOneWidget);

      // Ongewijzigd bewaren mag: dat is het voorstel.
      await _tap(tester, find.byKey(const ValueKey('period-form-submit')));
      expect(http.requestsTo('POST /teams/3/fine-periods').single.body, {
        'name': suggested,
      });
      expect(http.requestsTo('POST /teams/3/fine-periods/7/close'), isEmpty);
      expect(find.text('Nieuwe periode gestart'), findsOneWidget);
    });

    testWidgets('nieuwe periode: leeg, 422 in de sheet, dan gelukt', (
      tester,
    ) async {
      final http = await _open(
        tester,
        membership: _treasurer,
        setup: (http) => http.on('POST /teams/3/fine-periods', 422, {
          'message': 'Die naam is te lang.',
          'errors': {
            'name': ['Die naam is te lang.'],
          },
        }),
      );

      await _manage(tester, 'fines-manage-new-period');
      // De lange uitleg krijgt een kort vet kopje (vormgeving R12).
      expect(find.text('Even opletten'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('period-form-name')),
        '',
      );
      await _tap(tester, find.byKey(const ValueKey('period-form-submit')));
      expect(find.text('Vul een naam in.'), findsOneWidget);
      expect(http.requestsTo('POST /teams/3/fine-periods'), isEmpty);

      await tester.enterText(
        find.byKey(const ValueKey('period-form-name')),
        'Voorjaar 2027',
      );
      await _tap(tester, find.byKey(const ValueKey('period-form-submit')));
      expect(find.text('Die naam is te lang.'), findsOneWidget);
      expect(find.byKey(const ValueKey('period-form-submit')), findsOneWidget);

      http
        ..on('POST /teams/3/fine-periods', 201, FinesFixtures.periodResponse())
        ..on(
          _overview,
          200,
          FinesFixtures.treasurerOverview({
            'period': FinesFixtures.period8(),
            // Alleen nog deze periode: dan staat de naam in de samenvatting.
            'periods': [
              {'id': 8, 'name': 'Voorjaar 2027', 'closed_at': null},
            ],
          }),
        );
      await _tap(tester, find.byKey(const ValueKey('period-form-submit')));

      expect(http.requestsTo('POST /teams/3/fine-periods').last.body, {
        'name': 'Voorjaar 2027',
      });
      expect(find.byKey(const ValueKey('period-form-submit')), findsNothing);
      expect(find.text('Nieuwe periode gestart'), findsOneWidget);
      expect(find.byKey(const ValueKey('fines-periods')), findsNothing);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('fines-period-dates')))
            .data,
        matches(
          r'^DEZE PERIODE · VOORJAAR 2027 · LOOPT SINDS ZO 11 OKT( 2026)?$',
        ),
      );
    });

    testWidgets('periode hernoemen: voorgevuld, PATCH', (tester) async {
      final http = await _open(
        tester,
        membership: _treasurer,
        setup: (http) => http.on(
          'PATCH /teams/3/fine-periods/7',
          200,
          FinesFixtures.periodResponse({'id': 7, 'name': 'Najaar 2026'}),
        ),
      );

      await _manage(tester, 'fines-manage-rename');
      final field = tester.widget<TextField>(
        find.byKey(const ValueKey('period-form-name')),
      );
      expect(field.controller!.text, 'Q4 2026');
      await tester.enterText(
        find.byKey(const ValueKey('period-form-name')),
        'Najaar 2026',
      );
      await _tap(tester, find.byKey(const ValueKey('period-form-submit')));

      expect(http.requestsTo('PATCH /teams/3/fine-periods/7').single.body, {
        'name': 'Najaar 2026',
      });
      expect(find.text('Opgeslagen'), findsOneWidget);
    });

    testWidgets('boetes beheren: bedragen, aan/uit, toevoegen, weghalen', (
      tester,
    ) async {
      final http = await _open(
        tester,
        membership: _treasurer,
        setup: (http) => http
          ..on(
            'PATCH /teams/3/fine-settings',
            200,
            FinesFixtures.settingsResponse(),
          )
          ..on(
            'PATCH /teams/3/fine-types/31',
            200,
            FinesFixtures.fineTypeResponse(id: 31, archived: true),
          )
          ..on(
            'POST /teams/3/fine-types',
            201,
            FinesFixtures.fineTypeResponse(),
          )
          ..on('DELETE /teams/3/fine-types/35', 200, {
            'data': {'id': 35, 'archived': true},
          }),
      );

      await _manage(tester, 'fines-manage-types');
      expect(find.byKey(const ValueKey('fine-types-sheet')), findsOneWidget);
      expect(find.text('AUTOMATISCH'), findsOneWidget);
      expect(find.text('ZELF UITDELEN'), findsOneWidget);
      // Automatische soort: aan/uit, niet weghalen.
      expect(find.byKey(const ValueKey('fine-type-toggle-31')), findsOne);
      expect(find.byKey(const ValueKey('fine-type-edit-31')), findsNothing);
      // Scherm 10: geen potlood en prullenbak in de rij. Tik op de naam (met
      // pijltje) om te wijzigen; verwijderen staat onderaan in dat venster.
      expect(find.byKey(const ValueKey('fine-type-delete-35')), findsNothing);
      final open35 = find.byKey(const ValueKey('fine-type-edit-35'));
      expect(tester.widget(open35), isA<TapInk>());
      expect(
        find.descendant(of: open35, matching: find.byType(StickerChevron)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('fine-type-35')),
          matching: find.byType(StickerIconButton),
        ),
        findsNothing,
      );
      expect(tester.getSize(open35).height, greaterThanOrEqualTo(44));

      // Aan/uit gaat meteen.
      await _tap(tester, find.byKey(const ValueKey('fine-type-toggle-31')));
      expect(http.requestsTo('PATCH /teams/3/fine-types/31').single.body, {
        'active': false,
      });

      // Toevoegen via een eigen sheet.
      await _tap(tester, find.byKey(const ValueKey('fine-types-add')));
      // Iets nieuws heeft niets om te verwijderen.
      expect(find.byKey(const ValueKey('fine-type-form-delete')), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('fine-type-form-label')),
        'Douchen overgeslagen',
      );
      await _tap(tester, find.byKey(const ValueKey('fine-type-form-submit')));
      expect(http.requestsTo('POST /teams/3/fine-types').single.body, {
        'label': 'Douchen overgeslagen',
        'amount_cents': 500,
      });
      expect(find.byKey(const ValueKey('fine-type-form-submit')), findsNothing);

      // Weghalen: tik op de soort, Verwijderen onderaan, met bevestiging.
      await _tap(tester, open35);
      expect(find.text('Boetesoort bewerken'), findsOneWidget);
      final delete = find.byKey(const ValueKey('fine-type-form-delete'));
      expect(tester.widget(delete), isA<DangerButton>());
      await _tap(tester, delete);
      await _tap(tester, find.byKey(const ValueKey('fines-confirm-ok')));
      expect(http.requestsTo('DELETE /teams/3/fine-types/35'), hasLength(1));
      expect(delete, findsNothing);
      expect(find.byKey(const ValueKey('fine-types-sheet')), findsOneWidget);
      expect(find.text('Uit de lijst gehaald'), findsOneWidget);

      // Ongeldig bedrag: melding, geen verzoek.
      await tester.enterText(
        find.byKey(const ValueKey('fine-type-amount-35')),
        'veel',
      );
      await _tap(tester, find.byKey(const ValueKey('fine-types-save')));
      expect(find.byKey(const ValueKey('fine-types-invalid')), findsOneWidget);
      expect(http.requestsTo('PATCH /teams/3/fine-settings'), isEmpty);

      await tester.enterText(
        find.byKey(const ValueKey('fine-type-amount-35')),
        '1,50',
      );
      await _tap(tester, find.byKey(const ValueKey('fine-types-save')));
      expect(http.requestsTo('PATCH /teams/3/fine-settings').single.body, {
        'amounts': {'31': 250, '35': 150},
      });
      expect(find.byKey(const ValueKey('fine-types-sheet')), findsNothing);
      expect(find.text('Opgeslagen'), findsOneWidget);
    });

    testWidgets('403 bij opslaan: sheet dicht met alleen-lezen-melding', (
      tester,
    ) async {
      await _open(
        tester,
        membership: _treasurer,
        setup: (http) => http.on('PATCH /teams/3/fine-settings', 403, {
          'message': 'Geen toegang.',
        }),
      );

      await _manage(tester, 'fines-manage-types');
      await _tap(tester, find.byKey(const ValueKey('fine-types-save')));

      expect(find.byKey(const ValueKey('fine-types-sheet')), findsNothing);
      expect(
        find.text('Alleen de penningmeester kan dit aanpassen.'),
        findsOneWidget,
      );
    });
  });

  testWidgets('"Boetes beheren" met de getekende munten', (tester) async {
    await _open(tester, membership: _treasurer);
    await _openActions(tester);

    final tile = find.byKey(const ValueKey('fines-manage-types'));
    expect(tile, findsOneWidget);
    expect(
      find.descendant(
        of: tile,
        matching: find.byWidgetPredicate(
          (w) => w is Glyph && w.name == GlyphName.coins,
        ),
      ),
      findsOneWidget,
    );
    // De andere acties houden hun lijnicoon.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('fines-manage-rename')),
        matching: find.byType(Glyph),
      ),
      findsNothing,
    );
  });
}
