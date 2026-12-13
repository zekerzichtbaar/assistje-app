import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/agenda/data/models/agenda_models.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_b4.dart'
    show b4RsvpKindColor;
import 'package:assistje/features/event/presentation/widgets/event_match_field.dart';
import 'package:assistje/features/event/presentation/widgets/event_sticker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'event_fixtures.dart';

// Het wedstrijddetail (`/events/:id`) in licht als stickers: geen eigen
// bord, wel de zes regels van het stickervel (`ontwerp/Main.dc.html`) en de
// kop van het bord Wedstrijd. Donker blijft zoals het was.

const _detail = 'GET /teams/3/events/412';
const _future = '2099-10-11T14:30:00+02:00';
const _past = '2020-10-11T14:30:00+02:00';

const Map<String, bool> _features = {
  'motm': true,
  'carpool': true,
  'absence_reason': true,
};

/// De echte fonts (Figtree, Archivo), zodat de maten kloppen.
Future<void> _loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

/// Start ingelogd, zet het detail klaar en opent `/events/412`. Met [size]
/// op dat toestel (3×), met [textScale] grote tekst.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  required Map<String, dynamic> detail,
  Map<String, dynamic>? membership,
  bool dark = false,
  Size? size,
  double textScale = 1,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [membership ?? ApiFixtures.membership(features: _features)],
    setup: (http) {
      http.on(_detail, 200, detail);
      setup?.call(http);
    },
  );
  if (dark) {
    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
  }
  if (size != null) {
    tester.view
      ..physicalSize = size * 3
      ..padding = const FakeViewPadding(top: 20 * 3)
      ..viewPadding = const FakeViewPadding(top: 20 * 3);
  }
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  await tester.pumpAndSettle();
  unawaited(container.read(routerProvider).push(AppRoutes.event(412)));
  await pumpUntilFound(tester, _key('event-detail-screen'));
  await tester.pumpAndSettle();
  return (container, backend.http);
}

Finder _key(String key) => find.byKey(ValueKey(key));

Finder _in(Finder of, Finder matching) =>
    find.descendant(of: of, matching: matching);

Finder get _scrollable =>
    _in(_key('event-detail-screen'), find.byType(Scrollable)).first;

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 300, scrollable: _scrollable);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// De schaduw van de [AppCard] in (of op) [of]; licht: leeg = plat.
List<BoxShadow> _cardShadow(WidgetTester tester, Finder of) {
  final card = find
      .descendant(of: of, matching: find.byType(AppCard), matchRoot: true)
      .first;
  final lift = tester.widget<AnimatedContainer>(
    _in(card, find.byType(AnimatedContainer)).first,
  );
  return (lift.decoration! as BoxDecoration).boxShadow ?? const [];
}

/// Het vlak van een [EventChoiceSticker] onder [of].
BoxDecoration _face(WidgetTester tester, Finder of) =>
    tester
            .widget<AnimatedContainer>(
              find
                  .descendant(of: of, matching: _key('event-choice-face'))
                  .first,
            )
            .decoration!
        as BoxDecoration;

void _expectInk(BoxBorder? border) {
  final b = border! as Border;
  expect(b.top.color, AssistjeDesign.ink);
  expect(b.top.width, AssistjeDesign.stickerBorder);
}

void _expectLift(List<BoxShadow>? shadow, double depth) {
  expect(shadow, hasLength(1));
  expect(shadow!.single.color, AssistjeDesign.ink);
  expect(shadow.single.offset, Offset(depth, depth));
  expect(shadow.single.blurRadius, 0);
}

/// Tailwind-tinten (`StatusColors`), de oude rood-/grijsinkt en de
/// koraalrode balk: horen in licht niet op het wedstrijddetail.
final _forbidden = <Color>{
  StatusColors.emerald50,
  StatusColors.emerald100,
  StatusColors.emerald400,
  StatusColors.emerald500,
  StatusColors.emerald600,
  StatusColors.emerald700,
  StatusColors.green500,
  StatusColors.red50,
  StatusColors.red100,
  StatusColors.red200,
  StatusColors.red400,
  StatusColors.red500,
  StatusColors.red600,
  StatusColors.red700,
  StatusColors.amber50,
  StatusColors.amber100,
  StatusColors.amber200,
  StatusColors.amber300,
  StatusColors.amber400,
  StatusColors.amber500,
  StatusColors.amber600,
  StatusColors.amber700,
  StatusColors.amber800,
  const Color(0xFF991B1B),
  const Color(0xFF111827),
  const Color(0xFFFCA5A5),
  const Color(0xFFFF6B5E),
};

/// Alle kleuren van vlakken, randen, letters en iconen onder [of].
Set<Color> _colors(WidgetTester tester, Finder of) {
  final colors = <Color>{};
  void border(BoxBorder? b) {
    if (b is Border) {
      for (final side in [b.top, b.right, b.bottom, b.left]) {
        if (side.width > 0) colors.add(side.color);
      }
    }
  }

  void decoration(Decoration? d) {
    if (d is BoxDecoration) {
      if (d.color != null) colors.add(d.color!);
      border(d.border);
    }
  }

  void span(InlineSpan? s) {
    if (s is TextSpan) {
      if (s.style?.color != null) colors.add(s.style!.color!);
      for (final child in s.children ?? const <InlineSpan>[]) {
        span(child);
      }
    }
  }

  for (final element in _in(
    of,
    find.byWidgetPredicate((_) => true),
  ).evaluate()) {
    final w = element.widget;
    if (w is Container) {
      decoration(w.decoration);
      decoration(w.foregroundDecoration);
      if (w.color != null) colors.add(w.color!);
    } else if (w is AnimatedContainer) {
      decoration(w.decoration);
    } else if (w is DecoratedBox) {
      decoration(w.decoration);
    } else if (w is Text) {
      if (w.style?.color != null) colors.add(w.style!.color!);
      span(w.textSpan);
    } else if (w is Icon) {
      if (w.color != null) colors.add(w.color!);
    } else if (w is Material) {
      if (w.color != null) colors.add(w.color!);
      final shape = w.shape;
      if (shape is RoundedRectangleBorder) colors.add(shape.side.color);
    }
  }
  return colors;
}

/// Loopt het hele scherm af en houdt [check] bij elke stap.
Future<void> _walk(WidgetTester tester, void Function() check) async {
  check();
  for (var i = 0; i < 40; i++) {
    final position = tester.state<ScrollableState>(_scrollable).position;
    if (position.pixels >= position.maxScrollExtent) break;
    await tester.drag(_scrollable, const Offset(0, -300));
    await tester.pumpAndSettle();
    check();
  }
}

void _expectNoForbidden(WidgetTester tester) {
  final t = AssistjeTokens.of(tester.element(_key('event-detail-screen')));
  final found = _colors(tester, _key('event-detail-screen'));
  expect(found.intersection(_forbidden), isEmpty);
  // Geen grijze haarlijnen of randen meer (`t.line`/`t.lineSoft`).
  expect(found, isNot(contains(t.line)));
  expect(found, isNot(contains(t.lineSoft)));
}

/// Een tweede afwezige naast mij, zodat jouw rij buren heeft.
Map<String, dynamic> _absentMate() => {
  ...EventFixtures.mePlayer(reason: null),
  'id': 44,
  'row_key': 'p44',
  'name': 'Joris Smit',
  'shirt_number': 7,
  'is_me': false,
  'is_captain': false,
};

Map<String, dynamic> _withMeAndMate([Map<String, dynamic> extra = const {}]) {
  final base = EventFixtures.withMe()['data'] as Map<String, dynamic>;
  return EventFixtures.eventDetail({
    'starts_at': _future,
    'players': [...(base['players'] as List<dynamic>), _absentMate()],
    ...extra,
  });
}

/// Een gespeelde bekerwedstrijd: 1–2, wij (uit) wonnen.
Map<String, dynamic> _played([Map<String, dynamic> extra = const {}]) =>
    EventFixtures.withMe({
      'starts_at': _past,
      'can_change': false,
      'competition': 'cup',
      'home_score': 1,
      'away_score': 2,
      'live': {
        'is_live': false,
        'running': false,
        'started_at': null,
        'accumulated_seconds': 90 * 60,
        'ended_at': '2020-10-11T16:20:00+02:00',
        'period': 2,
        'period_ends': [45, 90],
      },
      ...extra,
    });

Map<String, dynamic> _pot([Map<String, dynamic> overrides = const {}]) => {
  'id': 7,
  'name': 'Bowlen',
  'amount_cents': 1250,
  'one_off': true,
  'paid_count': 3,
  'participant_count': 8,
  'open_cents': 6250,
  'i_paid': false,
  'i_refund': false,
  'i_refunded': false,
  ...overrides,
};

void main() {
  setUpAll(_loadFonts);

  group('wedstrijddetail (licht)', () {
    testWidgets('18 van de kant; info en opkomst plat, opkomst in de '
        'soortkleuren', (tester) async {
      await _open(tester, detail: EventFixtures.withMe({'starts_at': _future}));

      expect(tester.getRect(_key('event-match-hero')).left, 18);
      expect(tester.getRect(_key('event-info')).left, 18);
      expect(_cardShadow(tester, _key('event-info')), isEmpty);

      await _scrollTo(tester, _key('event-responses-bar'));
      expect(tester.getRect(_key('event-responses')).left, 18);
      expect(_cardShadow(tester, _key('event-responses')), isEmpty);
      final bar = tester.widget<StickerBar>(
        _in(_key('event-responses-bar'), find.byType(StickerBar)),
      );
      expect(bar.parts.map((p) => p.$2), [
        b4RsvpKindColor(AttendanceStatus.present),
        b4RsvpKindColor(AttendanceStatus.absent),
        b4RsvpKindColor(AttendanceStatus.nonplay),
      ]);
    });

    testWidgets('wedstrijdkop vóór de aftrap: het veld van het bord '
        'Wedstrijd in een platte kaart', (tester) async {
      await _open(tester, detail: EventFixtures.withMe({'starts_at': _future}));

      expect(find.byType(MatchStickerCard), findsNothing);
      // Niet tikbaar (nog niets te volgen): rand zonder schaduw.
      expect(_cardShadow(tester, _key('event-match-hero')), isEmpty);

      final field =
          tester.widget<Container>(_key('match-field')).decoration!
              as BoxDecoration;
      final bottom = (field.border! as Border).bottom;
      expect(bottom.color, AssistjeDesign.ink);
      expect(bottom.width, AssistjeDesign.stickerBorder);

      // Ploegen: rondjes van 54 met inkrand; wij (uit) in de clubkleur.
      expect(tester.getSize(_key('match-field-own')), const Size(54, 54));
      final own = tester.widget<Container>(_key('match-field-own'));
      _expectInk((own.foregroundDecoration! as BoxDecoration).border);
      expect(find.text('ARNHEMIA 2'), findsOneWidget);

      // Het bordje is het ene scheve ding: 2° tegen de klok in.
      final board = tester.widget<Transform>(_key('match-field-board'));
      final angle = math.atan2(
        board.transform.storage[1],
        board.transform.storage[0],
      );
      expect(angle * 180 / math.pi, moreOrLessEquals(-2, epsilon: 0.01));
      expect(
        tester.widget<TiltedTile>(_key('match-field-kickoff')).fill,
        Colors.white,
      );

      // De klok: zwart met groene letters.
      final clock =
          tester.widget<Container>(_key('match-field-clock')).decoration!
              as BoxDecoration;
      expect(clock.color, AssistjeDesign.ink);
      final above = tester.widget<Text>(_key('match-field-above'));
      expect(above.data, 'AFTRAP');
      expect(above.style!.color, AssistjeDesign.grass);

      // De datumregel in de smalle hoofdletter, in inkt.
      final date = tester.widget<Text>(_key('event-match-hero-date'));
      expect(date.style!.fontFamily, 'ArchivoNarrow');
      expect(date.style!.color, AssistjeDesign.ink);
      expect(date.data, startsWith('ZONDAG 11 OKTOBER 2099'));
    });

    testWidgets('na afloop: onze tegel zon-geel, label met inkrand, de kaart '
        'tikbaar met schaduw', (tester) async {
      await _open(tester, detail: _played());

      expect(
        tester.widget<TiltedTile>(_key('match-field-away')).fill,
        AssistjeDesign.sun,
      );
      expect(
        tester.widget<TiltedTile>(_key('match-field-home')).fill,
        Colors.white,
      );
      expect(tester.widget<Text>(_key('match-field-above')).data, 'EINDSTAND');
      final label =
          tester.widget<Container>(_key('match-field-label')).decoration!
              as BoxDecoration;
      _expectInk(label.border);
      _expectLift(
        _cardShadow(tester, _key('event-match-hero')),
        StickerLift.card.depth,
      );
    });

    testWidgets('RSVP: elke keuze een sticker met schaduw, de gekozen plat '
        'in de soortkleur', (tester) async {
      await _open(tester, detail: EventFixtures.withMe({'starts_at': _future}));

      for (final option in ['present', 'nonplay', 'absent']) {
        final face = _face(tester, _key('event-rsvp-$option'));
        _expectInk(face.border);
        if (option == 'absent') {
          expect(face.boxShadow, isEmpty, reason: 'de gekozen is plat');
        } else {
          _expectLift(face.boxShadow, StickerLift.button.depth);
        }
      }
      expect(_face(tester, _key('event-rsvp-present')).color, Colors.white);
      expect(
        _face(tester, _key('event-rsvp-absent')).color,
        b4RsvpKindColor(AttendanceStatus.absent),
      );
      final label = tester.widget<Text>(
        _in(_key('event-rsvp-absent'), find.text('Afwezig')),
      );
      expect(label.style!.color, AssistjeDesign.ink);
    });

    testWidgets('RSVP vast: geen schaduw', (tester) async {
      await _open(
        tester,
        detail: EventFixtures.withMe({
          'starts_at': _future,
          'can_change': false,
        }),
      );
      expect(_key('event-rsvp-locked'), findsOneWidget);
      for (final option in ['present', 'nonplay', 'absent']) {
        expect(_face(tester, _key('event-rsvp-$option')).boxShadow, isEmpty);
      }
    });

    testWidgets('afgelast: roze label naast het type, Daan legt het uit', (
      tester,
    ) async {
      await _open(
        tester,
        detail: EventFixtures.withMe({
          'starts_at': _future,
          'cancelled_at': '2099-10-01T10:00:00+02:00',
        }),
      );

      final tag = tester.widget<EventStickerTag>(_key('event-cancelled'));
      expect(tag.background, AssistjeDesign.chosenAbsent);
      expect(_in(_key('event-info'), _key('event-cancelled')), findsOneWidget);
      expect(tester.widget(_key('event-cancelled-notice')), isA<DaanBubble>());
      expect(
        find.text(
          'Afgelast. Hieronder staat wie er zou zijn geweest. Dit telt niet '
          'mee voor de aanwezigheid.',
        ),
        findsOneWidget,
      );
      // Het veld zegt het ook, in de klok.
      expect(tester.widget<Text>(_key('match-field-above')).data, 'AFGELAST');
      await _walk(tester, () => _expectNoForbidden(tester));
    });

    testWidgets('niemand in de lijst: Daan zegt het', (tester) async {
      await _open(
        tester,
        detail: EventFixtures.eventDetail({
          'starts_at': _future,
          'players': <Object>[],
        }),
      );
      await _scrollTo(tester, _key('event-no-players'));
      expect(
        _in(_key('event-no-players'), find.byType(DaanBubble)),
        findsOneWidget,
      );
      expect(find.text('Er staat nog niemand in de lijst.'), findsOneWidget);
    });

    testWidgets('jouw rij: zon-gele sticker zonder stippellijn ernaast; '
        'aanvoerder-C in inkt; uitgeklapt met stippellijn', (tester) async {
      await _open(tester, detail: _withMeAndMate());
      final group = _key('event-group-absent');
      await _scrollTo(tester, group);

      final own = tester.widget<Material>(_key('event-player-own'));
      expect(own.color, AssistjeDesign.sun);
      final side = (own.shape! as RoundedRectangleBorder).side;
      expect(side.color, AssistjeDesign.ink);
      expect(side.width, AssistjeDesign.stickerBorder);
      final lift =
          tester
                  .widget<Container>(
                    find
                        .ancestor(
                          of: _key('event-player-own'),
                          matching: _key('event-player-p42'),
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      _expectLift(lift.boxShadow, StickerLift.dot.depth);
      // Twee rijen, waarvan één de jouwe: geen stippellijn ertussen.
      expect(_in(group, find.byType(StickerDivider)), findsNothing);
      // De namen staan recht onder elkaar.
      expect(
        tester.getTopLeft(_in(group, find.text('Jij'))).dx,
        moreOrLessEquals(
          tester.getTopLeft(_in(group, find.text('Joris Smit'))).dx,
        ),
      );
      expect(
        tester.widget<Text>(_in(group, find.text('C'))).style!.color,
        AssistjeDesign.ink,
      );

      await _tap(tester, _key('event-player-toggle-p42'));
      expect(
        _in(_key('event-player-detail-p42'), find.byType(StickerDivider)),
        findsOneWidget,
      );
    });

    testWidgets('stemming: kandidaten als sticker met schaduw, jouw stem '
        'zon-geel; de kaart plat', (tester) async {
      await _open(
        tester,
        detail: EventFixtures.withMe({
          'starts_at': _past,
          'can_change': false,
          'motm': EventFixtures.openMotm(myVote: 37),
        }),
      );
      await _scrollTo(tester, _key('motm-candidate-44'));

      final mine = _face(tester, _key('motm-candidate-37'));
      expect(mine.color, AssistjeDesign.sun);
      _expectInk(mine.border);
      expect(mine.boxShadow, isEmpty, reason: 'jouw stem is plat');
      final other = _face(tester, _key('motm-candidate-44'));
      expect(other.color, Colors.white);
      _expectInk(other.border);
      _expectLift(other.boxShadow, StickerLift.button.depth);
      expect(_cardShadow(tester, _key('event-motm')), isEmpty);
      // VoiceOver kan stemmen: elke kandidaat is een knop met een tikactie.
      for (final id in [37, 44]) {
        expect(
          tester.getSemantics(_key('motm-candidate-$id')),
          isSemantics(isButton: true, hasTapAction: true, isSelected: id == 37),
        );
      }
    });

    testWidgets('carpool: kaart plat; in de sheet elke keuze een sticker, de '
        'gekozen zon-geel', (tester) async {
      await _open(
        tester,
        detail: EventFixtures.eventDetail({'starts_at': _future}),
      );
      await _scrollTo(tester, _key('carpool-open'));
      expect(_cardShadow(tester, _key('event-carpool')), isEmpty);

      await _tap(tester, _key('carpool-open'));
      final club = _face(tester, _key('carpool-mode-fromClub'));
      expect(club.color, AssistjeDesign.sun);
      _expectInk(club.border);
      expect(club.boxShadow, isEmpty, reason: 'de gekozen is plat');
      final direct = _face(tester, _key('carpool-mode-direct'));
      expect(direct.color, Colors.white);
      _expectLift(direct.boxShadow, StickerLift.button.depth);

      await tester.tap(_key('carpool-mode-direct'));
      await tester.pumpAndSettle();
      expect(
        _face(tester, _key('carpool-mode-direct')).color,
        AssistjeDesign.sun,
      );
    });

    testWidgets('diensten (speler): plat, jij zon-geel, afgemeld zonder '
        'amber', (tester) async {
      await _open(
        tester,
        detail: EventFixtures.eventDetail({'starts_at': _future}),
      );
      final duties = _key('event-duties');
      await _scrollTo(tester, duties);
      expect(_cardShadow(tester, duties), isEmpty);
      final jij = tester.widget<EventStickerTag>(
        find.ancestor(
          of: _in(duties, find.text('JIJ')),
          matching: find.byType(EventStickerTag),
        ),
      );
      expect(jij.background, AssistjeDesign.sun);
      final who = tester.widget<Text>(
        _in(duties, find.textContaining('afgemeld')),
      );
      final absent = (who.textSpan! as TextSpan).children!.single as TextSpan;
      expect(absent.style!.color, isNot(StatusColors.amber600));
      expect(absent.style!.color, const Color(0xFF8F1010));
    });

    testWidgets('diensten (trainer): met schaduw; in de sheet het groene '
        'vinkje met inkrand', (tester) async {
      final detail = EventFixtures.eventDetail({
        'starts_at': _future,
        'is_trainer': true,
        'duties': [
          {
            'duty_type_id': 3,
            'name': 'Kantine',
            'icon': 'Coffee',
            'mode': 'individual',
            'assignment_id': 9,
            'member_key': 'p_17',
            'member_keys': ['p_17'],
            'assignee_absent': false,
            'duty_group_id': null,
            'label': 'Sam de Vries',
            'member_names': ['Sam de Vries'],
            'notes': null,
            'done': false,
            'mine': false,
            'options': [
              {'key': 'p_17', 'name': 'Sam de Vries', 'kind': 'player'},
              {'key': 'u_4', 'name': 'Coach Ronald', 'kind': 'staff'},
            ],
          },
        ],
      });
      await _open(
        tester,
        detail: detail,
        membership: ApiFixtures.membership(
          role: 'trainer',
          features: _features,
        ),
      );
      final duties = _key('event-duties');
      await _scrollTo(tester, duties);
      _expectLift(_cardShadow(tester, duties), StickerLift.card.depth);

      await _tap(tester, _key('event-duty-3'));
      final check =
          tester.widget<Container>(_key('event-duty-option-check')).decoration!
              as BoxDecoration;
      expect(check.color, AssistjeDesign.grass);
      _expectInk(check.border);
    });

    testWidgets('inleg: afvinklijst veldgroen; afgelast en terugbetalen in '
        'inkt', (tester) async {
      await _open(
        tester,
        detail: EventFixtures.eventDetail({
          'type': 'activity',
          'starts_at': _future,
          'cancelled_at': '2099-10-01T10:00:00+02:00',
          'savings_pot': _pot({
            'name': 'Krat bier',
            'amount_cents': 0,
            'open_cents': 0,
            'without_amount': true,
            'i_refund': true,
          }),
        }),
      );
      final pot = _key('event-savings-pot');
      await _scrollTo(tester, pot);
      // Tikbaar: de kaart met schaduw.
      _expectLift(
        _cardShadow(tester, _key('event-savings')),
        StickerLift.card.depth,
      );
      expect(
        _colors(tester, pot),
        containsAll(<Color>[AssistjeDesign.grass, AssistjeDesign.ink]),
      );
      await _walk(tester, () => _expectNoForbidden(tester));
    });

    testWidgets('nergens rood, Tailwind of grijze lijnen', (tester) async {
      await _open(
        tester,
        detail: _withMeAndMate({'motm': EventFixtures.openMotm(myVote: 37)}),
      );
      await _walk(tester, () => _expectNoForbidden(tester));
    });

    testWidgets('nergens rood, Tailwind of grijze lijnen: na afloop', (
      tester,
    ) async {
      await _open(tester, detail: _played());
      await _walk(tester, () => _expectNoForbidden(tester));
    });
  });

  group('donker: de oude vorm', () {
    testWidgets('12 van de kant, de stickerkaart met het oude veld, het '
        'rode vlak bij afgelast', (tester) async {
      await _open(
        tester,
        dark: true,
        detail: EventFixtures.withMe({
          'starts_at': _future,
          'cancelled_at': '2099-10-01T10:00:00+02:00',
        }),
      );
      expect(tester.getRect(_key('event-info')).left, 12);
      expect(find.byType(MatchStickerCard), findsOneWidget);
      expect(tester.widget(_key('match-field-board')), isA<Row>());
      expect(_key('match-field-clock'), findsNothing);
      expect(tester.widget(_key('event-cancelled')), isA<Text>());
      final notice = tester.widget<Container>(_key('event-cancelled-notice'));
      expect(
        (notice.decoration! as BoxDecoration).color,
        StatusColors.red500.withValues(alpha: 0.1),
      );
      expect(find.byType(EventChoiceSticker), findsNothing);
    });

    testWidgets('RSVP: ongekozen met de grijze lijn, zonder schaduw', (
      tester,
    ) async {
      await _open(
        tester,
        dark: true,
        detail: EventFixtures.withMe({'starts_at': _future}),
      );
      final t = AssistjeTokens.of(tester.element(_key('event-rsvp')));
      final face =
          tester
                  .widget<AnimatedContainer>(
                    _in(
                      _key('event-rsvp-present'),
                      find.byType(AnimatedContainer),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      final border = face.border! as Border;
      expect(border.top.color, t.line);
      expect(border.top.width, 1.5);
      expect(face.boxShadow, isEmpty);
    });
  });

  group('SE (320×568)', () {
    for (final scale in [2.0, 3.12]) {
      testWidgets('met grote tekst ($scale×): niets loopt over', (
        tester,
      ) async {
        await _open(
          tester,
          size: const Size(320, 568),
          textScale: scale,
          detail: _withMeAndMate({
            'competition': 'friendly',
            'motm': EventFixtures.openMotm(myVote: 37),
          }),
        );
        expect(tester.takeException(), isNull);
        await _walk(tester, () => expect(tester.takeException(), isNull));
      });

      testWidgets('na afloop met grote tekst ($scale×): niets loopt over', (
        tester,
      ) async {
        await _open(
          tester,
          size: const Size(320, 568),
          textScale: scale,
          detail: _played(),
        );
        expect(tester.takeException(), isNull);
        // Het bordje krimpt in plaats van te breken.
        expect(
          tester.getRect(_key('match-field-board')).right,
          lessThanOrEqualTo(320 - 18),
        );
        await _walk(tester, () => expect(tester.takeException(), isNull));
      });
    }
  });
}
