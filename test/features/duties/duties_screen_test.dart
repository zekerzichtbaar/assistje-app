import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/sticker_chevron.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/duties/presentation/widgets/duties_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'duties_fixtures.dart';

const _index = 'GET /teams/3/duties';
const _store = 'POST /teams/3/duties/assignments';

final Map<String, dynamic> _trainer = ApiFixtures.membership(role: 'trainer');

/// Antwoordt per `?type=`: `wassen` → groepen, anders het individuele type.
FakeResponse _byType(RecordedRequest r) => FakeResponse(
  200,
  r.options.uri.queryParameters['type'] == 'wassen'
      ? DutiesFixtures.groups()
      : DutiesFixtures.individual(),
);

Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [_trainer],
    setup: (http) {
      http.routes[_index] = _byType;
      setup?.call(http);
    },
  );
  unawaited(container.read(routerProvider).push(AppRoutes.duties));
  await pumpUntilFound(tester, find.byKey(const ValueKey('duties-screen')));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Finder _inScreen(Finder finder) => find.descendant(
  of: find.byKey(const ValueKey('duties-screen')),
  matching: finder,
);

Finder _key(String key) => find.byKey(ValueKey(key));

/// Hoe vaak VoiceOver [text] voorleest in het knooppunt van [card].
int _reads(WidgetTester tester, Finder card, String text) =>
    text.allMatches(_cardNode(tester, card).label).length;

/// Het knooppunt van een beurtkaart: de kaart is zelf een knop (tik =
/// wijzigen), dus het eerste [TapInk] erin.
SemanticsNode _cardNode(WidgetTester tester, Finder card) =>
    tester.getSemantics(
      find.descendant(of: card, matching: find.byType(TapInk)).first,
    );

/// Het aantal in een blokkop.
int? _count(WidgetTester tester, String section) => tester
    .widget<DutiesSectionTitle>(
      find
          .descendant(
            of: _key(section),
            matching: find.byType(DutiesSectionTitle),
          )
          .first,
    )
    .count;

/// Het stickervlak van een [DutiesStickerButton] (zonder het tikvlak).
Finder _face(Finder button) =>
    find.descendant(of: button, matching: find.byType(AnimatedContainer));

BoxDecoration _faceDecoration(WidgetTester tester, Finder button) =>
    tester.widget<AnimatedContainer>(_face(button)).decoration!
        as BoxDecoration;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('trainer: individueel wedstrijdtype met beurten en tellers', (
    tester,
  ) async {
    await _open(tester);

    expect(currentTitle(tester), 'Diensten');
    expect(find.byKey(const ValueKey('duties-types')), findsOneWidget);
    expect(_inScreen(find.text('WASSEN')), findsOneWidget);
    expect(find.textContaining('GEPLANDE BEURTEN'), findsOneWidget);
    expect(_count(tester, 'duties-assignments'), 1);
    expect(_inScreen(find.text('Vogels 3 – Kraaien 1')), findsOneWidget);
    expect(find.textContaining('Sam de Vries'), findsWidgets);
    expect(find.byKey(const ValueKey('duties-auto-assign')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('duties-season-counts')),
    );
    expect(find.text('BEURTEN DIT SEIZOEN'), findsOneWidget);
    expect(find.text('Kim Jansen'), findsOneWidget);
    // Individueel: geen groepenkaart.
    expect(find.byKey(const ValueKey('duties-groups')), findsNothing);
  });

  testWidgets('nieuwe beurt: verplicht veld, 422 inline, dan opgeslagen', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(_store, 422, {
        'message': 'Kies wie de dienst doet.',
        'errors': {
          'member_key': ['Deze persoon zit niet in de pool.'],
          'player_id': ['Deze persoon zit niet in de pool.'],
        },
      }),
    );

    await _tap(tester, find.byKey(const ValueKey('duties-plan')));
    expect(find.text('Beurt toewijzen'), findsOneWidget);

    // Zonder wedstrijd: inline melding, geen verzoek.
    await _tap(tester, find.byKey(const ValueKey('duty-plan-form-save')));
    expect(find.text('Kies een wedstrijd.'), findsOneWidget);
    expect(http.requestsTo(_store), isEmpty);

    await _tap(
      tester,
      find.byKey(const ValueKey('duty-plan-form-row-0-match')),
    );
    await _tap(tester, find.textContaining('Merels 2').last);
    await _tap(tester, find.byKey(const ValueKey('duty-plan-form-save')));

    // Kim (minste beurten) staat voorgesteld.
    expect(http.requestsTo(_store).single.body, {
      'duty_type_id': 3,
      'mode': 'individual',
      'member_key': 'p_18',
      'dates': [
        {'event_id': 815},
      ],
    });
    expect(find.text('Deze persoon zit niet in de pool.'), findsOneWidget);

    http.on(_store, 201, DutiesFixtures.stored());
    final before = http.requestsTo(_index).length;
    await _tap(tester, find.byKey(const ValueKey('duty-plan-form-save')));
    expect(find.byKey(const ValueKey('duty-plan-form-save')), findsNothing);
    // De melding van de server.
    expect(find.text('Beurt ingepland.'), findsOneWidget);
    expect(http.requestsTo(_index).length, before + 1);
  });

  testWidgets('afvinken, wijzigen en verwijderen van een beurt', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on(
          'POST /teams/3/duties/assignments/120/done',
          200,
          DutiesFixtures.savedAssignment(),
        )
        ..on(
          'PATCH /teams/3/duties/assignments/120',
          200,
          DutiesFixtures.savedAssignment(),
        )
        ..on('DELETE /teams/3/duties/assignments/120', 204),
    );

    await _tap(
      tester,
      find.byKey(const ValueKey('duties-assignment-120-done')),
    );
    expect(
      http.requestsTo('POST /teams/3/duties/assignments/120/done'),
      hasLength(1),
    );

    // Tik op de kaart = wijzigen (scherm 10): geen potlood meer.
    expect(
      find.byKey(const ValueKey('duties-assignment-120-edit')),
      findsNothing,
    );
    await _tap(tester, find.byKey(const ValueKey('duties-assignment-120')));
    expect(find.text('Beurt bewerken'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('duty-edit-form-notes')),
      'Vlag meenemen',
    );
    await _tap(tester, find.byKey(const ValueKey('duty-edit-form-save')));
    expect(
      http.requestsTo('PATCH /teams/3/duties/assignments/120').single.body,
      {
        'member_key': 'p_17',
        'event_id': 812,
        'starts_at': null,
        'ends_at': null,
        'notes': 'Vlag meenemen',
      },
    );

    // Verwijderen: geen prullenbak in de kaart, wel onderaan het venster,
    // met een vraag. Annuleren stuurt niets en houdt het venster open.
    expect(
      find.byKey(const ValueKey('duties-assignment-120-delete')),
      findsNothing,
    );
    await _tap(tester, find.byKey(const ValueKey('duties-assignment-120')));
    await _tap(tester, find.byKey(const ValueKey('duty-edit-form-delete')));
    expect(find.text('Verwijder de beurt van ma 12 okt?'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('duties-confirm-cancel')));
    expect(http.requestsTo('DELETE /teams/3/duties/assignments/120'), isEmpty);
    expect(find.text('Beurt bewerken'), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('duty-edit-form-delete')));
    await _tap(tester, find.byKey(const ValueKey('duties-confirm-ok')));
    expect(
      http.requestsTo('DELETE /teams/3/duties/assignments/120'),
      hasLength(1),
    );
    expect(find.text('Beurt bewerken'), findsNothing);
  });

  testWidgets('groepsdienst: wisselen, volgorde en groep aanmaken', (
    tester,
  ) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on('POST /teams/3/duties/groups/reorder', 204)
        ..on('POST /teams/3/duties/groups', 201, DutiesFixtures.savedGroup()),
    );

    await _tap(tester, _inScreen(find.text('WASSEN')));
    expect(http.requestsTo(_index).last.options.uri.queryParameters, {
      'type': 'wassen',
    });
    expect(find.byKey(const ValueKey('duties-groups')), findsOneWidget);
    expect(find.textContaining('GROEPEN'), findsOneWidget);
    expect(_count(tester, 'duties-groups'), 2);
    // Korte namen in beeld, de volle namen voor VoiceOver.
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && w.semanticsLabel == 'Coach Ronald, Sam de Vries',
      ),
      findsOneWidget,
    );
    expect(find.text('Geen leden'), findsOneWidget);
    expect(find.textContaining('GEPLANDE DATUMS'), findsOneWidget);
    expect(_count(tester, 'duties-assignments'), 1);
    // Geen wedstrijddienst: niet automatisch verdelen.
    expect(find.byKey(const ValueKey('duties-auto-assign')), findsNothing);

    await _tap(tester, find.byKey(const ValueKey('duties-group-8-up')));
    expect(http.requestsTo('POST /teams/3/duties/groups/reorder').single.body, {
      'ids': [8, 7],
    });

    await _tap(tester, find.byKey(const ValueKey('duties-group-add')));
    expect(find.text('Nieuwe groep'), findsWidgets);
    await _tap(tester, find.byKey(const ValueKey('duty-group-form-save')));
    expect(find.text('Geef de groep een naam.'), findsOneWidget);
    expect(http.requestsTo('POST /teams/3/duties/groups'), isEmpty);

    await tester.enterText(
      find.byKey(const ValueKey('duty-group-form-name')),
      'Groep C',
    );
    await _tap(
      tester,
      find.byKey(const ValueKey('duty-group-form-member-u_4')),
    );
    await _tap(tester, find.byKey(const ValueKey('duty-group-form-save')));
    expect(http.requestsTo('POST /teams/3/duties/groups').single.body, {
      'duty_type_id': 1,
      'name': 'Groep C',
      'member_keys': ['u_4'],
    });
    expect(find.byKey(const ValueKey('duty-group-form-save')), findsNothing);
  });

  testWidgets('groep verwijderen vanuit het formulier', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on('DELETE /teams/3/duties/groups/7', 204),
    );
    await _tap(tester, _inScreen(find.text('WASSEN')));

    // R6: tikken opent de groep, dus de rij heeft het gedeelde pijltje.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('duties-group-7')),
        matching: find.byType(StickerChevron),
      ),
      findsOneWidget,
    );
    await _tap(tester, find.byKey(const ValueKey('duties-group-7')));
    expect(find.text('Groep bewerken'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('duty-group-form-delete')));
    expect(
      find.text('De 4 beurten van deze groep gaan ook weg, gedaan of niet.'),
      findsOneWidget,
    );
    await _tap(tester, find.byKey(const ValueKey('duties-confirm-cancel')));
    expect(http.requestsTo('DELETE /teams/3/duties/groups/7'), isEmpty);
    await _tap(tester, find.byKey(const ValueKey('duty-group-form-delete')));
    await _tap(tester, find.byKey(const ValueKey('duties-confirm-ok')));
    expect(http.requestsTo('DELETE /teams/3/duties/groups/7'), hasLength(1));
    expect(find.text('Verwijderd'), findsOneWidget);
  });

  for (final (count, planned, question) in [
    // Een oudere server zegt niet hoeveel er gepland is en haalt alles weg.
    (0, null, 'Verwijder groep Groep A?'),
    (1, null, 'Verwijder groep Groep A? De beurt van deze groep gaat ook weg.'),
    (0, 0, 'Verwijder groep Groep A?'),
    (1, 1, 'Verwijder groep Groep A? De geplande beurt gaat ook weg.'),
    (
      2,
      0,
      'Verwijder groep Groep A? '
          'Wat al geweest of afgevinkt is, blijft bewaard.',
    ),
    (
      5,
      2,
      'Verwijder groep Groep A? De 2 geplande beurten gaan ook weg. '
          'Wat al geweest of afgevinkt is, blijft bewaard.',
    ),
  ]) {
    testWidgets('groep met $count beurten, $planned gepland: de vraag klopt', (
      tester,
    ) async {
      await _open(
        tester,
        setup: (http) => http.on(
          _index,
          200,
          DutiesFixtures.groups(
            groups: [DutiesFixtures.group(count: count, planned: planned)],
          ),
        ),
      );
      await _tap(tester, find.byKey(const ValueKey('duties-group-7')));
      await _tap(tester, find.byKey(const ValueKey('duty-group-form-delete')));
      // The question is the title, the rest explains it.
      final end = question.indexOf('?') + 1;
      expect(find.text(question.substring(0, end)), findsOneWidget);
      if (end < question.length) {
        expect(find.text(question.substring(end + 1)), findsOneWidget);
      }
    });
  }

  testWidgets('weggehaalde groep: telt mee, en zijn beurt is te wijzigen', (
    tester,
  ) async {
    final base = DutiesFixtures.groups();
    final turn =
        ((base['data'] as Map<String, dynamic>)['assignments'] as List).single
            as Map<String, dynamic>;
    final (_, http) = await _open(
      tester,
      setup: (http) => http
        ..on(
          _index,
          200,
          DutiesFixtures.groups(
            groups: [DutiesFixtures.group(id: 8, name: 'Groep B', count: 3)],
            assignments: [
              for (final id in [130, 131])
                {...turn, 'id': id, 'group_id': 7, 'group_name': 'Groep Oud'},
            ],
          ),
        )
        ..on('PATCH /teams/3/duties/assignments/130', 200, {'data': turn}),
    );

    expect(find.byKey(const ValueKey('duties-group-7')), findsNothing);
    final season = find.byKey(const ValueKey('duties-season-counts'));
    await tester.scrollUntilVisible(
      season,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    for (final text in ['Groep B', '3', 'Groep Oud', '2']) {
      expect(find.descendant(of: season, matching: find.text(text)), findsOne);
    }

    await _tap(tester, find.byKey(const ValueKey('duties-assignment-130')));
    expect(find.text('Groep Oud (2×)'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('duty-edit-form-save')));
    final sent = http.requestsTo('PATCH /teams/3/duties/assignments/130');
    expect((sent.single.body! as Map)['duty_group_id'], 7);
  });

  testWidgets('een fout bij afvinken geeft een toast', (tester) async {
    final (_, http) = await _open(
      tester,
      setup: (http) => http.on(
        'POST /teams/3/duties/assignments/120/done',
        403,
        {'message': 'Geen toegang.'},
      ),
    );
    await _tap(
      tester,
      find.byKey(const ValueKey('duties-assignment-120-done')),
    );
    expect(find.text('Dat lukte niet'), findsOneWidget);
    expect(find.text('Geen toegang.'), findsOneWidget);
    expect(http.requestsTo(_index).length, greaterThanOrEqualTo(1));
  });

  testWidgets('403: alleen voor de trainer', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on(_index, 403, {'message': 'Geen toegang.'}),
    );
    expect(currentTitle(tester), 'Diensten');
    expect(find.byKey(const ValueKey('duties-forbidden')), findsOneWidget);
    expect(find.text('Alleen voor de trainer'), findsOneWidget);
  });

  testWidgets('404: nog geen diensten, de knop gaat naar Instellingen', (
    tester,
  ) async {
    final (container, _) = await _open(
      tester,
      setup: (http) => http.on(_index, 404, {'message': 'Not found.'}),
    );
    expect(find.byKey(const ValueKey('duties-not-found')), findsOneWidget);
    // Opnieuw laden helpt niet: de diensttypes maak je bij de instellingen.
    expect(find.byKey(const ValueKey('duties-retry')), findsNothing);
    expect(find.text('Opnieuw proberen'), findsNothing);
    final button = find.byKey(const ValueKey('duties-to-settings'));
    expect(
      find.descendant(of: button, matching: find.text('Naar Instellingen')),
      findsOneWidget,
    );

    await _tap(tester, button);
    // Meteen bij het onderdeel Diensten, niet eerst de lijst.
    expect(
      container.read(routerProvider).state.uri.toString(),
      AppRoutes.settingsSection('types'),
    );
  });

  testWidgets(
    'één of meer personen: aanvinken, fouten van de server, melding',
    (tester) async {
      final (_, http) = await _open(
        tester,
        setup: (http) {
          http.routes[_index] = (_) =>
              FakeResponse(200, DutiesFixtures.multi());
          // Thuiswedstrijd bij een type dat alleen bij uitwedstrijden geldt.
          http.on(_store, 422, {
            'message': 'Rijden geldt alleen bij uitwedstrijden.',
            'errors': {
              'dates.0.event_id': ['Rijden geldt alleen bij uitwedstrijden.'],
            },
          });
        },
      );

      // Geen automatisch verdelen bij "Eén of meer"; wel de uitleg.
      expect(find.byKey(const ValueKey('duties-auto-assign')), findsNothing);
      expect(
        find.text('Eén of meer personen per wedstrijd: vink aan wie er staat.'),
        findsOneWidget,
      );

      await _tap(tester, find.byKey(const ValueKey('duties-plan')));
      expect(find.text('Beurt toewijzen'), findsOneWidget);
      // Aanvinken i.p.v. één keuze; niemand vooraf aangevinkt. De volgorde
      // legt Daan boven de sheet uit (licht).
      expect(find.byKey(const ValueKey('duty-plan-form-who')), findsNothing);
      expect(find.text('Niemand gekozen'), findsOneWidget);
      expect(
        find.text('Wie de minste beurten heeft, staat bovenaan.'),
        findsOneWidget,
      );

      await _tap(
        tester,
        find.byKey(const ValueKey('duty-plan-form-row-0-match')),
      );
      await _tap(tester, find.textContaining('Kraaien 1').last);
      await _tap(tester, find.byKey(const ValueKey('duty-plan-form-save')));
      expect(find.byKey(const ValueKey('duty-plan-form-who-error')), findsOne);
      expect(http.requestsTo(_store), isEmpty);

      await _tap(
        tester,
        find.byKey(const ValueKey('duty-plan-form-person-p_17')),
      );
      await _tap(
        tester,
        find.byKey(const ValueKey('duty-plan-form-person-p_18')),
      );
      expect(find.textContaining('2 gekozen'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('duty-plan-form-save')));

      // In lijstvolgorde (minste beurten eerst).
      expect(http.requestsTo(_store).single.body, {
        'duty_type_id': 5,
        'mode': 'multi',
        'member_keys': ['p_18', 'p_17'],
        'dates': [
          {'event_id': 812},
        ],
      });
      // De servermelding staat bij de wedstrijd.
      expect(
        find.text('Rijden geldt alleen bij uitwedstrijden.'),
        findsOneWidget,
      );

      // Lege selectie die de server toch weigert: melding onder "Wie".
      http.on(_store, 422, {
        'message': 'Kies wie de dienst doet.',
        'errors': {
          'member_keys': ['Kies wie de dienst doet.'],
        },
      });
      await _tap(tester, find.byKey(const ValueKey('duty-plan-form-save')));
      expect(find.byKey(const ValueKey('duty-plan-form-who-error')), findsOne);

      http.on(
        _store,
        201,
        DutiesFixtures.stored(message: '2 mensen ingedeeld.'),
      );
      await _tap(tester, find.byKey(const ValueKey('duty-plan-form-save')));
      expect(find.byKey(const ValueKey('duty-plan-form-save')), findsNothing);
      expect(find.text('2 mensen ingedeeld.'), findsOneWidget);
    },
  );

  testWidgets('verdelen: een 422 van de server komt als toast', (tester) async {
    await _open(
      tester,
      setup: (http) => http.on('POST /teams/3/duties/auto-assign', 422, {
        'message': 'Bij "Eén of meer personen" kies je zelf wie er staat.',
        'errors': {
          'duty_type_id': [
            'Bij "Eén of meer personen" kies je zelf wie er staat.',
          ],
        },
      }),
    );
    await _tap(tester, find.byKey(const ValueKey('duties-auto-assign')));
    await _tap(tester, find.byKey(const ValueKey('duties-confirm-ok')));
    expect(find.text('Dat lukte niet'), findsOneWidget);
    expect(
      find.text('Bij "Eén of meer personen" kies je zelf wie er staat.'),
      findsOneWidget,
    );
  });

  group('bord Diensten (licht)', () {
    testWidgets('zijmarge 18, soorten over de breedte, kop met zwart aantal '
        'en stickerknoppen, uitleg buiten de kaart', (tester) async {
      await _open(tester);
      final width = tester.getSize(_key('duties-screen')).width;

      // Twee soorten: de tabs delen de breedte, 18 van de kant.
      final types = _key('duties-types');
      expect(tester.widget<AppTabPills<String>>(types).fullWidth, isTrue);
      expect(tester.getRect(types).left, 18);
      expect(tester.getRect(types).right, width - 18);
      expect(tester.getRect(_key('duties-assignments')).left, 18);
      // 14 tussen de soorten en de kop.
      expect(
        tester.getRect(_key('duties-assignments')).top -
            tester.getRect(types).bottom,
        moreOrLessEquals(14),
      );

      // Het aantal: rustige cijfers achter de kop, zoals bij elke andere kop.
      expect(_count(tester, 'duties-assignments'), 1);

      // Toevoegen: de plusknop van elk scherm.
      final plan = _key('duties-plan');
      expect(tester.widget(plan), isA<StickerAddButton>());
      expect(tester.getSize(plan), const Size.square(44));
      expect(find.bySemanticsLabel(RegExp('^Nieuwe beurt\$')), findsOneWidget);
      // Eerlijk verdelen: wit, ook met schaduw.
      final auto = _key('duties-auto-assign');
      expect(_faceDecoration(tester, auto).color, Colors.white);
      expect(
        _faceDecoration(tester, auto).boxShadow!.single.offset,
        const Offset(0, 2),
      );

      // De uitleg staat buiten de kaart: 10 onder de kop, 14 boven de
      // eerste beurt.
      final hint = tester.widget<Text>(_key('duties-hint'));
      expect(hint.style!.fontSize, 13);
      final hintRect = tester.getRect(_key('duties-hint'));
      expect(hintRect.top - tester.getRect(plan).bottom, moreOrLessEquals(10));
      expect(
        tester.getRect(_key('duties-assignment-120')).top - hintRect.bottom,
        moreOrLessEquals(14),
      );
      expect(
        find.descendant(
          of: _key('duties-assignment-120'),
          matching: _key('duties-hint'),
        ),
        findsNothing,
      );
    });

    testWidgets('één sticker per beurt: datumblok 52 met perzik band, '
        'pijltje en afvinkknop in zijn kleur, tikvlak 44', (tester) async {
      await _open(
        tester,
        setup: (http) => http.routes[_index] = (_) => FakeResponse(
          200,
          DutiesFixtures.individual(
            assignments: [
              DutiesFixtures.assignment(),
              DutiesFixtures.assignment(
                id: 121,
                markedDoneAt: '2026-10-12T20:00:00+02:00',
              ),
            ],
          ),
        ),
      );

      // Geen rijen in één kaart meer: elke beurt is een eigen sticker.
      for (final id in [120, 121]) {
        final card = tester.widget<AppCard>(_key('duties-assignment-$id'));
        // De kaartronding van het thema (18 in licht).
        expect(card.radius, isNull);
      }
      expect(
        tester.getRect(_key('duties-assignment-121')).top -
            tester.getRect(_key('duties-assignment-120')).bottom,
        moreOrLessEquals(14),
      );
      expect(
        find.descendant(
          of: _key('duties-assignments'),
          matching: _key('sticker-divider'),
        ),
        findsNothing,
      );

      // Datumblok: 52 breed, inkrand, zon-gele band met de weekdag.
      final card = _key('duties-assignment-120');
      final date = find.descendant(
        of: card,
        matching: _key('duties-date-block'),
      );
      expect(
        find.descendant(of: card, matching: find.byType(DutiesDateBlock)),
        findsOneWidget,
      );
      expect(tester.getSize(date).width, 52);
      final dateBox =
          tester.widget<Container>(date).decoration! as BoxDecoration;
      expect(dateBox.borderRadius, BorderRadius.circular(10));
      expect((dateBox.border! as Border).top.color, AssistjeDesign.ink);
      final band = find.descendant(
        of: card,
        matching: _key('duties-date-block-band'),
      );
      expect(
        (tester.widget<Container>(band).decoration! as BoxDecoration).color,
        AssistjeDesign.peach,
      );
      expect(
        find.descendant(of: band, matching: find.text('MA')),
        findsOneWidget,
      );
      final day = tester.widget<Text>(
        find.descendant(of: date, matching: find.text('12')),
      );
      expect(day.style!.fontFamily, 'ArchivoBlack');
      expect(day.style!.fontSize, 20);
      // VoiceOver leest de datum uit het blok: de titel noemt hem hier niet.
      // Elke beurt is een eigen knop (tik = wijzigen) en leest zijn datum één
      // keer, direct voor de titel.
      expect(_reads(tester, card, 'ma 12 okt'), 1);
      expect(_reads(tester, card, 'ma 12 okt\nVogels 3 – Kraaien 1'), 1);

      // Titel Figtree 800 16, wie eronder 14.
      final title = tester.widget<Text>(
        find.descendant(of: card, matching: find.text('Vogels 3 – Kraaien 1')),
      );
      expect(title.style!.fontSize, 16);
      expect(title.style!.fontWeight, FontWeight.w800);
      expect(
        tester
            .widget<Text>(
              find.descendant(of: card, matching: find.text('Sam de Vries')),
            )
            .style!
            .fontSize,
        14,
      );

      // Afvinken is een vakje (scherm 10 uit de PDF): leeg zolang de beurt
      // open staat, groen met vinkje als hij gedaan is.
      Finder action(int id, String what) => _key('duties-assignment-$id-$what');
      bool boxValue(int id) => tester
          .widget<StickerCheckBox>(
            find.descendant(
              of: action(id, 'done'),
              matching: find.byType(StickerCheckBox),
            ),
          )
          .value;
      expect(boxValue(120), isFalse);
      expect(boxValue(121), isTrue);
      // Gedaan staat als groen labeltje achter de titel, als in "Jouw beurten".
      expect(_key('duties-assignment-121-done-tag'), findsOneWidget);
      expect(_key('duties-assignment-120-done-tag'), findsNothing);
      // Het vakje staat in dezelfde rij als de titel, rechts in de kaart; het
      // pijltje (tik = wijzigen) ervoor. Potlood en prullenbak zijn weg.
      final cardRect = tester.getRect(card);
      final doneRect = tester.getRect(action(120, 'done'));
      expect(cardRect.right - doneRect.right, moreOrLessEquals(10));
      final chevron = find.descendant(
        of: card,
        matching: find.byType(StickerChevron),
      );
      expect(chevron, findsOneWidget);
      expect(tester.getRect(chevron).right, lessThan(doneRect.left));
      for (final id in [120, 121]) {
        expect(action(id, 'edit'), findsNothing);
        expect(action(id, 'delete'), findsNothing);
        expect(
          find.descendant(
            of: _key('duties-assignment-$id'),
            matching: find.byType(DutiesStickerButton),
          ),
          findsNothing,
        );
      }
      expect(find.bySemanticsLabel('Afvinken als gedaan'), findsOneWidget);
      expect(find.bySemanticsLabel('Toch niet gedaan'), findsOneWidget);
      // Het vakje is 26, het tikvlak 44.
      final button = action(120, 'done');
      expect(
        tester.getSize(
          find.descendant(of: button, matching: find.byType(StickerCheckBox)),
        ),
        const Size.square(26),
      );
      expect(tester.getSize(button), const Size.square(44));

      // De kaart zelf is de knop: VoiceOver hoort een knop met de titel, en
      // de afvinkknop blijft een eigen knop.
      expect(
        _cardNode(tester, card),
        isSemantics(
          isButton: true,
          hasTapAction: true,
          label: 'ma 12 okt\nVogels 3 – Kraaien 1\nSam de Vries',
        ),
      );
    });

    testWidgets('tik op de kaart opent Beurt bewerken; afvinken opent niets', (
      tester,
    ) async {
      final (_, http) = await _open(
        tester,
        setup: (http) => http.on(
          'POST /teams/3/duties/assignments/120/done',
          200,
          DutiesFixtures.savedAssignment(),
        ),
      );
      await _tap(
        tester,
        find.byKey(const ValueKey('duties-assignment-120-done')),
      );
      expect(
        http.requestsTo('POST /teams/3/duties/assignments/120/done'),
        hasLength(1),
      );
      expect(find.text('Beurt bewerken'), findsNothing);

      // Ook op het pijltje tikken opent de beurt.
      await _tap(
        tester,
        find.descendant(
          of: _key('duties-assignment-120'),
          matching: find.byType(StickerChevron),
        ),
      );
      expect(find.text('Beurt bewerken'), findsOneWidget);
      expect(_key('duty-edit-form-delete'), findsOneWidget);
    });

    testWidgets('seizoensrijen: naam, per beurt het icoon van de dienst en '
        'het aantal, stippellijn ertussen', (tester) async {
      await _open(tester);
      final season = _key('duties-season-counts');
      await tester.ensureVisible(season);
      await tester.pumpAndSettle();

      final card = tester.widget<AppCard>(
        find.descendant(of: season, matching: find.byType(AppCard)),
      );
      expect(card.padding, EdgeInsets.zero);
      expect(
        find.descendant(of: season, matching: _key('sticker-divider')),
        findsOneWidget,
      );

      // Sam de Vries (2), Kim Jansen (1): vlaggen, want "Vlaggen" is de soort.
      Finder row(int index) => _key('duties-season-row-$index');
      List<Glyph> glyphs(int index) => tester
          .widgetList<Glyph>(
            find.descendant(of: row(index), matching: find.byType(Glyph)),
          )
          .toList();
      expect(glyphs(0), hasLength(2));
      expect(glyphs(1), hasLength(1));
      expect(glyphs(0).first.name, GlyphName.flag);
      expect(glyphs(0).first.size, 20);
      expect(tester.getSize(row(0)).height, greaterThanOrEqualTo(46));

      final count = tester.widget<Text>(
        find.descendant(of: row(0), matching: find.text('2')),
      );
      expect(count.style!.fontFamily, 'ArchivoBlack');
      expect(count.style!.fontSize, 16);
      final name = tester.widget<Text>(
        find.descendant(of: row(0), matching: find.text('Sam de Vries')),
      );
      expect(name.style!.fontSize, 15);
      expect(name.style!.fontWeight, FontWeight.w600);
      expect(
        find.bySemanticsLabel(RegExp('Sam de Vries.*2', dotAll: true)),
        findsOneWidget,
      );
    });

    testWidgets('groepen: stickerpijltjes met tikvlak 44; zonder groepen is '
        'toevoegen uit en zonder schaduw', (tester) async {
      var groups = true;
      await _open(
        tester,
        setup: (http) => http.routes[_index] = (r) => FakeResponse(
          200,
          r.options.uri.queryParameters['type'] == 'wassen'
              ? DutiesFixtures.groups(
                  groups: groups ? null : [],
                  assignments: groups ? null : [],
                )
              : DutiesFixtures.individual(),
        ),
      );
      await _tap(tester, _inScreen(find.text('WASSEN')));

      // Groepenkaart in dezelfde stijl: kop met aantal en plusknop.
      expect(_count(tester, 'duties-groups'), 2);
      expect(tester.widget(_key('duties-group-add')), isA<StickerAddButton>());
      expect(
        find.descendant(
          of: _key('duties-groups'),
          matching: _key('sticker-divider'),
        ),
        findsOneWidget,
      );
      // Omhoog/omlaag: stickertjes van 40 met een tikvlak van 44; de
      // bovenste kan niet omhoog (uit, zonder schaduw).
      final up = _key('duties-group-7-up');
      final down = _key('duties-group-7-down');
      expect(tester.getSize(_face(down)), const Size.square(40));
      expect(tester.getSize(down), const Size.square(44));
      expect(
        _faceDecoration(tester, down).boxShadow!.single.offset,
        const Offset(0, 1),
      );
      expect(tester.widget<DutiesStickerButton>(up).onTap, isNull);
      expect(_faceDecoration(tester, up).boxShadow, isEmpty);

      // Zonder groepen: plannen is zichtbaar uit, zonder schaduw.
      groups = false;
      await _tap(tester, _inScreen(find.text('VLAGGEN')));
      await _tap(tester, _inScreen(find.text('WASSEN')));
      final plan = _key('duties-plan');
      expect(tester.widget<StickerAddButton>(plan).onTap, isNull);
      expect(_key('duties-season-counts'), findsNothing);
      expect(_key('duties-groups-empty'), findsOneWidget);
    });

    testWidgets('datumblok: een beurt zonder wie noemt de datum in de titel, '
        'VoiceOver leest hem één keer', (tester) async {
      await _open(
        tester,
        setup: (http) => http.routes[_index] = (r) => FakeResponse(
          200,
          r.options.uri.queryParameters['type'] == 'wassen'
              ? DutiesFixtures.groups(
                  assignments: [
                    {
                      ...DutiesFixtures.assignment(id: 131),
                      'scheduled_for': '2026-10-14',
                      'player_id': null,
                      'member_key': null,
                      'player_name': null,
                      'event_id': null,
                      'event_label': null,
                    },
                  ],
                )
              : DutiesFixtures.individual(),
        ),
      );
      await _tap(tester, _inScreen(find.text('WASSEN')));

      final card = _key('duties-assignment-131');
      expect(
        find.descendant(of: card, matching: find.byType(DutiesDateBlock)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.text('wo 14 okt')),
        findsOneWidget,
      );
      expect(_reads(tester, card, '14 okt'), 1);
    });
  });
}
