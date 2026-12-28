import 'dart:async';

import 'package:assistje/core/deep_links/deep_link_handler.dart';
import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/session/session_providers.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/widgets/sticker_chevron.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/event/presentation/widgets/event_match_field.dart';
import 'package:assistje/features/settings/presentation/widgets/settings_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'fines_fixtures.dart';

const _overview = 'GET /teams/3/fines';
const _player17 = 'GET /teams/3/fines/players/17';

final Map<String, dynamic> _player = ApiFixtures.membership(
  features: {'fines': true},
);
final Map<String, dynamic> _treasurer = ApiFixtures.membership(
  abilities: ['fines'],
  features: {'fines': true},
);

/// Start ingelogd als [membership], zet het overzicht klaar en opent
/// `/fines`.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  required Map<String, dynamic> membership,
  Map<String, dynamic>? overview,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [membership],
    setup: (http) {
      http.on(_overview, 200, overview ?? FinesFixtures.overview());
      setup?.call(http);
    },
  );
  unawaited(container.read(routerProvider).push(AppRoutes.fines));
  await pumpUntilFound(tester, find.byKey(const ValueKey('fines-screen')));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String _text(WidgetTester tester, String key) =>
    (tester.widget<Text>(find.byKey(ValueKey(key))).data ?? '').replaceAll(
      ' ',
      ' ',
    );

Finder _key(String key) => find.byKey(ValueKey(key));

/// De sticker van een periode (binnen het tikvlak van 44).
Finder _chipSticker(Finder chip) =>
    find.descendant(of: chip, matching: find.byType(AnimatedContainer));

BoxDecoration _chip(WidgetTester tester, Finder chip) =>
    tester.widget<AnimatedContainer>(_chipSticker(chip)).decoration!
        as BoxDecoration;

Rect _chipBox(WidgetTester tester, Finder chip) =>
    tester.getRect(_chipSticker(chip));

void main() {
  testWidgets('speler: pot, totalen, personen en potregels; geen acties', (
    tester,
  ) async {
    await _open(
      tester,
      membership: _player,
      setup: (http) => http.on(_player17, 200, FinesFixtures.player()),
    );

    expect(find.text('Boetepot'), findsOneWidget);
    expect(_text(tester, 'fines-balance'), '€ 37,50');
    expect(_text(tester, 'fines-open'), '€ 2,50');
    expect(_text(tester, 'fines-period-totals'), '€ 7,50 totaal · € 2,50 open');
    expect(find.byKey(const ValueKey('fines-row-p17')), findsOneWidget);
    expect(find.byKey(const ValueKey('fines-row-u4')), findsOneWidget);
    expect(find.text('2 boetes'), findsOneWidget);
    expect(find.text('Geen boetes · staf'), findsOneWidget);
    expect(find.byKey(const ValueKey('pot-line-entry-12')), findsOneWidget);
    expect(find.text('Krat bier'), findsOneWidget);
    expect(find.byKey(const ValueKey('fines-period-6')), findsOneWidget);
    expect(find.text('Q3 2026 · AFGESLOTEN'), findsOneWidget);

    // Geen schrijfacties voor een gewone speler.
    expect(find.byKey(const ValueKey('fines-give')), findsNothing);
    expect(find.byKey(const ValueKey('fines-add-pot')), findsNothing);

    // Potregel tikken doet niets.
    await _tap(tester, find.byKey(const ValueKey('pot-line-entry-12')));
    expect(find.byKey(const ValueKey('pot-form-save')), findsNothing);

    // Detail: de boetes van Sam, zonder bewerken.
    await _tap(tester, find.byKey(const ValueKey('fines-row-p17')));
    expect(find.byKey(const ValueKey('person-fines-sheet')), findsOneWidget);
    expect(find.byKey(const ValueKey('fine-501')), findsOneWidget);
    expect(find.text('Te laat'), findsOneWidget);
    expect(find.text('OPEN'), findsOneWidget);
    expect(find.byKey(const ValueKey('person-fines-give')), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('fine-501')));
    expect(find.byKey(const ValueKey('fine-edit-save')), findsNothing);
  });

  testWidgets('leeg overzicht toont de lege staat', (tester) async {
    await _open(
      tester,
      membership: _player,
      overview: FinesFixtures.overview({
        'rows': <Object>[],
        'periods': [
          {'id': 7, 'name': 'Q4 2026', 'closed_at': null},
        ],
        'pot': {'balance_cents': 0, 'open_cents': 0, 'lines': <Object>[]},
      }),
    );

    expect(find.byKey(const ValueKey('fines-empty')), findsOneWidget);
    expect(find.text('Nog niemand in de boetepot'), findsOneWidget);
    expect(find.byKey(const ValueKey('fines-pot-empty')), findsOneWidget);
    // Eén periode: geen kiezer.
    expect(find.byKey(const ValueKey('fines-periods')), findsNothing);
  });

  testWidgets('fout met opnieuw proberen', (tester) async {
    final (_, http) = await _open(
      tester,
      membership: _player,
      setup: (http) => http.on(_overview, 500, {'message': 'Kapot'}),
    );

    expect(find.byKey(const ValueKey('fines-error')), findsOneWidget);
    expect(find.text('Boetepot laden mislukt'), findsOneWidget);
    expect(find.text('Kapot'), findsOneWidget);

    http.on(_overview, 200, FinesFixtures.overview());
    await _tap(tester, find.byKey(const ValueKey('fines-retry')));

    expect(find.byKey(const ValueKey('fines-error')), findsNothing);
    expect(find.byKey(const ValueKey('fines-row-p17')), findsOneWidget);
  });

  testWidgets('periode wisselen haalt ?period= op', (tester) async {
    final (_, http) = await _open(tester, membership: _player);

    http.on(
      _overview,
      200,
      FinesFixtures.overview({
        'period': {
          'id': 6,
          'name': 'Q3 2026',
          'closed_at': '2026-09-30T21:14:03+02:00',
        },
        'totals': {'open_cents': 0, 'all_cents': 1200},
      }),
    );
    await _tap(tester, find.byKey(const ValueKey('fines-period-6')));

    expect(http.requests.last.options.uri.queryParameters, {'period': '6'});
    expect(
      _text(tester, 'fines-period-totals'),
      '€ 12,00 totaal · € 0,00 open',
    );
  });

  group('penningmeester', () {
    testWidgets('boete uitdelen: kiezen, bedrag uit de soort, POST', (
      tester,
    ) async {
      final (_, http) = await _open(
        tester,
        membership: _treasurer,
        overview: FinesFixtures.treasurerOverview(),
        setup: (http) =>
            http.on('POST /teams/3/fines', 201, FinesFixtures.recorded()),
      );
      expect(find.byKey(const ValueKey('fines-add-pot')), findsOneWidget);

      await _tap(tester, find.byKey(const ValueKey('fines-give')));
      // Zonder keuze: meldingen, geen verzoek.
      await _tap(tester, find.byKey(const ValueKey('fine-form-submit')));
      expect(find.byKey(const ValueKey('fine-form-no-person')), findsOneWidget);
      expect(find.byKey(const ValueKey('fine-form-no-type')), findsOneWidget);
      expect(http.requestsTo('POST /teams/3/fines'), isEmpty);

      await _tap(tester, find.byKey(const ValueKey('fine-form-person-p17')));
      await _tap(tester, find.byKey(const ValueKey('fine-form-type-35')));
      final amount = tester.widget<TextField>(
        find.byKey(const ValueKey('fine-form-amount')),
      );
      expect(amount.controller!.text, '1,00');
      await tester.enterText(
        find.byKey(const ValueKey('fine-form-description')),
        'Tas vergeten',
      );
      await _tap(tester, find.byKey(const ValueKey('fine-form-submit')));

      expect(http.requestsTo('POST /teams/3/fines').single.body, {
        'player_id': 17,
        'type': 35,
        'amount_cents': 100,
        'description': 'Tas vergeten',
      });
      expect(find.byKey(const ValueKey('fine-form-submit')), findsNothing);
      // Daan meldt het, in plaats van een kale toast.
      expect(find.text('Genoteerd.'), findsOneWidget);
      expect(find.text('2 boetes uitgedeeld. Nu nog innen.'), findsOneWidget);
      hidePresenterNote();
      // Na schrijven opnieuw opgehaald.
      expect(http.requestsTo(_overview), hasLength(2));
    });

    testWidgets('422 van de server blijft in het formulier staan', (
      tester,
    ) async {
      await _open(
        tester,
        membership: _treasurer,
        overview: FinesFixtures.treasurerOverview(),
        setup: (http) => http.on('POST /teams/3/fines', 422, {
          'message': 'Periode is afgesloten.',
        }),
      );

      await _tap(tester, find.byKey(const ValueKey('fines-give')));
      await _tap(tester, find.byKey(const ValueKey('fine-form-everyone')));
      await _tap(tester, find.byKey(const ValueKey('fine-form-type-31')));
      await _tap(tester, find.byKey(const ValueKey('fine-form-submit')));

      expect(find.byKey(const ValueKey('fine-form-error')), findsOneWidget);
      expect(find.text('Periode is afgesloten.'), findsOneWidget);
      expect(find.byKey(const ValueKey('fine-form-submit')), findsOneWidget);
    });

    testWidgets('boete in het detail op betaald zetten en verwijderen', (
      tester,
    ) async {
      final (_, http) = await _open(
        tester,
        membership: _treasurer,
        overview: FinesFixtures.treasurerOverview(),
        setup: (http) => http
          ..on(_player17, 200, FinesFixtures.player(canManage: true))
          ..on('PATCH /teams/3/fines/501', 200, FinesFixtures.updated())
          ..on('DELETE /teams/3/fines/501', 204),
      );

      await _tap(tester, find.byKey(const ValueKey('fines-row-p17')));
      expect(find.byKey(const ValueKey('person-fines-give')), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('fine-501')));
      await _tap(tester, find.text('Betaald'));
      await _tap(tester, find.byKey(const ValueKey('fine-edit-save')));

      expect(http.requestsTo('PATCH /teams/3/fines/501').single.body, {
        'amount_cents': 250,
        'description': null,
        'status': 'paid',
      });
      expect(find.byKey(const ValueKey('fine-edit-save')), findsNothing);
      // Detail is opnieuw opgehaald.
      expect(http.requestsTo(_player17), hasLength(2));

      await _tap(tester, find.byKey(const ValueKey('fine-501')));
      await _tap(tester, find.byKey(const ValueKey('fine-edit-delete')));
      // Eerst bevestigen; annuleren doet niets.
      await _tap(tester, find.byKey(const ValueKey('fines-delete-cancel')));
      expect(http.requestsTo('DELETE /teams/3/fines/501'), isEmpty);
      await _tap(tester, find.byKey(const ValueKey('fine-edit-delete')));
      await _tap(tester, find.byKey(const ValueKey('fines-delete-confirm')));
      expect(http.requestsTo('DELETE /teams/3/fines/501'), hasLength(1));
      expect(find.text('Verwijderd'), findsOneWidget);
    });

    testWidgets('potboeking toevoegen, bewerken en verwijderen', (
      tester,
    ) async {
      final (_, http) = await _open(
        tester,
        membership: _treasurer,
        overview: FinesFixtures.treasurerOverview(),
        setup: (http) => http
          ..on('POST /teams/3/fine-pot', 201, FinesFixtures.potEntryResponse())
          ..on(
            'PATCH /teams/3/fine-pot/12',
            200,
            FinesFixtures.potEntryResponse(),
          )
          ..on('DELETE /teams/3/fine-pot/12', 204),
      );

      await _tap(tester, find.byKey(const ValueKey('fines-add-pot')));
      // Een nieuwe boeking: de knop zegt "Toevoegen" en is 52 hoog.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('pot-form-save')),
          matching: find.text('Toevoegen'),
        ),
        findsOneWidget,
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('pot-form-save'))).height,
        52,
      );
      // Leeg opslaan: meldingen, geen verzoek.
      await _tap(tester, find.byKey(const ValueKey('pot-form-save')));
      expect(find.text('Vul een omschrijving in.'), findsOneWidget);
      expect(http.requestsTo('POST /teams/3/fine-pot'), isEmpty);

      await _tap(tester, find.text('ERUIT'));
      await tester.enterText(
        find.byKey(const ValueKey('pot-form-amount')),
        '12,50',
      );
      await tester.enterText(
        find.byKey(const ValueKey('pot-form-description')),
        'Krat bier',
      );
      await _tap(tester, find.byKey(const ValueKey('pot-form-save')));

      final body =
          http.requestsTo('POST /teams/3/fine-pot').single.body!
              as Map<String, dynamic>;
      expect(body['amount_cents'], -1250);
      expect(body['description'], 'Krat bier');
      expect(body['occurred_on'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));

      // Bestaande boeking: velden ingevuld, PATCH met dezelfde datum.
      await _tap(tester, find.byKey(const ValueKey('pot-line-entry-12')));
      final amount = tester.widget<TextField>(
        find.byKey(const ValueKey('pot-form-amount')),
      );
      expect(amount.controller!.text, '12,50');
      // Iets bestaands: "Opslaan".
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('pot-form-save')),
          matching: find.text('Opslaan'),
        ),
        findsOneWidget,
      );
      await _tap(tester, find.byKey(const ValueKey('pot-form-save')));
      expect(http.requestsTo('PATCH /teams/3/fine-pot/12').single.body, {
        'amount_cents': -1250,
        'description': 'Krat bier',
        'occurred_on': '2026-10-04',
      });

      await _tap(tester, find.byKey(const ValueKey('pot-line-entry-12')));
      await _tap(tester, find.byKey(const ValueKey('pot-form-delete')));
      await _tap(tester, find.byKey(const ValueKey('fines-delete-confirm')));
      expect(http.requestsTo('DELETE /teams/3/fine-pot/12'), hasLength(1));

      // Berekende regels zijn niet te bewerken.
      await _tap(tester, find.byKey(const ValueKey('pot-line-period-7')));
      expect(find.byKey(const ValueKey('pot-form-save')), findsNothing);
    });
  });

  group('bord Boetepot (licht)', () {
    testWidgets('periodes als sticker: gekozen in de clubkleur met schaduw 2, '
        'de rest wit zonder; tikvlak 44, 18 van de kant', (tester) async {
      await _open(tester, membership: _player);

      final current = _key('fines-period-7');
      final closed = _key('fines-period-6');
      expect(tester.getSize(current).height, greaterThanOrEqualTo(44));
      expect(tester.getSize(closed).height, greaterThanOrEqualTo(44));
      expect(_chipBox(tester, current).height, moreOrLessEquals(40));

      final t = AssistjeTokens.of(tester.element(current));
      final on = _chip(tester, current);
      expect(on.color, t.primary);
      expect(on.borderRadius, BorderRadius.circular(12));
      expect((on.border! as Border).top.color, AssistjeDesign.ink);
      expect((on.border! as Border).top.width, AssistjeDesign.stickerBorder);
      expect(on.boxShadow!.single.offset, const Offset(0, 1));
      final off = _chip(tester, closed);
      expect(off.color, Colors.white);
      expect((off.border! as Border).top.color, AssistjeDesign.ink);
      expect(off.boxShadow, isNull);

      final label = tester.widget<Text>(find.text('Q3 2026 · AFGESLOTEN'));
      expect(label.style!.fontFamily, 'ArchivoNarrow');
      expect(label.style!.fontSize, 14);
      expect(
        tester.widget<Text>(find.text('Q4 2026')).style!.color,
        t.primaryContrast,
      );

      // 18 van de kant; 14 tussen de periodes en de samenvatting.
      final summary = tester.getRect(_key('fines-summary'));
      expect(summary.left, 18);
      expect(tester.getRect(current).left, 18);
      expect(
        summary.top - _chipBox(tester, current).bottom,
        moreOrLessEquals(14),
      );
    });

    testWidgets('samenvatting: perzik band, Archivo Black-bedragen, '
        'perioderegel in cond', (tester) async {
      await _open(tester, membership: _player);

      final card = tester.widget<AppCard>(_key('fines-summary'));
      expect(card.padding, EdgeInsets.zero);
      expect(find.byType(MatchStickerCard), findsNothing);

      final band =
          tester.widget<Container>(_key('fines-summary-band')).decoration!
              as BoxDecoration;
      expect(band.color, AssistjeDesign.peach);
      final bottom = (band.border! as Border).bottom;
      expect(bottom.color, AssistjeDesign.ink);
      expect(bottom.width, AssistjeDesign.stickerBorder);
      for (final glyph in [GlyphName.piggy, GlyphName.coins]) {
        expect(
          find.descendant(
            of: _key('fines-summary-band'),
            matching: find.byWidgetPredicate(
              (w) => w is Glyph && w.name == glyph && w.size == 30,
            ),
          ),
          findsOneWidget,
        );
      }

      final balance = tester.widget<Text>(_key('fines-balance'));
      expect(balance.style!.fontFamily, 'ArchivoBlack');
      expect(balance.style!.fontSize, 28);
      expect(balance.style!.color, AssistjeDesign.ink);
      expect(balance.maxLines, 1);
      // Grote tekst: het bedrag krimpt in plaats van af te breken.
      expect(
        find.ancestor(
          of: _key('fines-balance'),
          matching: find.byType(FittedBox),
        ),
        findsOneWidget,
      );
      final open = tester.widget<Text>(_key('fines-open'));
      expect(open.style!.fontFamily, 'ArchivoBlack');
      expect(open.style!.color, const Color(0xFF8F1010));

      // De naam staat al in de periodekiezer.
      expect(
        _text(tester, 'fines-period-dates'),
        // Het jaar staat er alleen als het niet dit jaar is.
        matches(r'^DEZE PERIODE · LOOPT SINDS DO 1 OKT( 2026)?$'),
      );
      final line = tester.widget<Text>(_key('fines-period-dates'));
      expect(line.style!.fontFamily, 'ArchivoNarrow');
      expect(line.style!.fontSize, 12);
      final totals = tester.widget<Text>(_key('fines-period-totals'));
      expect(totals.style!.fontSize, 16);
      expect(totals.style!.fontWeight, FontWeight.w800);
    });

    testWidgets('één periode: geen kiezer, de naam in de perioderegel', (
      tester,
    ) async {
      await _open(
        tester,
        membership: _player,
        overview: FinesFixtures.overview({
          'periods': [
            {'id': 7, 'name': 'Q4 2026', 'closed_at': null},
          ],
        }),
      );

      expect(_key('fines-periods'), findsNothing);
      expect(
        _text(tester, 'fines-period-dates'),
        matches(r'^DEZE PERIODE · Q4 2026 · LOOPT SINDS DO 1 OKT( 2026)?$'),
      );
    });

    testWidgets('personen in één kaart met stippellijnen; jouw rij zon-geel; '
        '"open"-pil roze zonder rood vlak', (tester) async {
      await _open(
        tester,
        membership: _player,
        overview: FinesFixtures.overview({
          'rows': [
            FinesFixtures.rowRonald(),
            {
              ...FinesFixtures.rowSam(open: 0, total: 300),
              'key': 'p18',
              'player_id': 18,
              'name': 'Rik Groen',
              'shirt_number': 10,
              'avatar_url': null,
              'count': 1,
              'is_me': true,
            },
            FinesFixtures.rowSam(),
          ],
        }),
        setup: (http) => http.on(
          'GET /teams/3/fines/players/18',
          200,
          FinesFixtures.player(),
        ),
      );

      final people = tester.widget<AppCard>(_key('fines-people'));
      expect(people.padding, EdgeInsets.zero);
      // Eén kaart, geen losse kaart per persoon.
      expect(
        find.descendant(
          of: _key('fines-people'),
          matching: find.byType(AppCard),
        ),
        findsNothing,
      );
      // Jouw rij staat bovenaan, zonder streep eronder (die heeft een rand);
      // alleen tussen de andere twee staat er een.
      expect(
        tester.getTopLeft(_key('fines-row-mine')).dy,
        lessThan(tester.getTopLeft(find.textContaining('Ronald').first).dy),
      );
      expect(
        find.descendant(
          of: _key('fines-people'),
          matching: _key('sticker-divider'),
        ),
        findsOneWidget,
      );

      // Jouw rij: zon-geel, inkrand, ronding 12, schaduw 2, marge 6/2.
      final mine = tester.widget<DecoratedBox>(_key('fines-row-mine'));
      final shadow = (mine.decoration as BoxDecoration).boxShadow!.single;
      expect(shadow.offset, const Offset(0, 1));
      final sticker = tester.widget<Material>(
        find
            .descendant(
              of: _key('fines-row-mine'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(sticker.color, AssistjeDesign.sun);
      final shape = sticker.shape! as RoundedRectangleBorder;
      expect(shape.borderRadius, const BorderRadius.all(Radius.circular(12)));
      expect(shape.side.color, AssistjeDesign.ink);
      final card = tester.getRect(_key('fines-people'));
      final mineRect = tester.getRect(_key('fines-row-mine'));
      expect(mineRect.left - card.left, moreOrLessEquals(6));
      // Even hoog als een gewone rij, avatars recht onder elkaar.
      expect(
        mineRect.height + 2 * 6,
        moreOrLessEquals(tester.getSize(_key('fines-row-u4')).height),
      );
      Finder avatar(String row) =>
          find.descendant(of: _key(row), matching: find.byType(AppAvatar));
      expect(
        tester.getTopLeft(avatar('fines-row-p18')).dx,
        moreOrLessEquals(tester.getTopLeft(avatar('fines-row-u4')).dx),
      );

      // Rijen: avatar 40 met inkrand, overal wit (geen vlak meegegeven, R9).
      final first = tester.widget<AppAvatar>(avatar('fines-row-p18'));
      expect(first.size, 40);
      for (final row in ['fines-row-p18', 'fines-row-u4', 'fines-row-p17']) {
        expect(tester.widget<AppAvatar>(avatar(row)).background, isNull);
      }
      // Tikbaar, dus met het gedeelde pijltje (R6), ook op jouw gele rij.
      for (final row in ['fines-row-p18', 'fines-row-u4', 'fines-row-p17']) {
        expect(
          find.descendant(of: _key(row), matching: find.byType(StickerChevron)),
          findsOneWidget,
        );
      }
      expect(
        tester.getSize(_key('fines-row-u4')).height,
        greaterThanOrEqualTo(44),
      );
      final name = tester.widget<Text>(find.text('Rik Groen').first);
      expect(name.style!.fontSize, 16);
      expect(name.style!.fontWeight, FontWeight.w800);
      final total = tester.widget<Text>(_key('fines-row-total-p17'));
      expect(total.style!.fontFamily, 'ArchivoBlack');
      expect(total.style!.fontSize, 17);

      // "open"-pil: roze met inkrand en donkerrode letters, nooit vol rood.
      // Dezelfde pil als in de rest van de boetepot.
      expect(tester.widget(_key('fines-row-open-p17')), isA<SettingsTag>());
      final pill =
          tester
                  .widget<Container>(
                    find.descendant(
                      of: _key('fines-row-open-p17'),
                      matching: find.byType(Container),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(pill.color, AssistjeDesign.chosenAbsent);
      expect((pill.border! as Border).top.color, AssistjeDesign.ink);
      final pillText = tester.widget<Text>(
        find.descendant(
          of: _key('fines-row-open-p17'),
          matching: find.byType(Text),
        ),
      );
      expect(pillText.data!.replaceAll('\u00A0', ' '), '€ 2,50 OPEN');
      expect(pillText.style!.fontFamily, 'ArchivoNarrow');
      expect(pillText.style!.fontSize, 11);
      expect(pillText.style!.color, const Color(0xFF8F1010));
      expect(_key('fines-row-open-p18'), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) => w is Text && w.style?.color == StatusColors.red600,
        ),
        findsNothing,
      );

      // Jouw rij blijft tikbaar.
      await _tap(tester, _key('fines-row-p18'));
      expect(_key('person-fines-sheet'), findsOneWidget);
    });

    testWidgets('pot met tekeningen en Archivo Black; voor een speler zonder '
        'schaduw', (tester) async {
      await _open(tester, membership: _player);

      final pot = tester.widget<AppCard>(_key('fines-pot'));
      expect(pot.padding, EdgeInsets.zero);
      expect(
        find.descendant(
          of: _key('fines-pot'),
          matching: _key('sticker-divider'),
        ),
        findsNWidgets(2),
      );
      for (final (line, glyph) in [
        ('period-7', GlyphName.coins),
        ('entry-12', GlyphName.beer),
        ('settlement-3', GlyphName.piggy),
      ]) {
        final drawn = tester.widget<Glyph>(_key('pot-line-glyph-$line'));
        expect(drawn.name, glyph, reason: line);
        expect(drawn.size, 30);
      }
      final gain = tester.widget<Text>(_key('pot-line-amount-settlement-3'));
      expect(gain.style!.fontFamily, 'ArchivoBlack');
      expect(gain.style!.fontSize, 16);
      expect(gain.style!.color, const Color(0xFF0D5C34));
      expect(
        tester.widget<Text>(_key('pot-line-amount-entry-12')).style!.color,
        const Color(0xFF8F1010),
      );
      expect(find.textContaining('· door Coach Ronald'), findsOneWidget);
    });

    testWidgets('sectiekoppen in cond 14, 18 erboven en 8 eronder', (
      tester,
    ) async {
      await _open(tester, membership: _player);

      final title = tester.widget<Text>(find.text('PER PERSOON'));
      expect(title.style!.fontFamily, 'ArchivoNarrow');
      expect(title.style!.fontSize, 14);
      expect(find.text('POT'), findsOneWidget);

      final heading = tester.getRect(find.text('PER PERSOON'));
      expect(
        heading.top - tester.getRect(_key('fines-summary')).bottom,
        moreOrLessEquals(18),
      );
      expect(
        tester.getRect(_key('fines-people')).top - heading.bottom,
        moreOrLessEquals(8),
      );
      expect(heading.left, 18 + 4);
    });

    testWidgets('penningmeester: knoppen 14 onder de samenvatting, pot met '
        'schaduw', (tester) async {
      await _open(
        tester,
        membership: _treasurer,
        overview: FinesFixtures.treasurerOverview(),
      );

      expect(
        tester.getRect(_key('fines-give')).top -
            tester.getRect(_key('fines-summary')).bottom,
        moreOrLessEquals(14),
      );
      // Afsluiten zit achter het tandwiel, niet op de kaart.
      expect(_key('fines-close-period'), findsNothing);
    });
  });

  testWidgets('verwijderen in het boetedetail is een '
      'danger-knop (wit, rode letters)', (tester) async {
    await _open(
      tester,
      membership: _treasurer,
      overview: FinesFixtures.treasurerOverview(),
      setup: (http) =>
          http.on(_player17, 200, FinesFixtures.player(canManage: true)),
    );

    await _tap(tester, find.byKey(const ValueKey('fines-row-p17')));
    await _tap(tester, find.byKey(const ValueKey('fine-501')));

    final delete = find.byKey(const ValueKey('fine-edit-delete'));
    expect(delete, findsOneWidget);
    final button = tester.widget<AppButtonBase>(delete);
    expect(button.foreground, AssistjeDesign.dangerText);
  });

  testWidgets('wie weg is maar nog een boete heeft, staat apart met naam', (
    tester,
  ) async {
    await _open(
      tester,
      membership: _treasurer,
      overview: FinesFixtures.overview({
        'rows': [
          FinesFixtures.rowSam(),
          FinesFixtures.rowRonald(),
          {
            ...FinesFixtures.rowSam(open: 1400, total: 1400),
            'key': 'p21',
            'player_id': 21,
            'name': 'Joris Bakker',
            'counting': false,
            'former': true,
          },
        ],
        'can_manage': true,
      }),
      setup: (http) => http.on(
        'GET /teams/3/fines/players/21',
        200,
        FinesFixtures.player(canManage: true),
      ),
    );

    expect(find.text('NIET MEER IN HET TEAM'), findsOneWidget);
    expect(
      find.descendant(
        of: _key('fines-people'),
        matching: _key('fines-row-p21'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: _key('fines-former'),
        matching: _key('fines-row-p21'),
      ),
      findsOneWidget,
    );
    // The heading says it; no "telt niet mee" on top of that.
    expect(find.textContaining('telt niet mee'), findsNothing);

    // His fines open and can be handled; he gets no new ones.
    await _tap(tester, _key('fines-row-p21'));
    expect(_key('person-fines-sheet'), findsOneWidget);
    expect(_key('person-fines-give'), findsNothing);
    await _tap(tester, _key('fine-501'));
    expect(_key('fine-edit-save'), findsOneWidget);
  });

  testWidgets('zonder oud-leden (of met een oude server) geen extra kop', (
    tester,
  ) async {
    await _open(tester, membership: _treasurer);
    expect(_key('fines-former'), findsNothing);
    expect(find.text('NIET MEER IN HET TEAM'), findsNothing);
  });

  testWidgets('open in een andere periode: te zien bij de naam en één tik '
      'verder', (tester) async {
    final player = FinesFixtures.player();
    (player['data'] as Map<String, dynamic>)['open_periods'] = [
      {'id': 6, 'name': 'Q3 2026', 'open_cents': 1000},
      {'id': 7, 'name': 'Q4 2026', 'open_cents': 250},
    ];
    final (_, http) = await _open(
      tester,
      membership: _player,
      overview: FinesFixtures.overview({
        // An older server may put the closed period first.
        'periods': [
          {
            'id': 6,
            'name': 'Q3 2026',
            'closed_at': '2026-09-30T21:14:03+02:00',
            'open_cents': 1000,
          },
          {'id': 7, 'name': 'Q4 2026', 'closed_at': null, 'open_cents': 250},
        ],
        'rows': [
          {...FinesFixtures.rowSam(), 'other_open_cents': 1000},
        ],
        'pot': {
          'balance_cents': -14500,
          'open_cents': 1250,
          'lines': <Object>[],
        },
      }),
      setup: (http) => http.on(_player17, 200, player),
    );

    expect(_text(tester, 'fines-balance'), '− € 145,00');
    expect(
      _text(tester, 'fines-open-elsewhere'),
      'Nog € 10,00 open in andere periodes',
    );
    expect(
      _text(tester, 'fines-row-other-p17'),
      '€ 10,00 open in andere periode',
    );
    expect(
      tester.getRect(_key('fines-period-7')).left,
      lessThan(tester.getRect(_key('fines-period-6')).left),
    );

    await _tap(tester, _key('fines-row-p17'));
    expect(_key('person-fines-period-7'), findsNothing);
    await _tap(tester, _key('person-fines-period-6'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      http
          .requestsTo(_player17)
          .map((r) => r.options.uri.queryParameters['period']),
      ['7', '6'],
    );
  });

  testWidgets('uitdelen zonder naam: de fout komt in beeld; half ingevuld '
      'sluit niet vanzelf', (tester) async {
    await _open(
      tester,
      membership: _treasurer,
      overview: FinesFixtures.treasurerOverview(),
    );
    expect(
      tester.getSize(_key('fines-give')).width,
      tester.getSize(_key('fines-add-pot')).width,
    );
    await _tap(tester, _key('fines-give'));
    await _tap(tester, _key('fine-form-type-35'));
    await _tap(tester, _key('fine-form-submit'));
    expect(_key('fine-form-no-person').hitTestable(), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(_key('sheet-discard-ok'), findsOneWidget);
    await _tap(tester, _key('sheet-discard-back'));
    expect(_key('fine-form-submit'), findsOneWidget);
  });

  testWidgets('melding van een ander team met een half ingevulde boete', (
    tester,
  ) async {
    final (container, backend) = await pumpSignedIn(
      tester,
      teams: [_treasurer, ApiFixtures.zwaluwenMembership()],
      setup: (http) => http
        ..on(_overview, 200, FinesFixtures.treasurerOverview())
        ..on('POST /teams/3/fines', 422, {'message': 'Nee.'}),
    );
    final router = container.read(routerProvider);
    int? team() => container.read(currentMembershipProvider)?.team.id;
    unawaited(router.push(AppRoutes.fines));
    await pumpUntilFound(tester, find.byKey(const ValueKey('fines-screen')));
    await tester.pumpAndSettle();
    await _tap(tester, _key('fines-give'));
    await _tap(tester, _key('fine-form-person-p17'));
    await _tap(tester, _key('fine-form-type-35'));

    final handler = container.read(deepLinkHandlerProvider);
    Future<void> notification(String url) async {
      unawaited(handler.handlePushData({'url': url, 'team_id': '9'}));
      await tester.pumpAndSettle();
    }

    // Two shortly after each other: one question, and one answer for both.
    await notification('/agenda');
    await notification('/profile');
    expect(_key('sheet-discard-ok'), findsOneWidget);
    await _tap(tester, _key('sheet-discard-back'));
    expect(_key('sheet-discard-ok'), findsNothing);
    expect(router.state.uri.path, AppRoutes.fines);
    expect(team(), 3);

    // Saving still works, for the team the form belongs to.
    await _tap(tester, _key('fine-form-submit'));
    expect(backend.http.requestsTo('POST /teams/3/fines'), hasLength(1));
    expect(_key('fine-form-error'), findsOneWidget);

    await notification('/profile');
    await _tap(tester, _key('sheet-discard-ok'));
    expect(_key('fine-form-submit'), findsNothing);
    expect(router.state.uri.path, AppRoutes.profile);
    expect(team(), 9);
  });
}
