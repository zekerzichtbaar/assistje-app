import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/features/agenda/data/models/agenda_models.dart';
import 'package:assistje/features/event/data/models/event_detail_models.dart';
import 'package:assistje/features/event/presentation/widgets/event_players_section.dart';
import 'package:assistje/features/event/presentation/widgets/event_responses_card.dart';
import 'package:assistje/features/event/presentation/widgets/event_sticker.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

Future<void> _pump(
  WidgetTester tester,
  WidgetBuilder builder, {
  bool dark = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? AppTheme.dark(null) : AppTheme.light(null),
      locale: const Locale('nl'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: SingleChildScrollView(child: Builder(builder: builder)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

String _legendCount(WidgetTester tester, AttendanceStatus s) {
  final texts = tester.widgetList<Text>(
    find.descendant(
      of: _key('event-count-${s.name}'),
      matching: find.byType(Text),
    ),
  );
  // Label, getal, eventueel chipjes: het getal is de tweede.
  return texts.elementAt(1).data!;
}

EventPlayer _p(
  int id,
  EventPlayerKind kind,
  AttendanceStatus status, {
  String? name,
}) => EventPlayer(
  id: id,
  kind: kind,
  rowKey: '${kind.name}$id',
  name: name ?? '${kind.name} $id',
  isGuest: kind == EventPlayerKind.guest,
  status: status,
);

void main() {
  group('EventResponsesCard', () {
    testWidgets('de balk is zichtbaar: één stickerbalk over de breedte', (
      tester,
    ) async {
      await _pump(
        tester,
        (_) => const EventResponsesCard(
          counts: AttendanceCounts(present: 16, absent: 11, nonplay: 2),
        ),
      );
      final bar = _key('event-responses-bar');
      expect(bar, findsOneWidget);
      expect(tester.getSize(bar).height, 14);
      expect(tester.getSize(bar).width, greaterThan(100));
      // Aanwezig, afwezig en niet-spelend als vlakken; nog-niet-gereageerd
      // blijft de lege ondergrond.
      final parts = tester.widget<EventStickerBar>(bar).parts;
      expect(parts.map((p) => p.$1), [16, 11, 2]);
    });

    testWidgets('te smal voor één regel: licht zakken de chipjes onder het '
        'label, donker blijft een rij', (tester) async {
      Widget card(BuildContext _) => const SizedBox(
        width: 260,
        child: EventResponsesCard(
          counts: AttendanceCounts(present: 13),
          guestsPresent: 1,
          staffPresent: 2,
        ),
      );
      final legend = _key('event-count-present');
      final chip = _key('event-count-guests-chip');
      await _pump(tester, card);
      expect(tester.takeException(), isNull);
      final label = find.descendant(of: legend, matching: find.byType(Text));
      expect(
        tester.getTopLeft(chip).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(label.first).dy),
      );
      expect(
        find.descendant(of: legend, matching: find.byType(Wrap)),
        findsOneWidget,
      );

      await _pump(
        tester,
        (_) => const EventResponsesCard(
          counts: AttendanceCounts(present: 13),
          guestsPresent: 1,
        ),
        dark: true,
      );
      expect(
        find.descendant(of: legend, matching: find.byType(Wrap)),
        findsNothing,
      );
    });

    testWidgets('staf en gasten tellen op in Aanwezig, met chipjes', (
      tester,
    ) async {
      await _pump(
        tester,
        (_) => const EventResponsesCard(
          counts: AttendanceCounts(present: 13, absent: 1, pending: 2),
          playerCounts: AttendanceCounts(present: 11, absent: 1, pending: 2),
          guestsPresent: 1,
          staffPresent: 2,
        ),
      );

      // 11 spelers + 2 staf + 1 gast.
      expect(_legendCount(tester, AttendanceStatus.present), '14');
      expect(_legendCount(tester, AttendanceStatus.absent), '1');
      expect(
        find.descendant(
          of: _key('event-count-staff-chip'),
          matching: find.text('2 STAF'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _key('event-count-guests-chip'),
          matching: find.text('1 GAST'),
        ),
        findsOneWidget,
      );
      // Staf vóór de gasten.
      expect(
        tester.getTopLeft(_key('event-count-staff-chip')).dx,
        lessThan(tester.getTopLeft(_key('event-count-guests-chip')).dx),
      );
      // De breuk blijft over iedereen die moet reageren.
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == '14 van 16 gereageerd',
        ),
        findsOneWidget,
      );
    });

    testWidgets('zonder staf geen stafchip; meervoud gasten', (tester) async {
      await _pump(
        tester,
        (_) => const EventResponsesCard(
          counts: AttendanceCounts(absent: 3),
          playerCounts: AttendanceCounts(absent: 3),
          guestsPresent: 2,
        ),
      );

      // Niemand uit de selectie, wél gasten: Aanwezig blijft staan.
      expect(_legendCount(tester, AttendanceStatus.present), '2');
      expect(_key('event-count-staff-chip'), findsNothing);
      expect(find.text('2 GASTEN'), findsOneWidget);
    });

    testWidgets('chipjes: leesbaar in donker (lichte letters)', (tester) async {
      await _pump(
        tester,
        (_) => const EventResponsesCard(
          counts: AttendanceCounts(present: 3),
          guestsPresent: 1,
          staffPresent: 1,
        ),
        dark: true,
      );
      for (final chip in [
        'event-count-staff-chip',
        'event-count-guests-chip',
      ]) {
        final text = tester.widget<Text>(
          find.descendant(of: _key(chip), matching: find.byType(Text)),
        );
        // In het donker niet de zwarte inkt van licht, maar de lichte inkt
        // van het thema.
        expect(text.style!.color, isNot(AssistjeDesign.ink));
        expect(text.style!.color!.computeLuminance(), greaterThan(0.5));
      }
    });
  });

  group('buildEventPlayerGroups', () {
    final players = [
      _p(1, EventPlayerKind.player, AttendanceStatus.present, name: 'Kees'),
      _p(2, EventPlayerKind.guest, AttendanceStatus.present, name: 'Gast Aan'),
      _p(3, EventPlayerKind.guest, AttendanceStatus.pending, name: 'Gast Uit'),
      _p(4, EventPlayerKind.staff, AttendanceStatus.present, name: 'Coach'),
    ];

    testWidgets('aanwezige gast onder Aanwezig met label; blok houdt de rest', (
      tester,
    ) async {
      await _pump(
        tester,
        (context) => Column(
          children: buildEventPlayerGroups(context, players, isTrainer: true),
        ),
      );

      final present = _key('event-group-present');
      expect(
        find.descendant(of: present, matching: find.text('Gast Aan')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: present,
          matching: _key('event-player-guest-badge-guest2'),
        ),
        findsOneWidget,
      );
      // Teller van Aanwezig telt de gast mee.
      expect(
        find.descendant(
          of: present,
          matching: find.text('AANWEZIG  2', findRichText: true),
        ),
        findsOneWidget,
      );

      final guests = _key('event-group-guests');
      expect(
        find.descendant(of: guests, matching: find.text('Gast Uit')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: guests, matching: find.text('Gast Aan')),
        findsNothing,
      );
      // Alleen het aantal, geen breuk.
      expect(
        find.descendant(
          of: guests,
          matching: find.text('GASTEN  1', findRichText: true),
        ),
        findsOneWidget,
      );
      // Staf staat nog altijd in zijn eigen blok.
      expect(
        find.descendant(of: present, matching: find.text('Coach')),
        findsNothing,
      );
    });

    testWidgets('geen trainer: geen gastenblok, aanwezige gast wel zichtbaar', (
      tester,
    ) async {
      await _pump(
        tester,
        (context) => Column(
          children: buildEventPlayerGroups(context, players, isTrainer: false),
        ),
      );

      expect(_key('event-group-guests'), findsNothing);
      expect(find.text('Gast Aan'), findsOneWidget);
      expect(find.text('Gast Uit'), findsNothing);
    });
  });
}
