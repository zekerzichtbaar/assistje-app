import 'dart:math' as math;

import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/widgets/app_card.dart';
import 'package:assistje/core/widgets/date_tile.dart';
import 'package:assistje/core/widgets/glyph.dart';
import 'package:assistje/core/widgets/network_logo.dart';
import 'package:assistje/core/widgets/sticker_progress_bar.dart';
import 'package:assistje/core/widgets/sticker_tag.dart';
import 'package:assistje/core/widgets/tilted_tile.dart';
import 'package:assistje/features/agenda/application/agenda_items.dart';
import 'package:assistje/features/agenda/data/models/agenda_models.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_b4.dart';
import 'package:assistje/features/agenda/presentation/widgets/duty_card.dart';
import 'package:assistje/features/agenda/presentation/widgets/duty_icons.dart';
import 'package:assistje/features/agenda/presentation/widgets/rsvp_fx.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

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
    // training het groene labeltje "8 ER".
    expect(find.text('8 aanwezig'), findsNothing);
    expect(find.text('8 ER'), findsNWidgets(2));
    // Geen regel tekst meer: het balkje, en de knoppen in een geel vakje.
    expect(find.text('Jij moet nog reageren'), findsNothing);
    expect(find.byType(B4RespondedLine), findsNWidgets(2));
    // De training: titel, en de tijd in de smalle regel eronder.
    expect(find.text('Training'), findsOneWidget);
    expect(
      find.text('${_local('2099-10-11T20:00:00+02:00')} ·'),
      findsOneWidget,
    );
    expect(
      _inRow(find.byKey(const ValueKey('b4-rsvp-present'))),
      findsNWidgets(2),
    );
  });

  testWidgets('aanwezig tikken telt direct mee', (tester) async {
    await pumpSignedIn(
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

    await tester.tap(_inRow(find.byKey(const ValueKey('b4-rsvp-present'))));
    await tester.pumpAndSettle();

    expect(find.text('9 ER'), findsOneWidget);
    expect(find.text('Jij moet nog reageren'), findsNothing);
    expect(find.text('4 open'), findsOneWidget);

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
      find.text('VERZAMELEN ${_local('2099-10-11T13:45:00+02:00')} ·'),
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
        expect(deco.boxShadow, const [
          BoxShadow(color: AssistjeDesign.ink, offset: Offset(4, 4)),
        ]);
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
            .widget<Text>(find.text('${_local('2099-10-11T20:00:00+02:00')} ·'))
            .style!;
        expect(time.fontFamily, 'ArchivoNarrow');
        expect(time.fontSize, 13);

        // De chip: veldgroen, inkrand 1,5, ronding 6; VoiceOver leest
        // "8 aanwezig", niet "8 ER".
        final chip = find.byKey(const ValueKey('b4-there'));
        expect(
          find.descendant(of: chip, matching: find.text('8 ER')),
          findsOneWidget,
        );
        final chipDeco =
            tester
                    .widget<Container>(
                      find.descendant(
                        of: chip,
                        matching: find.byType(Container),
                      ),
                    )
                    .decoration!
                as BoxDecoration;
        expect(chipDeco.color, AssistjeDesign.grass);
        expect(chipDeco.borderRadius, BorderRadius.circular(6));
        expect((chipDeco.border! as Border).top.width, 1.5);
        final handle = tester.ensureSemantics();
        // Het label valt samen met dat van de rij (één knop).
        expect(find.bySemanticsLabel(RegExp('8 aanwezig')), findsOneWidget);
        expect(find.bySemanticsLabel(RegExp('8 ER')), findsNothing);
        handle.dispose();

        // Wat de app meer weet blijft: het balkje met "5 open", in de
        // soortkleuren (afwezig roze, nooit rood).
        expect(find.text('5 open'), findsOneWidget);
        expect(
          tester
              .widget<StickerBar>(find.byType(StickerBar))
              .parts
              .map((p) => p.$2),
          [
            AssistjeDesign.grass,
            AssistjeDesign.chosenAbsent,
            AssistjeDesign.ice,
          ],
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

    testWidgets('rondjes: gekozen in de soortkleur met schaduw 2, de rest '
        'wit zonder; tikvlak 44; geen rood', (tester) async {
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

      const dotShadow = [
        BoxShadow(color: AssistjeDesign.ink, offset: Offset(2, 2)),
      ];
      void expectChosen(AttendanceStatus chosen, Color color) {
        for (final o in options) {
          final d = dotDecoration(tester, o);
          final border = d.border! as Border;
          expect(border.top.color, AssistjeDesign.ink);
          expect(border.top.width, AssistjeDesign.stickerBorder);
          if (o == chosen) {
            expect(d.color, color);
            expect(d.boxShadow, dotShadow);
          } else {
            expect(d.color, Colors.white);
            expect(d.boxShadow, isEmpty);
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
      expect(dutyCard.lifted, isFalse);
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
      expect(birthdayCard.lifted, isFalse);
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
      expect(card.lifted, isTrue);
      expect(find.byType(DateTile), findsNothing);
      await tester.tap(find.text('Kantinedienst'));
      expect(tapped, isTrue);
    });

    testWidgets('donker houdt de oude vorm', (tester) async {
      var status = AttendanceStatus.present;
      await _pumpRow(
        tester,
        Column(
          children: [
            B4EventRow(
              event: training,
              ownTeamName: 'Vogels 3',
              onTap: () {},
              onRsvp: (_) {},
            ),
            B4DutyRow(duty: duty),
            DutyCard(duty: duty),
            B4BirthdayRow(birthday: birthday),
            StatefulBuilder(
              builder: (context, setState) => B4RsvpDots(
                key: const ValueKey('dark-dots'),
                options: options,
                selected: status,
                interactive: (_) => true,
                onPick: (o) => setState(() => status = o),
              ),
            ),
          ],
        ),
        dark: true,
      );

      // Training: tijd en soort links, geen sticker of chip.
      expect(find.byKey(const ValueKey('b4-event-sticker')), findsNothing);
      expect(find.byKey(const ValueKey('b4-there')), findsNothing);
      expect(find.text('TRAINING'), findsOneWidget);
      expect(find.text('8 aanwezig'), findsOneWidget);
      // Dienst: tijd en soort links; Mijn taken met het datumtegeltje.
      expect(find.text('11:00'), findsOneWidget);
      expect(find.text('KANTINEDIENST'), findsNWidgets(2));
      expect(find.byType(DateTile), findsOneWidget);
      // Jarige: de foto met het taartje, geen sticker.
      expect(find.byKey(const ValueKey('b4-birthday-sticker')), findsNothing);
      expect(find.text('Wordt 24'), findsOneWidget);

      // Rondjes: 40 zonder tikvlak eromheen, gekozen met de getinte vulling,
      // geen schaduw.
      final dots = find.byKey(const ValueKey('dark-dots'));
      Finder darkDot(AttendanceStatus s) => find.descendant(
        of: find.descendant(
          of: dots,
          matching: find.byKey(ValueKey('b4-rsvp-${s.name}')),
        ),
        matching: find.byType(AnimatedContainer),
      );
      final chosen =
          tester
                  .widget<AnimatedContainer>(darkDot(AttendanceStatus.present))
                  .decoration!
              as BoxDecoration;
      expect(chosen.color, const Color(0xFF143D2A));
      expect((chosen.border! as Border).top.width, 2);
      expect(chosen.boxShadow, isEmpty);
      expect(
        tester.getSize(
          find.descendant(
            of: dots,
            matching: find.byKey(const ValueKey('b4-rsvp-present')),
          ),
        ),
        const Size(40, 40),
      );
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

    testWidgets('veld: wit label met inkrand linksboven, banen, rand '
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
      expect(tagStyle.fontSize, 11);
      // `left: 12px; top: 10px`.
      final field = find.byKey(const ValueKey('b4-match-field'));
      expect(
        tester.getTopLeft(tag) - tester.getTopLeft(field),
        const Offset(12, 10),
      );
      // Het label staat vrij boven de ploegen.
      expect(
        tester.getBottomLeft(tag).dy,
        lessThan(tester.getTopLeft(find.text('AFTRAP')).dy),
      );

      final fieldDeco = decorationOf(tester, field);
      expect(fieldDeco.color, AssistjeDesign.of(tester.element(field)).field);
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

      final meet = 'VERZAMELEN ${_local('2099-10-11T13:45:00+02:00')} ·';
      final meetStyle = tester.widget<Text>(find.text(meet)).style!;
      expect(meetStyle.fontFamily, 'ArchivoNarrow');
      expect(meetStyle.fontSize, 13);
      expect(meetStyle.letterSpacing, closeTo(13 * 0.03, 0.001));
      // De chip in dezelfde regel, veldgroen met inkrand.
      final chip = find.byKey(const ValueKey('b4-there'));
      expect(
        find.descendant(of: chip, matching: find.text('8 ER')),
        findsOneWidget,
      );
      final chipDeco =
          tester
                  .widget<Container>(
                    find.descendant(of: chip, matching: find.byType(Container)),
                  )
                  .decoration!
              as BoxDecoration;
      expect(chipDeco.color, AssistjeDesign.grass);
      expect((chipDeco.border! as Border).top.width, 1.5);
      expect(
        tester.getCenter(chip).dy,
        closeTo(tester.getCenter(find.text(meet)).dy, 1),
      );
      expect(
        tester.getTopLeft(chip).dx,
        greaterThan(tester.getTopRight(find.text(meet)).dx),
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
        greaterThan(tester.getBottomLeft(find.text(meet)).dy),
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
          BoxShadow(color: AssistjeDesign.ink, offset: Offset(3, 3)),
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
        BoxShadow(color: AssistjeDesign.ink, offset: Offset(3, 3)),
      ]);
      // 36 hoog; bij grote tekst groeit hij mee (het testfont is breed).
      expect(tester.widget<Container>(button).constraints!.minHeight, 36);

      await tester.tap(find.text('Volg live'));
      expect(taps, 1);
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
        BoxShadow(color: AssistjeDesign.ink, offset: Offset(4, 4)),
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

    testWidgets('donker houdt de oude vorm', (tester) async {
      await _pumpRow(
        tester,
        SingleChildScrollView(
          child: Column(
            children: [
              row(away),
              row(match({'home_score': 2, 'away_score': 1}), past: true),
              row(match({}, isLive: true)),
            ],
          ),
        ),
        dark: true,
      );

      expect(find.byKey(const ValueKey('b4-match-sticker')), findsNothing);
      expect(find.byKey(label), findsNothing);
      expect(find.textContaining('COMPETITIE'), findsNothing);
      expect(find.byKey(const ValueKey('b4-own-mark')), findsNothing);
      expect(find.byKey(const ValueKey('b4-carpool')), findsNothing);
      expect(find.byKey(const ValueKey('b4-there')), findsNothing);
      // Namen zoals ze heten, de eigen ploeg met een ring van 3.
      expect(find.text('Rietvink 2'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.foregroundDecoration is BoxDecoration &&
              ((w.foregroundDecoration! as BoxDecoration).border as Border?)
                      ?.top
                      .width ==
                  3,
        ),
        findsNWidgets(3),
      );
      // "N aanwezig" en de infostrook met verzamelen en rijders.
      expect(find.text('8 aanwezig'), findsNWidgets(3));
      expect(_glyph(GlyphName.timer), findsNWidgets(3));
      expect(_glyph(GlyphName.car), findsOneWidget);
      expect(find.text('Jij +2'), findsOneWidget);
      // De oude vlakjes: cond 32, geen stickertegels.
      expect(find.byType(TiltedTile), findsNothing);
      expect(tester.widget<Text>(find.text('2')).style!.fontSize, 32);
      // "Volg live" zonder rand.
      final button = find.ancestor(
        of: find.text('Volg live'),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).borderRadius ==
                  BorderRadius.circular(12),
        ),
      );
      expect(decorationOf(tester, button).border, isNull);
      expect(tester.widget<Container>(button).constraints!.minHeight, 36);
      // Rondjes met 6 ertussen, zonder tikvlak eromheen.
      expect(
        tester.getRect(dotOf(AttendanceStatus.absent)).left -
            tester.getRect(dotOf(AttendanceStatus.present)).right,
        6,
      );
    });
  });
}
