import 'dart:math' as math;

import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/widgets/app_card.dart';
import 'package:assistje/core/widgets/date_tile.dart';
import 'package:assistje/core/widgets/glyph.dart';
import 'package:assistje/core/widgets/network_logo.dart';
import 'package:assistje/core/widgets/sticker_tag.dart';
import 'package:assistje/core/widgets/tilted_tile.dart';
import 'package:assistje/features/agenda/application/agenda_items.dart';
import 'package:assistje/features/agenda/data/models/agenda_models.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_b4.dart';
import 'package:assistje/features/agenda/presentation/widgets/duty_card.dart';
import 'package:assistje/features/agenda/presentation/widgets/duty_icons.dart';
import 'package:assistje/features/agenda/presentation/widgets/event_card.dart';
import 'package:assistje/features/agenda/presentation/widgets/rsvp_fx.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/shell.dart';

// De agenda: ontwerp B4 uit vogels3 `Components/Agenda/AgendaParts.tsx`.

const _rsvpRoute = 'PATCH /teams/3/events/412/attendance';

/// Tijd zoals het toestel hem toont (CI draait in UTC).
String _local(String iso) =>
    DateFormat('HH:mm').format(DateTime.parse(iso).toLocal());

Finder _inRow(Finder finder) =>
    find.descendant(of: find.byType(B4EventRow), matching: finder);

Finder _glyph(GlyphName name) =>
    find.byWidgetPredicate((w) => w is Glyph && w.name == name);

const _logo = 'https://vogels-3.assistje.nl/storage/club-logos/BBKT46Y.png';

/// Eén rij los (licht, of met [dark] het donkere thema).
Future<void> _pumpRow(
  WidgetTester tester,
  Widget row, {
  bool dark = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? AppTheme.dark('#006837') : AppTheme.light('#006837'),
      locale: const Locale('nl'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(16), child: row),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// De opkomststicker ([B4TurnoutBar]): inkrand óver de vlakken, links
/// veldgroen [erbij], rechts [open] op wit, zonder schaduw.
void expectTurnout(
  WidgetTester tester, {
  required String erbij,
  required String open,
}) {
  final bar = find.byType(B4TurnoutBar);
  expect(bar, findsOneWidget);
  final left = find.byKey(const ValueKey('b4-there'));
  expect(find.descendant(of: left, matching: find.text(erbij)), findsOneWidget);
  expect(tester.widget<Container>(left).color, AssistjeDesign.grass);
  expect(find.descendant(of: bar, matching: find.text(open)), findsOneWidget);
  final outline = tester
      .widgetList<Container>(
        find.descendant(of: bar, matching: find.byType(Container)),
      )
      .map((c) => c.foregroundDecoration)
      .whereType<BoxDecoration>()
      .single;
  final edge = (outline.border! as Border).top;
  expect(edge.color, AssistjeDesign.ink);
  expect(edge.width, AssistjeDesign.stickerBorder);
  expect(outline.borderRadius, BorderRadius.circular(7));
  expect(outline.boxShadow, isNull);
}

void main() {
  setUpAll(() => initializeDateFormatting('nl'));

  final player = ApiFixtures.membership();

  testWidgets('dagkop, wedstrijdveld, aanwezig en drie rondjes', (
    tester,
  ) async {
    await pumpSignedIn(
      tester,
      teams: [player],
      agenda: ApiFixtures.agendaResponse(
        upcoming: [
          ApiFixtures.agendaEvent(),
          ApiFixtures.agendaEvent(
            id: 413,
            type: 'training',
            title: 'Training',
            startsAt: '2099-10-11T20:00:00+02:00',
          ),
        ],
        upcomingDuties: const [],
        birthdays: const [],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(B4EventRow), findsNWidgets(2));
    // Twee events op één dag: één kop.
    expect(find.byType(AgendaDayHeader), findsOneWidget);
    expect(find.byType(B4MatchField), findsOneWidget);
    // Segmenten in smalle hoofdletters.
    expect(find.text('AANKOMEND'), findsOneWidget);
    // Aftrap in het bordje, de ploegen op het veld.
    expect(find.text('AFTRAP'), findsOneWidget);
    expect(find.text(_local('2099-10-11T14:30:00+02:00')), findsOneWidget);
    expect(find.text('ARNHEMIA 2'), findsOneWidget);
    // Spelers plus gasten, en nog niet gereageerd: bij de wedstrijd en de
    // training "8 ERBIJ" in de opkomstbalk.
    expect(find.text('8 aanwezig'), findsNothing);
    expect(find.text('8 ERBIJ'), findsNWidgets(2));
    // Geen regel tekst meer: de opkomstbalk, en de knoppen in een geel vakje.
    expect(find.text('Jij moet nog reageren'), findsNothing);
    expect(find.byType(B4TurnoutBar), findsNWidgets(2));
    // De training: titel, en de tijd in de smalle regel eronder.
    expect(find.text('Training'), findsOneWidget);
    expect(find.text(_local('2099-10-11T20:00:00+02:00')), findsOneWidget);
    expect(
      _inRow(find.byKey(const ValueKey('b4-rsvp-present'))),
      findsNWidgets(2),
    );
  });

  testWidgets('training with large text: buttons below, title unbroken', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpSignedIn(
      tester,
      teams: [player],
      agenda: ApiFixtures.agendaResponse(
        upcoming: [
          ApiFixtures.agendaEvent(type: 'training', title: 'Training'),
        ],
        upcomingDuties: const [],
        birthdays: const [],
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final title = tester.getRect(_inRow(find.text('Training')));
    final yes = tester.getRect(
      _inRow(find.byKey(const ValueKey('b4-rsvp-present'))),
    );
    expect(yes.top, greaterThan(title.bottom));
    // One line, so the word is whole.
    expect(title.height, lessThan(60));
  });

  testWidgets('aanwezig tikken telt direct mee', (tester) async {
    final (_, backend) = await pumpSignedIn(
      tester,
      teams: [player],
      agenda: ApiFixtures.agendaResponse(
        upcomingDuties: const [],
        birthdays: const [],
      ),
      setup: (http) => http.on(
        _rsvpRoute,
        200,
        ApiFixtures.attendanceResponse(status: 'present', reason: null),
      ),
    );
    await tester.pumpAndSettle();
    // Only the tap counts here: the quiet refresh after it gets nothing.
    backend.http.on('GET /teams/3/agenda', 500);

    await tester.tap(_inRow(find.byKey(const ValueKey('b4-rsvp-present'))));
    await tester.pumpAndSettle();

    expect(find.text('9 ERBIJ'), findsOneWidget);
    expect(find.text('Jij moet nog reageren'), findsNothing);
    expect(find.text('4 OPEN'), findsOneWidget);
    expect(find.text('+ 1 staf'), findsOneWidget);
    // The screen reader hears the staff too, apart from the players.
    expect(
      find.bySemanticsLabel(RegExp(r'4 nog open, \+ 1 staf')),
      findsOneWidget,
    );

    // De presentator zegt kort iets: jij bent nummer 9, bij een wedstrijd.
    expect(find.byKey(const Key('presenter-note')), findsOneWidget);
    expect(find.text('Top, jij bent nummer 9.'), findsOneWidget);
    expect(find.text('Zo staat er straks een team.'), findsOneWidget);
    // Altijd Daan, ook buiten een demoteam: de toast van het stickervel.
    expect(find.byKey(const ValueKey('daan-toast-face')), findsOneWidget);

    // En gaat vanzelf weer weg.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('presenter-note')), findsNothing);
  });

  group('deadline en boete (fine_warning)', () {
    final line = find.byKey(const ValueKey('b4-fine-warning'));
    final now = DateTime(2099, 10, 7, 12);

    Widget row(Map<String, dynamic> json, {bool showRsvp = true}) => B4EventRow(
      event: AgendaEvent.fromJson(json),
      onTap: () {},
      onRsvp: (_) {},
      ownTeamName: 'Vogels 3',
      showRsvp: showRsvp,
      now: now,
    );

    testWidgets('weg zodra je antwoordt', (tester) async {
      final (_, backend) = await pumpSignedIn(
        tester,
        teams: [player],
        agenda: ApiFixtures.agendaResponse(
          upcomingDuties: const [],
          birthdays: const [],
        ),
        setup: (http) => http.on(
          _rsvpRoute,
          200,
          ApiFixtures.attendanceResponse(status: 'present', reason: null),
        ),
      );
      await tester.pumpAndSettle();
      // Only the tap counts here: the quiet refresh after it gets nothing.
      backend.http.on('GET /teams/3/agenda', 500);
      expect(line, findsOneWidget);

      await tester.tap(_inRow(find.byKey(const ValueKey('b4-rsvp-present'))));
      await tester.pumpAndSettle();
      expect(line, findsNothing);
    });

    testWidgets('niets als het geen geld kost of niet meer kan', (
      tester,
    ) async {
      final base = ApiFixtures.agendaEvent();
      for (final json in [
        // Also an older server, that does not send the field.
        {...base}..remove('fine_warning'),
        {...base, 'fine_warning': null},
        {...base, 'my_status': 'absent'},
        {...base, 'can_rsvp': false},
        {...base, 'cancelled_at': '2099-10-01T10:00:00+02:00'},
        {
          ...base,
          'fine_warning': {
            'deadline': now.subtract(const Duration(minutes: 1)).toString(),
            'amount_cents': 500,
          },
        },
      ]) {
        await _pumpRow(tester, row(json));
        expect(line, findsNothing);
      }
      await _pumpRow(tester, row(base, showRsvp: false));
      expect(line, findsNothing);
    });

    testWidgets('past op een klein scherm, ook met grote tekst', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(375, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final type in ['match', 'training']) {
        for (final scale in [1.0, 2.0]) {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await _pumpRow(
            tester,
            row({
              ...ApiFixtures.agendaEvent(type: type),
              // Without the "5 open" line: in the wide test font that one
              // already runs out of room by itself.
              'counts': <String, int>{},
            }),
          );
          expect(tester.takeException(), isNull);
          // The last one: the alarm icon is a RichText too.
          final text = tester.renderObject<RenderParagraph>(
            find.descendant(of: line, matching: find.byType(RichText)).last,
          );
          expect(text.didExceedMaxLines, isFalse);
        }
      }
    });

    testWidgets(
      'een etiket: perzik met inkrand, wekker en hoofdletters; VoiceOver '
      'hoort de hele zin',
      (tester) async {
        await _pumpRow(tester, row(ApiFixtures.agendaEvent()));
        // In the time zone of the device (CI runs in UTC).
        final time = _local('2099-10-09T14:30:00+02:00');
        expect(
          find.descendant(
            of: line,
            matching: find.text('UITERLIJK VR $time · €\u00a05 BOETE'),
          ),
          findsOneWidget,
        );
        final sticker = find.descendant(
          of: line,
          matching: find.byType(FineWarningSticker),
        );
        final box =
            tester
                    .widget<Container>(
                      find.descendant(
                        of: sticker,
                        matching: find.byType(Container),
                      ),
                    )
                    .decoration!
                as BoxDecoration;
        expect(box.color, AssistjeDesign.peach);
        expect(box.borderRadius, BorderRadius.circular(999));
        expect(
          box.border,
          Border.all(
            color: AssistjeDesign.ink,
            width: AssistjeDesign.stickerBorder,
          ),
        );
        expect(
          find.descendant(
            of: sticker,
            matching: find.byIcon(PhosphorIconsBold.alarm),
          ),
          findsOneWidget,
        );
        final text = tester.widget<Text>(
          find.descendant(of: sticker, matching: find.byType(Text)),
        );
        expect(text.style!.fontFamily, 'ArchivoNarrow');
        // Read along with the card (one button).
        expect(
          find.bySemanticsLabel(
            RegExp(
              RegExp.escape(
                'Reageer uiterlijk vrijdag $time, anders €\u00a05 boete',
              ),
            ),
          ),
          findsOneWidget,
        );
        // Left under the turnout sticker, not under the buttons.
        expect(
          tester.getTopLeft(sticker).dx,
          moreOrLessEquals(
            tester.getTopLeft(find.byType(B4TurnoutBar)).dx,
            epsilon: 1,
          ),
        );
        expect(
          tester.getTopLeft(sticker).dy,
          greaterThan(tester.getBottomLeft(find.byType(B4TurnoutBar)).dy),
        );
      },
    );

    group('wanneer (lokale tijd)', () {
      late AppLocalizations l10n;
      FineWarningCopy? copy(DateTime deadline, {int cents = 250}) =>
          fineWarningCopy(
            l10n,
            FineWarning(deadline: deadline, amountCents: cents),
            null,
            now,
          );

      setUp(() async {
        await initializeDateFormatting('nl');
        l10n = await AppLocalizations.delegate.load(const Locale('nl'));
      });

      test('dag en tijd, met datum als het verder weg is', () {
        expect(copy(DateTime(2099, 10, 9, 14, 30)), (
          text: 'Uiterlijk vr 14:30 · €\u00a02,50 boete',
          spoken: 'Reageer uiterlijk vrijdag 14:30, anders €\u00a02,50 boete',
        ));
        expect(copy(DateTime(2099, 10, 16, 14, 30)), (
          text: 'Uiterlijk vr 16 okt 14:30 · €\u00a02,50 boete',
          spoken:
              'Reageer uiterlijk vrijdag 16 oktober 14:30, anders '
              '€\u00a02,50 boete',
        ));
        // Just after midnight is not midnight: then the time.
        expect(
          copy(DateTime(2099, 10, 10, 0, 30))?.text,
          'Uiterlijk za 00:30 · €\u00a02,50 boete',
        );
      });

      test('om middernacht: de dag ervóór, zonder tijd', () {
        expect(copy(DateTime(2099, 10, 10), cents: 500), (
          text: 'Uiterlijk vr · €\u00a05 boete',
          spoken: 'Reageer uiterlijk vrijdag, anders €\u00a05 boete',
        ));
        // Further away: with the date of that day before.
        expect(copy(DateTime(2099, 10, 14), cents: 500), (
          text: 'Uiterlijk di 13 okt · €\u00a05 boete',
          spoken: 'Reageer uiterlijk dinsdag 13 oktober, anders €\u00a05 boete',
        ));
        // Over a month boundary, and from the server in UTC: local counts.
        expect(
          copy(DateTime(2099, 11).toUtc(), cents: 500)?.text,
          'Uiterlijk za 31 okt · €\u00a05 boete',
        );
      });
    });
  });

  group('is_home en opponent_logo', () {
    test('komen uit de agenda-API', () {
      final e = AgendaEvent.fromJson({
        ...ApiFixtures.agendaEvent(),
        'is_home': false,
        'opponent_logo': _logo,
        'carpool': {'drivers': 3, 'mine': true},
      });
      expect(e.isHome, isFalse);
      expect(e.opponentLogo, _logo);
      expect(e.carpool, const AgendaCarpool(drivers: 3, mine: true));
      expect(e.toJson()['is_home'], isFalse);
      expect(e.toJson()['carpool'], {'drivers': 3, 'mine': true});

      final plain = AgendaEvent.fromJson(ApiFixtures.agendaEvent());
      expect(plain.isHome, isNull);
      expect(plain.opponentLogo, isNull);
      expect(plain.carpool, isNull);
    });

    testWidgets('uit: eigen kant via is_home, logo van de thuisploeg', (
      tester,
    ) async {
      await pumpSignedIn(
        tester,
        teams: [player],
        agenda: ApiFixtures.agendaResponse(
          upcoming: [
            {
              ...ApiFixtures.agendaEvent(),
              // De bond schrijft de ploeg anders dan de app: is_home beslist.
              'home_team': 'Arnhemia 2',
              'away_team': 'Valleivogels 3',
              'is_home': false,
              'opponent_logo': _logo,
            },
          ],
          upcomingDuties: const [],
          birthdays: const [],
        ),
      );
      await tester.pumpAndSettle();

      final logo = find.byKey(const ValueKey('b4-opponent-logo'));
      expect(logo, findsOneWidget);
      expect(tester.widget<NetworkLogo>(logo).url, _logo);
      // Het logo staat links (thuis), het bordje in het midden.
      expect(
        tester.getCenter(logo).dx,
        lessThan(tester.getCenter(find.text('AFTRAP')).dx),
      );
    });

    testWidgets('thuis: tegenstanderlogo rechts, zonder logo initialen', (
      tester,
    ) async {
      await _pumpRow(
        tester,
        const Column(
          children: [
            B4MatchField(
              key: ValueKey('with-logo'),
              homeTeam: 'Vogels 3',
              awayTeam: 'Arnhemia 2',
              ownSide: 'home',
              kickoff: '14:30',
              opponentLogo: _logo,
            ),
            B4MatchField(
              key: ValueKey('without-logo'),
              homeTeam: 'Vogels 3',
              awayTeam: 'De Kwikstaarten 2',
              ownSide: 'home',
              kickoff: '14:30',
            ),
          ],
        ),
      );

      final logo = find.byKey(const ValueKey('b4-opponent-logo'));
      expect(logo, findsOneWidget);
      expect(
        tester.getCenter(logo).dx,
        greaterThan(
          tester.getCenter(find.byKey(const ValueKey('with-logo'))).dx,
        ),
      );
      expect(find.text('DK'), findsOneWidget);
    });
  });

  testWidgets('verzamelen en rijders in de regels, dienst en route eronder', (
    tester,
  ) async {
    String? routed;
    final event = AgendaEvent.fromJson({
      ...ApiFixtures.agendaEvent(),
      'carpool': {'drivers': 3, 'mine': false},
    });
    await _pumpRow(
      tester,
      B4EventRow(
        event: event,
        ownTeamName: 'Vogels 3',
        carpoolOn: true,
        dutyChips: const [
          DutyChip(
            key: 'duty-88',
            icon: 't-shirt',
            dutyType: 'laundry',
            label: 'Sam',
            mine: true,
            title: 'Wasdienst',
          ),
        ],
        onTap: () {},
        onRsvp: (_) {},
        onRoute: (venue) => routed = venue,
      ),
    );

    // Verzamelen en rijders staan in de regels onder het veld.
    expect(
      find.text('VERZAMELEN ${_local('2099-10-11T13:45:00+02:00')}'),
      findsOneWidget,
    );
    expect(find.text('3 rijden'), findsOneWidget);
    expect(_glyph(GlyphName.timer), findsNothing);
    expect(_glyph(GlyphName.car), findsNothing);
    // Dienst en route onder een stippellijn.
    final extras = find.byKey(const ValueKey('b4-match-extras'));
    expect(
      find.descendant(of: extras, matching: find.byType(B4InfoItem)),
      findsNWidgets(2),
    );
    expect(find.byKey(const ValueKey('sticker-divider')), findsOneWidget);
    expect(
      tester.getTopLeft(extras).dy,
      greaterThan(tester.getBottomLeft(find.byType(B4RsvpDots)).dy),
    );
    expect(find.text('Sam'), findsOneWidget);
    expect(_glyph(GlyphName.shirt), findsOneWidget);
    expect(
      tester
          .widget<B4InfoItem>(find.byKey(const ValueKey('b4-duty-duty-88')))
          .semanticLabel,
      'Wasdienst: Sam',
    );
    expect(_glyph(GlyphName.pin), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('b4-route')));
    expect(routed, 'Sportpark De Groene Velden');
    expect(
      b4MapsUrl('Sportpark De Groene Velden').toString(),
      'https://www.google.com/maps/search/?api=1'
      '&query=Sportpark+De+Groene+Velden',
    );
  });

  testWidgets('aanwezig speelt plof, streepjes en vinkje af', (tester) async {
    var status = AttendanceStatus.pending;
    await _pumpRow(
      tester,
      StatefulBuilder(
        builder: (context, setState) => B4RsvpDots(
          options: const [
            AttendanceStatus.present,
            AttendanceStatus.absent,
            AttendanceStatus.nonplay,
          ],
          selected: status,
          interactive: (_) => true,
          onPick: (o) => setState(() => status = o),
        ),
      ),
    );
    expect(find.byType(RsvpBurst), findsNothing);

    await tester.tap(find.byKey(const ValueKey('b4-rsvp-present')));
    await tester.pump();
    expect(find.byType(RsvpBurst), findsOneWidget);
    expect(
      tester.widget<RsvpCheckMark>(find.byType(RsvpCheckMark)).draw,
      isTrue,
    );
    await tester.pumpAndSettle();

    // Afwezig: alleen de plof, geen streepjes.
    await tester.tap(find.byKey(const ValueKey('b4-rsvp-absent')));
    await tester.pump();
    expect(find.byType(RsvpBurst), findsNothing);
    expect(find.byType(RsvpPop), findsNWidgets(3));
    await tester.pumpAndSettle();
  });

  testWidgets('dienst en jarige in het ritme van een rij', (tester) async {
    await pumpSignedIn(
      tester,
      teams: [player],
      agenda: ApiFixtures.agendaResponse(
        upcoming: const [],
        upcomingDuties: [
          {
            ...ApiFixtures.agendaDuty(
              eventId: null,
              matchBound: false,
              groupName: null,
            ),
            'starts_at': '16:00',
            'ends_at': '18:00',
          },
        ],
        birthdays: [
          {...ApiFixtures.agendaBirthday(), 'is_today': true},
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DutyCard), findsNothing);
    expect(find.byType(B4DutyRow), findsOneWidget);
    expect(find.byType(B4BirthdayRow), findsOneWidget);
    // Twee dagen, twee koppen.
    expect(find.byType(AgendaDayHeader), findsNWidgets(2));

    // Dienst: de tekening, de dienst, wanneer en wie in smalle letters,
    // het gele, scheve "Jij"-label.
    expect(find.text('Wasdienst'), findsOneWidget);
    expect(find.text('16:00–18:00 · SAM'), findsOneWidget);
    expect(find.byType(YouTag), findsOneWidget);
    expect(find.text('JIJ'), findsOneWidget);
    expect(_glyph(GlyphName.shirt), findsOneWidget);

    // Jarige: taartje, naam en leeftijd, snippers op de dag zelf.
    expect(find.text('Joris'), findsOneWidget);
    expect(find.text('WORDT VANDAAG 24'), findsOneWidget);
    expect(_glyph(GlyphName.cake), findsOneWidget);
    expect(find.byType(B4ConfettiDrift), findsOneWidget);
  });

  test('diensticonen: getekend, met oude sleutels en een klembord', () {
    expect(dutyGlyphFor('TShirt'), GlyphName.shirt);
    expect(dutyGlyphFor('t-shirt'), GlyphName.shirt);
    expect(dutyGlyphFor('BeerStein'), GlyphName.beer);
    expect(dutyGlyphFor('Fries'), GlyphName.fries);
    expect(dutyGlyphFor('🍺'), GlyphName.fries);
    expect(dutyGlyphFor(null, 'canteen'), GlyphName.beer);
    expect(dutyGlyphFor(null, 'wash'), GlyphName.shirt);
    expect(dutyGlyphFor('Onbekend'), GlyphName.clipboard);
    expect(dutyGlyphFor(null), GlyphName.clipboard);
  });

  group('bord Agenda (licht)', () {
    final training = AgendaEvent.fromJson(
      ApiFixtures.agendaEvent(
        id: 413,
        type: 'training',
        title: 'Training',
        startsAt: '2099-10-11T20:00:00+02:00',
      ),
    );
    final duty = AgendaDuty.fromJson({
      ...ApiFixtures.agendaDuty(
        eventId: null,
        matchBound: false,
        groupName: null,
        title: 'Kantinedienst',
      ),
      'starts_at': '11:00',
      'ends_at': '13:00',
    });
    final birthday = AgendaBirthday.fromJson(ApiFixtures.agendaBirthday());
    const options = [
      AttendanceStatus.present,
      AttendanceStatus.absent,
      AttendanceStatus.nonplay,
    ];

    Finder dotOf(AttendanceStatus status) => find.descendant(
      of: find.byKey(ValueKey('b4-rsvp-${status.name}')),
      matching: find.byType(AnimatedContainer),
    );
    BoxDecoration dotDecoration(WidgetTester tester, AttendanceStatus s) =>
        tester.widget<AnimatedContainer>(dotOf(s)).decoration! as BoxDecoration;
    AppCard cardAround(WidgetTester tester, Finder child) =>
        tester.widget<AppCard>(
          find.ancestor(of: child, matching: find.byType(AppCard)),
        );

    testWidgets(
      'training: witte sticker met lila rondje, titel, tijd, groene chip',
      (tester) async {
        await _pumpRow(
          tester,
          B4EventRow(
            event: training,
            ownTeamName: 'Vogels 3',
            onTap: () {},
            onRsvp: (_) {},
          ),
        );

        final sticker = tester.widget<AnimatedContainer>(
          find.byKey(const ValueKey('b4-event-sticker')),
        );
        final deco = sticker.decoration! as BoxDecoration;
        expect(deco.color, Colors.white);
        expect(deco.borderRadius, BorderRadius.circular(18));
        // Een gewone kaart: inkrand, geen schaduw (die is voor knoppen).
        expect(deco.boxShadow, isNull);
        final border =
            (sticker.foregroundDecoration! as BoxDecoration).border! as Border;
        expect(border.top.color, AssistjeDesign.ink);
        expect(border.top.width, AssistjeDesign.stickerBorder);

        // Links de tekening, geen tijdkolom meer.
        expect(tester.widget<Glyph>(_glyph(GlyphName.timer)).size, 26);
        final mark =
            tester
                    .widget<Container>(
                      find.byKey(const ValueKey('b4-training-mark')),
                    )
                    .decoration!
                as BoxDecoration;
        expect(mark.color, AssistjeDesign.lilac);
        expect((mark.border! as Border).top.color, AssistjeDesign.ink);
        expect(find.text('TRAINING'), findsNothing);

        // Titel Archivo Black 17, daaronder de tijd in smalle letters.
        final title = tester.widget<Text>(find.text('Training')).style!;
        expect(title.fontFamily, 'ArchivoBlack');
        expect(title.fontSize, 17);
        final time = tester
            .widget<Text>(find.text(_local('2099-10-11T20:00:00+02:00')))
            .style!;
        expect(time.fontFamily, 'ArchivoNarrow');
        expect(time.fontSize, 13);

        // De opkomst: één sticker met inkrand, links veldgroen "8 ERBIJ",
        // rechts "5 OPEN", met de stand onderin. VoiceOver leest "8 aanwezig",
        // niet "8 ERBIJ".
        expectTurnout(tester, erbij: '8 ERBIJ', open: '5 OPEN');
        final handle = tester.ensureSemantics();
        // Het label valt samen met dat van de rij (één knop).
        expect(find.bySemanticsLabel(RegExp('8 aanwezig')), findsOneWidget);
        expect(find.bySemanticsLabel(RegExp('8 ERBIJ')), findsNothing);
        handle.dispose();

        // Wat de app meer weet blijft: wie er nog moet reageren.
        expect(find.text('5 OPEN'), findsOneWidget);
        expect(find.text('+ 1 staf'), findsOneWidget);

        // Onder de tijd, links uitgelijnd met de titel.
        final turnout = find.byKey(const ValueKey('b4-there'));
        expect(
          tester.getTopLeft(turnout).dy,
          greaterThan(
            tester
                .getBottomLeft(find.text(_local('2099-10-11T20:00:00+02:00')))
                .dy,
          ),
        );

        // De hele rij tikt nog door.
        expect(find.byType(B4RsvpDots), findsOneWidget);
      },
    );

    testWidgets('activiteit: witte sticker met eigen titel', (tester) async {
      await _pumpRow(
        tester,
        B4EventRow(
          event: AgendaEvent.fromJson(
            ApiFixtures.agendaEvent(
              id: 414,
              type: 'activity',
              title: 'Teamuitje',
            ),
          ),
          ownTeamName: 'Vogels 3',
          onTap: () {},
          onRsvp: (_) {},
        ),
      );
      final deco =
          tester
                  .widget<AnimatedContainer>(
                    find.byKey(const ValueKey('b4-event-sticker')),
                  )
                  .decoration!
              as BoxDecoration;
      expect(deco.color, Colors.white);
      expect(_glyph(GlyphName.party), findsOneWidget);
      expect(find.text('Teamuitje'), findsOneWidget);
    });

    testWidgets('rondjes: gekozen in de soortkleur en plat, de rest wit '
        'met een zachte rand; geen schaduw; tikvlak 44; geen rood', (
      tester,
    ) async {
      var status = AttendanceStatus.present;
      await _pumpRow(
        tester,
        StatefulBuilder(
          builder: (context, setState) => B4RsvpDots(
            options: options,
            selected: status,
            interactive: (_) => true,
            onPick: (o) => setState(() => status = o),
          ),
        ),
      );

      void expectChosen(AttendanceStatus chosen, Color color) {
        for (final o in options) {
          final d = dotDecoration(tester, o);
          final border = d.border! as Border;
          expect(border.top.width, AssistjeDesign.stickerBorder);
          if (o == chosen) {
            expect(d.color, color);
            expect(border.top.color, AssistjeDesign.ink);
            // Gekozen is plat.
            expect(d.boxShadow ?? const <BoxShadow>[], isEmpty);
          } else {
            // Ongekozen rustig: wit met een zachte rand.
            expect(d.color, Colors.white);
            expect(
              border.top.color,
              const AssistjeDesign(dark: false).softEdge,
            );
            expect(d.boxShadow ?? const <BoxShadow>[], isEmpty);
          }
        }
        // Alle iconen in inkt, ook het kruisje.
        for (final icon in tester.widgetList<Icon>(
          find.descendant(
            of: find.byType(B4RsvpDots),
            matching: find.byType(Icon),
          ),
        )) {
          expect(icon.color, AssistjeDesign.ink);
        }
      }

      expectChosen(AttendanceStatus.present, AssistjeDesign.grass);

      // Rondje 40, tikvlak 44, 5 ertussen.
      for (final o in options) {
        expect(tester.getSize(dotOf(o)), const Size(40, 40));
        final hit = tester.getSize(find.byKey(ValueKey('b4-rsvp-${o.name}')));
        expect(hit.width, greaterThanOrEqualTo(44));
        expect(hit.height, greaterThanOrEqualTo(44));
      }
      expect(
        tester.getRect(dotOf(AttendanceStatus.absent)).left -
            tester.getRect(dotOf(AttendanceStatus.present)).right,
        5,
      );

      await tester.tap(find.byKey(const ValueKey('b4-rsvp-absent')));
      await tester.pumpAndSettle();
      expectChosen(AttendanceStatus.absent, AssistjeDesign.chosenAbsent);

      await tester.tap(find.byKey(const ValueKey('b4-rsvp-nonplay')));
      await tester.pumpAndSettle();
      expectChosen(AttendanceStatus.nonplay, AssistjeDesign.ice);
    });

    testWidgets('dienst perzik met YouTag, jarige zon; alleen informatie '
        'dus zonder schaduw', (tester) async {
      await _pumpRow(
        tester,
        Column(
          children: [
            B4DutyRow(duty: duty),
            const SizedBox(height: 12),
            B4BirthdayRow(birthday: birthday),
          ],
        ),
      );

      final dutyCard = cardAround(tester, find.text('Kantinedienst'));
      expect(dutyCard.tint, AssistjeDesign.peach);
      final dutyTitle = tester.widget<Text>(find.text('Kantinedienst')).style!;
      expect(dutyTitle.fontFamily, 'ArchivoBlack');
      expect(dutyTitle.fontSize, 16);
      final line = tester.widget<Text>(find.text('11:00–13:00 · SAM')).style!;
      expect(line.fontFamily, 'ArchivoNarrow');
      expect(line.fontSize, 13);
      expect(tester.widget<YouTag>(find.byType(YouTag)).tilt, 3);
      expect(find.byType(DutyIcon), findsOneWidget);

      final birthdayCard = cardAround(tester, find.text('Joris'));
      expect(birthdayCard.tint, AssistjeDesign.sun);
      expect(
        tester.widget<Text>(find.text('Joris')).style!.fontFamily,
        'ArchivoBlack',
      );
      expect(find.text('WORDT 24'), findsOneWidget);
      expect(tester.widget<Glyph>(_glyph(GlyphName.cake)).size, 34);
    });

    testWidgets('Mijn taken: perzik sticker met schaduw, zonder datum', (
      tester,
    ) async {
      var tapped = false;
      await _pumpRow(tester, DutyCard(duty: duty, onTap: () => tapped = true));
      final card = cardAround(tester, find.text('Kantinedienst'));
      expect(card.tint, AssistjeDesign.peach);
      expect(find.byType(DateTile), findsNothing);
      await tester.tap(find.text('Kantinedienst'));
      expect(tapped, isTrue);
    });
  });
  group('bord Agenda wedstrijdkaart (licht)', () {
    AgendaEvent match(Map<String, dynamic> extra, {bool isLive = false}) =>
        AgendaEvent.fromJson({
          ...ApiFixtures.agendaEvent(isLive: isLive),
          ...extra,
        });
    // Het bord: "Competitie · uit" bij Rietvink 2, en jij rijdt.
    final away = match({
      'home_team': 'Rietvink 2',
      'away_team': 'Vogels 3',
      'is_home': false,
      'competition': 'league',
      'carpool': {'drivers': 3, 'mine': true},
    });

    Widget row(
      AgendaEvent e, {
      VoidCallback? onTap,
      ValueChanged<AttendanceStatus>? onRsvp,
      bool past = false,
      bool carpoolOn = true,
    }) => B4EventRow(
      event: e,
      ownTeamName: 'Vogels 3',
      carpoolOn: carpoolOn,
      showRsvp: !past,
      onTap: onTap ?? () {},
      onRsvp: onRsvp ?? (_) {},
    );

    BoxDecoration decorationOf(WidgetTester tester, Finder finder) =>
        tester.widget<Container>(finder).decoration! as BoxDecoration;
    Finder dotOf(AttendanceStatus status) => find.descendant(
      of: find.byKey(ValueKey('b4-rsvp-${status.name}')),
      matching: find.byType(AnimatedContainer),
    );
    const label = ValueKey('b4-field-label');

    testWidgets('veld: klein wit label met inkrand linksboven, rand '
        'onderaan 1,5, schuine aftrap', (tester) async {
      await _pumpRow(tester, row(away));

      final tag = find.byKey(label);
      expect(
        find.descendant(of: tag, matching: find.text('COMPETITIE · UIT')),
        findsOneWidget,
      );
      final deco = decorationOf(tester, tag);
      expect(deco.color, Colors.white);
      expect(deco.borderRadius, BorderRadius.circular(999));
      final border = deco.border! as Border;
      expect(border.top.color, AssistjeDesign.ink);
      expect(border.top.width, AssistjeDesign.stickerBorder);
      final tagStyle = tester
          .widget<Text>(find.text('COMPETITIE · UIT'))
          .style!;
      expect(tagStyle.fontFamily, 'ArchivoNarrow');
      expect(tagStyle.fontSize, 9.5);
      // Los linksboven op het veld.
      final field = find.byKey(const ValueKey('b4-match-field'));
      expect(
        tester.getTopLeft(tag) - tester.getTopLeft(field),
        const Offset(10, 9),
      );
      // Het label staat vrij boven de rondjes.
      expect(
        tester.getBottomLeft(tag).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const ValueKey('b4-own-mark'))).dy,
        ),
      );

      final fieldDeco = decorationOf(tester, field);
      expect(fieldDeco.color, AssistjeDesign.of(tester.element(field)).pitch);
      final edge = fieldDeco.border! as Border;
      expect(edge.top, BorderSide.none);
      expect(edge.bottom.color, AssistjeDesign.ink);
      expect(edge.bottom.width, AssistjeDesign.stickerBorder);

      // "AFTRAP" cond 11 boven de schuine tijdtegel.
      final kickoff = tester.widget<Text>(find.text('AFTRAP')).style!;
      expect(kickoff.fontFamily, 'ArchivoNarrow');
      expect(kickoff.fontSize, 11);
      expect(
        tester
            .widget<TiltedTile>(find.byKey(const ValueKey('b4-kickoff')))
            .angle,
        -2,
      );

      // Label uit wat de app weet: beker thuis, alleen thuis, of niets.
      await _pumpRow(
        tester,
        row(match({'competition': 'cup', 'is_home': true})),
      );
      expect(find.text('BEKER · THUIS'), findsOneWidget);
      await _pumpRow(tester, row(match({})));
      expect(find.text('THUIS'), findsOneWidget);
      await _pumpRow(
        tester,
        row(match({'home_team': 'Arnhemia 2', 'away_team': 'Rietvink 2'})),
      );
      expect(find.byKey(label), findsNothing);
    });

    testWidgets('rondjes en bordje op de middellijn van het veld, ook met '
        'een uitslag en een regel eronder', (tester) async {
      Future<void> expectCentered() async {
        final field = find.byKey(const ValueKey('b4-match-field'));
        // De inkrand onderaan (1,5) hoort niet bij het vlak.
        final middle =
            tester.getTopLeft(field).dy +
            (tester.getSize(field).height - AssistjeDesign.stickerBorder) / 2;
        for (final key in ['b4-own-mark', 'b4-opponent-mark']) {
          expect(
            tester.getCenter(find.byKey(ValueKey(key))).dy,
            moreOrLessEquals(middle, epsilon: 0.5),
            reason: key,
          );
        }
        final board =
            find.byKey(const ValueKey('b4-kickoff')).evaluate().isEmpty
            ? find.byKey(const ValueKey('b4-score-home'))
            : find.byKey(const ValueKey('b4-kickoff'));
        expect(
          tester.getCenter(board).dy,
          moreOrLessEquals(middle, epsilon: 1.5),
        );
      }

      await _pumpRow(tester, row(away));
      await expectCentered();

      await _pumpRow(
        tester,
        const B4MatchField(
          homeTeam: 'Vogels 3',
          awayTeam: 'Arnhemia 2',
          ownSide: 'home',
          kickoff: '14:30',
          score: (2, 1),
          above: 'Eindstand',
          below: 'Na verlenging',
        ),
      );
      await expectCentered();
      // Het woord boven en de regel onder het bordje staan er los omheen.
      final score = tester.getRect(find.byKey(const ValueKey('b4-score-home')));
      expect(
        tester.getBottomLeft(find.text('EINDSTAND')).dy,
        lessThan(score.top),
      );
      expect(
        tester.getTopLeft(find.text('NA VERLENGING')).dy,
        greaterThan(score.bottom),
      );
    });

    testWidgets('het woord boven de tijd komt uit het sportprofiel', (
      tester,
    ) async {
      await _pumpRow(
        tester,
        const B4MatchField(
          homeTeam: 'Vogels 3',
          awayTeam: 'Arnhemia 2',
          ownSide: 'home',
          kickoff: '14:30',
          kickoffWord: 'Aanvang',
        ),
      );
      expect(find.text('AANVANG'), findsOneWidget);
      expect(find.text('AFTRAP'), findsNothing);
    });

    testWidgets('ploegen: rondjes 46 met inkrand 1,5, wij in de clubkleur, '
        'namen cond 12 in een kolom van 108', (tester) async {
      await _pumpRow(tester, row(away));

      final own = find.byKey(const ValueKey('b4-own-mark'));
      final other = find.byKey(const ValueKey('b4-opponent-mark'));
      for (final mark in [own, other]) {
        expect(tester.getSize(mark), const Size(46, 46));
        final ring =
            (tester.widget<Container>(mark).foregroundDecoration!
                        as BoxDecoration)
                    .border!
                as Border;
        expect(ring.top.color, AssistjeDesign.ink);
        expect(ring.top.width, AssistjeDesign.stickerBorder);
        expect(
          find.ancestor(
            of: mark,
            matching: find.byWidgetPredicate(
              (w) => w is SizedBox && w.width == 108,
            ),
          ),
          findsOneWidget,
        );
      }
      final t = AssistjeTokens.of(tester.element(own));
      expect(decorationOf(tester, own).color, t.primary);
      expect(decorationOf(tester, other).color, Colors.white);
      // Uit: de thuisploeg links, wij rechts.
      expect(tester.getCenter(own).dx, greaterThan(tester.getCenter(other).dx));

      // Initialen in Archivo Black 13: wij wit op de clubkleur.
      final ownInitials = tester
          .widget<Text>(find.descendant(of: own, matching: find.text('VO')))
          .style!;
      expect(ownInitials.fontFamily, 'ArchivoBlack');
      expect(ownInitials.fontSize, 13);
      expect(ownInitials.color, t.primaryContrast);
      expect(
        tester
            .widget<Text>(find.descendant(of: other, matching: find.text('RI')))
            .style!
            .color,
        AssistjeDesign.ink,
      );

      // Namen cond 12 in hoofdletters, gecentreerd, op één regel.
      final name = tester.widget<Text>(find.text('VOGELS 3'));
      expect(name.style!.fontFamily, 'ArchivoNarrow');
      expect(name.style!.fontSize, 12);
      expect(name.textAlign, TextAlign.center);
      expect(name.maxLines, 1);
      expect(find.text('Rietvink 2'), findsNothing);
      // "RIETVINK 2" is in het testfont (elk teken 1 em) breder dan de
      // kolom van 108, dus krimpt de naam tot hij past.
      final long = find.text('RIETVINK 2');
      expect(tester.widget<Text>(long).style!.fontSize, lessThan(12));
      expect(tester.getSize(long).width, lessThanOrEqualTo(108));

      // Met logo's: het logo in een wit rondje, de rand eroverheen.
      await _pumpRow(
        tester,
        const B4MatchField(
          homeTeam: 'Vogels 3',
          awayTeam: 'Arnhemia 2',
          ownSide: 'home',
          kickoff: '14:30',
          ownLogoUrl: _logo,
          opponentLogo: _logo,
        ),
      );
      expect(find.byType(NetworkLogo), findsNWidgets(2));
      expect(
        decorationOf(tester, find.byKey(const ValueKey('b4-own-mark'))).color,
        Colors.white,
      );
    });

    testWidgets('onder het veld: verzamelen met groene chip, meerijden, '
        'rondjes 10 uit elkaar', (tester) async {
      await _pumpRow(tester, row(away));

      final meet = 'VERZAMELEN ${_local('2099-10-11T13:45:00+02:00')}';
      final meetStyle = tester.widget<Text>(find.text(meet)).style!;
      expect(meetStyle.fontFamily, 'ArchivoNarrow');
      expect(meetStyle.fontSize, 13);
      expect(meetStyle.letterSpacing, closeTo(13 * 0.03, 0.001));
      // De opkomst direct eronder, links gelijk met het verzamelen.
      expectTurnout(tester, erbij: '8 ERBIJ', open: '5 OPEN');
      final chip = find.byKey(const ValueKey('b4-there'));
      expect(
        tester.getTopLeft(chip).dy,
        greaterThan(tester.getBottomLeft(find.text(meet)).dy),
      );
      expect(
        tester.getTopLeft(chip).dx,
        closeTo(tester.getTopLeft(find.text(meet)).dx, 2),
      );
      // `padding-left: 14px`.
      final card = find.byKey(const ValueKey('b4-match-sticker'));
      expect(
        tester.getTopLeft(find.text(meet)).dx - tester.getTopLeft(card).dx,
        14,
      );

      // Meerijden uit `carpool`, Figtree 13 in `muted`, onder de regel.
      final carpool = find.byKey(const ValueKey('b4-carpool'));
      final carpoolText = tester.widget<Text>(carpool);
      expect(carpoolText.data, 'Jij en 2 anderen rijden');
      expect(carpoolText.style!.fontSize, 13);
      expect(carpoolText.style!.fontFamily, isNot('ArchivoNarrow'));
      expect(
        carpoolText.style!.color,
        AssistjeTokens.of(tester.element(carpool)).muted,
      );
      expect(
        tester.getTopLeft(carpool).dy,
        greaterThan(tester.getBottomLeft(chip).dy),
      );

      // Rondjes van 40, 10 uit elkaar; 12 van de rechterrand.
      final present = tester.getRect(dotOf(AttendanceStatus.present));
      final absent = tester.getRect(dotOf(AttendanceStatus.absent));
      final nonplay = tester.getRect(dotOf(AttendanceStatus.nonplay));
      expect(present.size, const Size(40, 40));
      expect(absent.left - present.right, 10);
      expect(nonplay.left - absent.right, 10);
      expect(tester.getRect(card).right - nonplay.right, 12);
      for (final o in AttendanceStatus.values.where(
        (s) => s != AttendanceStatus.pending,
      )) {
        final hit = tester.getSize(find.byKey(ValueKey('b4-rsvp-${o.name}')));
        expect(hit.width, greaterThanOrEqualTo(44));
        expect(hit.height, greaterThanOrEqualTo(44));
      }

      // De andere meerijregels; zonder rijders of met de functie uit niets.
      Future<String?> carpoolFor(
        Map<String, dynamic>? value, {
        bool on = true,
      }) async {
        await _pumpRow(tester, row(match({'carpool': value}), carpoolOn: on));
        final f = find.byKey(const ValueKey('b4-carpool'));
        return f.evaluate().isEmpty ? null : tester.widget<Text>(f).data;
      }

      expect(await carpoolFor({'drivers': 1, 'mine': true}), 'Jij rijdt');
      expect(
        await carpoolFor({'drivers': 2, 'mine': true}),
        'Jij en 1 ander rijden',
      );
      expect(await carpoolFor({'drivers': 1, 'mine': false}), '1 rijdt');
      expect(await carpoolFor({'drivers': 0, 'mine': false}), isNull);
      expect(await carpoolFor(null), isNull);
      expect(
        await carpoolFor({'drivers': 3, 'mine': false}, on: false),
        isNull,
      );
    });

    testWidgets('uitslag als stickertegels die samen 2° scheef staan', (
      tester,
    ) async {
      await _pumpRow(
        tester,
        row(match({'home_score': 2, 'away_score': 1}), past: true),
      );

      expect(find.byKey(const ValueKey('b4-kickoff')), findsNothing);
      expect(find.text('EINDSTAND'), findsOneWidget);
      for (final (key, score) in [
        ('b4-score-home', '2'),
        ('b4-score-away', '1'),
      ]) {
        final finder = find.byKey(ValueKey(key));
        final tile = tester.widget<TiltedTile>(finder);
        expect(tile.text, score);
        expect(tile.angle, 0);
        expect(tile.minWidth, 40);
        expect(tile.minHeight, 40);
        final deco = decorationOf(
          tester,
          find.descendant(of: finder, matching: find.byType(Container)),
        );
        expect(
          (deco.border! as Border).top.width,
          AssistjeDesign.stickerBorder,
        );
        expect(deco.boxShadow, const [
          BoxShadow(color: AssistjeDesign.ink, offset: Offset(0, 2)),
        ]);
        expect(
          tester.widget<Text>(find.text(score)).style!.fontFamily,
          'ArchivoBlack',
        );
      }
      final tilt = math.sin(-2 * math.pi / 180);
      expect(
        find.ancestor(
          of: find.byKey(const ValueKey('b4-score-home')),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Transform && (w.transform.entry(1, 0) - tilt).abs() < 1e-6,
          ),
        ),
        findsOneWidget,
      );
      // In Verleden geen rondjes.
      expect(find.byType(B4RsvpDots), findsNothing);
    });

    testWidgets('live: "Volg live" met stickerrand 1,5 en knopschaduw', (
      tester,
    ) async {
      var taps = 0;
      await _pumpRow(tester, row(match({}, isLive: true), onTap: () => taps++));

      expect(find.byType(B4RsvpDots), findsNothing);
      expect(find.byKey(const ValueKey('b4-score-home')), findsOneWidget);
      final button = find.ancestor(
        of: find.text('Volg live'),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).borderRadius ==
                  BorderRadius.circular(AssistjeDesign.buttonRadius),
        ),
      );
      expect(button, findsOneWidget);
      final deco = decorationOf(tester, button);
      final border = deco.border! as Border;
      expect(border.top.color, AssistjeDesign.ink);
      expect(border.top.width, AssistjeDesign.stickerBorder);
      expect(deco.boxShadow, const [
        BoxShadow(color: AssistjeDesign.ink, offset: Offset(0, 2)),
      ]);
      // 36 hoog; bij grote tekst groeit hij mee (het testfont is breed).
      expect(tester.widget<Container>(button).constraints!.minHeight, 36);

      await tester.tap(find.text('Volg live'));
      expect(taps, 1);
    });

    testWidgets('iedereen reageerde: "compleet", niet "0 open"', (
      tester,
    ) async {
      await _pumpRow(
        tester,
        row(
          match({
            'player_counts': {
              'present': 0,
              'absent': 14,
              'nonplay': 0,
              'pending': 0,
            },
          }),
        ),
      );
      expect(find.text('COMPLEET'), findsOneWidget);
      expect(find.text('0 OPEN'), findsNothing);
    });

    testWidgets('witte sticker; tikken gaat naar de wedstrijd, RSVP werkt '
        'en de chip wipt', (tester) async {
      var taps = 0;
      AttendanceStatus? picked;
      await _pumpRow(
        tester,
        row(away, onTap: () => taps++, onRsvp: (s) => picked = s),
      );

      final card = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('b4-match-sticker')),
      );
      final deco = card.decoration! as BoxDecoration;
      expect(deco.color, Colors.white);
      expect(deco.borderRadius, BorderRadius.circular(18));
      expect(deco.boxShadow, const [
        BoxShadow(color: AssistjeDesign.ink, offset: Offset(0, 3)),
      ]);
      final border =
          (card.foregroundDecoration! as BoxDecoration).border! as Border;
      expect(border.top.width, AssistjeDesign.stickerBorder);

      await tester.tap(find.text('RIETVINK 2'));
      expect(taps, 1);

      await tester.tap(find.byKey(const ValueKey('b4-rsvp-present')));
      await tester.pump();
      expect(picked, AttendanceStatus.present);
      expect(find.byKey(const ValueKey('b4-there-bump-1')), findsOneWidget);
      await tester.pumpAndSettle();
      expect(taps, 1);
      // Het oplichtende "N aanwezig" is alleen nog donker.
      expect(
        find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('b4-bump-'),
        ),
        findsNothing,
      );
    });
  });
}
