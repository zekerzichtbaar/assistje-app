import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/widgets/glyph.dart';
import 'package:assistje/core/widgets/network_logo.dart';
import 'package:assistje/core/widgets/presenter.dart';
import 'package:assistje/features/agenda/application/agenda_items.dart';
import 'package:assistje/features/agenda/data/models/agenda_models.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_b4.dart';
import 'package:assistje/features/agenda/presentation/widgets/birthday_card.dart';
import 'package:assistje/features/agenda/presentation/widgets/duty_card.dart';
import 'package:assistje/features/agenda/presentation/widgets/duty_icons.dart';
import 'package:assistje/features/agenda/presentation/widgets/event_card.dart';
import 'package:assistje/features/agenda/presentation/widgets/rsvp_fx.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/shell.dart';

// De agenda in de nieuwe stijl: ontwerp B4 uit vogels3
// `Components/Agenda/AgendaParts.tsx`. De app is altijd nieuw; de klassieke
// tak (EventCard) bestaat nog tot de agenda-tests zijn overgezet.

const _rsvpRoute = 'PATCH /teams/3/events/412/attendance';

/// Tijd zoals het toestel hem toont (CI draait in UTC).
String _local(String iso) =>
    DateFormat('HH:mm').format(DateTime.parse(iso).toLocal());

Finder _inRow(Finder finder) =>
    find.descendant(of: find.byType(B4EventRow), matching: finder);

Finder _glyph(GlyphName name) =>
    find.byWidgetPredicate((w) => w is Glyph && w.name == name);

const _logo = 'https://vogels-3.assistje.nl/storage/club-logos/BBKT46Y.png';

/// Eén rij los, in de nieuwe stijl.
Future<void> _pumpRow(WidgetTester tester, Widget row) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light('#006837', design: AppDesign.next),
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

  testWidgets('klassieke tak: de oude kaart, geen dagkoppen', (tester) async {
    await pumpSignedIn(
      tester,
      teams: [player],
      agenda: ApiFixtures.agendaResponse(),
    );
    await tester.pumpAndSettle();

    expect(find.byType(EventCard), findsOneWidget);
    expect(find.byType(B4EventRow), findsNothing);
    expect(find.byType(AgendaDayHeader), findsNothing);
    expect(find.text('Aankomend'), findsOneWidget);
  });

  testWidgets('next: dagkop, wedstrijdveld, aanwezig en drie rondjes', (
    tester,
  ) async {
    await pumpSignedIn(
      tester,
      teams: [player],
      design: AppDesign.next,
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

    expect(find.byType(EventCard), findsNothing);
    expect(find.byType(B4EventRow), findsNWidgets(2));
    // Twee events op één dag: één kop.
    expect(find.byType(AgendaDayHeader), findsOneWidget);
    expect(find.byType(B4MatchField), findsOneWidget);
    // Segmenten in smalle hoofdletters.
    expect(find.text('AANKOMEND'), findsOneWidget);
    // Aftrap in het bordje, de ploegen op het veld.
    expect(find.text('AFTRAP'), findsOneWidget);
    expect(find.text(_local('2099-10-11T14:30:00+02:00')), findsOneWidget);
    expect(find.text('Arnhemia 2'), findsOneWidget);
    // Spelers plus gasten, en nog niet gereageerd.
    expect(find.text('8 aanwezig'), findsNWidgets(2));
    // Geen regel tekst meer: het balkje, en de knoppen in een geel vakje.
    expect(find.text('Jij moet nog reageren'), findsNothing);
    expect(find.byType(B4RespondedLine), findsNWidgets(2));
    // De training: tijd en soort links.
    expect(find.text(_local('2099-10-11T20:00:00+02:00')), findsOneWidget);
    expect(find.text('TRAINING'), findsOneWidget);
    expect(
      _inRow(find.byKey(const ValueKey('b4-rsvp-present'))),
      findsNWidgets(2),
    );
  });

  testWidgets('next: aanwezig tikken telt direct mee', (tester) async {
    await pumpSignedIn(
      tester,
      teams: [player],
      design: AppDesign.next,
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

    expect(find.text('9 aanwezig'), findsOneWidget);
    expect(find.text('Jij moet nog reageren'), findsNothing);
    expect(find.text('4 open'), findsOneWidget);

    // De presentator zegt kort iets: jij bent nummer 9, bij een wedstrijd.
    expect(find.byKey(const Key('presenter-note')), findsOneWidget);
    expect(find.text('Top, jij bent nummer 9.'), findsOneWidget);
    expect(find.text('Zo staat er straks een team.'), findsOneWidget);
    // Altijd Daan, ook buiten een demoteam.
    expect(
      tester.widget<PresenterAvatar>(find.byType(PresenterAvatar)).presenter,
      Presenter.daan,
    );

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
        design: AppDesign.next,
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

  testWidgets('next: infostrook met verzamelen, dienst, rijders en route', (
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

    expect(find.byType(B4InfoItem), findsNWidgets(4));
    expect(find.text(_local('2099-10-11T13:45:00+02:00')), findsOneWidget);
    expect(_glyph(GlyphName.timer), findsOneWidget);
    expect(find.text('3 rijden'), findsOneWidget);
    expect(_glyph(GlyphName.car), findsOneWidget);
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

  testWidgets('next: aanwezig speelt plof, streepjes en vinkje af', (
    tester,
  ) async {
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

  testWidgets('next: dienst en jarige in het ritme van een rij', (
    tester,
  ) async {
    await pumpSignedIn(
      tester,
      teams: [player],
      design: AppDesign.next,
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
    expect(find.byType(BirthdayCard), findsNothing);
    expect(find.byType(B4DutyRow), findsOneWidget);
    expect(find.byType(B4BirthdayRow), findsOneWidget);
    // Twee dagen, twee koppen.
    expect(find.byType(AgendaDayHeader), findsNWidgets(2));

    // Dienst: tijd en soort links, wie in het midden, "Jij" en het icoon.
    expect(find.text('16:00'), findsOneWidget);
    expect(find.text('WASDIENST'), findsOneWidget);
    expect(find.text('Sam'), findsOneWidget);
    expect(find.text('Tot 18:00'), findsOneWidget);
    expect(find.text('Jij'), findsOneWidget);
    expect(_glyph(GlyphName.shirt), findsOneWidget);

    // Jarige: naam en leeftijd, taartje op de foto, snippers op de dag zelf.
    expect(find.text('Joris'), findsOneWidget);
    expect(find.text('Wordt vandaag 24'), findsOneWidget);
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
}
