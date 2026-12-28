import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/duties/presentation/widgets/duties_ui.dart';
import 'package:assistje/features/duties/presentation/widgets/duty_assignment_sheet.dart';
import 'package:assistje/features/duties/presentation/widgets/duty_group_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import 'duties_fixtures.dart';

const _index = 'GET /teams/3/duties';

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
  bool dark = false,
}) async {
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [ApiFixtures.membership(role: 'trainer')],
    setup: (http) {
      http.routes[_index] = _byType;
      setup?.call(http);
    },
  );
  unawaited(container.read(routerProvider).push(AppRoutes.duties));
  await pumpUntilFound(tester, find.byKey(const ValueKey('duties-screen')));
  await tester.pumpAndSettle();
  if (dark) {
    await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
    await tester.pumpAndSettle();
  }
  return (container, backend.http);
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Wisselt naar de groepsdienst "wassen".
Future<void> _toGroups(WidgetTester tester) => _tap(
  tester,
  find.descendant(of: _key('duties-screen'), matching: find.text('WASSEN')),
);

Finder _inForm<T>(Finder finder) =>
    find.descendant(of: find.byType(T), matching: finder);

/// Het stickervlak van een [DutiesStickerButton] (zonder het tikvlak).
BoxDecoration _face(WidgetTester tester, Finder button) =>
    tester
            .widget<AnimatedContainer>(
              find.descendant(
                of: button,
                matching: find.byType(AnimatedContainer),
              ),
            )
            .decoration!
        as BoxDecoration;

void main() {
  group('dienst-sheets (licht)', () {
    testWidgets('plannen (personen): Daan boven de sheet, labels in smalle '
        'hoofdletters, stippellijn tussen de delen, Toewijzen 52', (
      tester,
    ) async {
      await _open(tester);
      await _tap(tester, _key('duties-plan'));

      // Daan staat boven de sheet en zegt hoe de namen op volgorde staan.
      final daan = _key('duty-sheet-daan');
      expect(tester.widget(daan), isA<DaanBubble>());
      expect(
        find.descendant(of: _key('app-sheet-above'), matching: daan),
        findsOneWidget,
      );
      expect(
        find.text('Wie de minste beurten heeft, staat bovenaan.'),
        findsOneWidget,
      );
      // De grijze uitleg onder het veld is weg.
      expect(
        find.text('Gesorteerd op aantal beurten (minste eerst).'),
        findsNothing,
      );

      // Veldlabels: cond 12 in hoofdletters, inkt.
      final who = tester.widget<Text>(_inForm<DutyPlanForm>(find.text('WIE')));
      expect(who.style?.fontFamily, DesignType.cond().fontFamily);
      expect(who.style?.fontSize, 12);
      expect(who.style?.color, AssistjeDesign.ink);

      // Wie | wedstrijd: gescheiden door een stippellijn.
      expect(
        _inForm<DutyPlanForm>(find.byType(StickerDivider)),
        findsOneWidget,
      );

      // De hoofdactie in de clubkleur, 52 hoog. Hij herhaalt het werkwoord
      // uit de titel ("Beurt toewijzen").
      expect(
        tester.getSize(_key('duty-plan-form-save')).height,
        greaterThanOrEqualTo(52),
      );
      expect(
        find.descendant(
          of: _key('duty-plan-form-save'),
          matching: find.text('Toewijzen'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('plannen (één of meer): de namen als witte kaart met inkrand '
        'zonder schaduw, stippellijn tussen de namen, alleen het aantal', (
      tester,
    ) async {
      await _open(
        tester,
        setup: (http) =>
            http.routes[_index] = (_) =>
                FakeResponse(200, DutiesFixtures.multi()),
      );
      await _tap(tester, _key('duties-plan'));

      final list = _inForm<DutyPlanForm>(_key('duties-check-list'));
      expect(list, findsOneWidget);
      final box = tester.widget<Container>(list);
      final border =
          (box.foregroundDecoration! as BoxDecoration).border! as Border;
      expect(border.top.color, AssistjeDesign.ink);
      expect(border.top.width, AssistjeDesign.stickerBorder);
      expect(box.decoration, isNull);
      // Twee namen, één stippellijn.
      expect(
        find.descendant(of: list, matching: find.byType(StickerDivider)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: list, matching: find.byType(StickerCheckTile)),
        findsNWidgets(2),
      );
      // "Gesorteerd …" zegt Daan; onder de lijst staat alleen het aantal.
      final count = tester.widget<Text>(_key('duty-plan-form-who-count'));
      expect(count.data, 'Niemand gekozen');
    });

    testWidgets('plannen (groepen): Daan over rotatie, keuzes als sticker, '
        '"nog een datum" en "weghalen" als stickerknop met schaduw', (
      tester,
    ) async {
      await _open(tester);
      await _toGroups(tester);
      await _tap(tester, _key('duties-plan'));

      expect(
        find.text(
          'Bij rotatie gaan de groepen om de beurt. Een vaste groep kies je '
          'zelf.',
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<StickerChoicePill>(_key('duty-plan-form-mode-rotate'))
            .selected,
        isTrue,
      );

      final add = _key('duty-plan-form-add-row');
      expect(tester.widget(add), isA<DutiesStickerButton>());
      expect(_face(tester, add).boxShadow, isNotEmpty);
      expect(tester.getSize(add).height, greaterThanOrEqualTo(44));
      expect(find.text('Nog een datum'), findsOneWidget);

      await _tap(tester, add);
      // Twee regels: elk een nummer in smalle hoofdletters en "weghalen".
      for (final index in [0, 1]) {
        final remove = _key('duty-plan-form-row-$index-remove');
        expect(tester.widget(remove), isA<DutiesStickerButton>());
        expect(_face(tester, remove).boxShadow, isNotEmpty);
      }
      final number = tester.widget<Text>(find.text('2.'));
      expect(number.style?.fontFamily, DesignType.cond().fontFamily);
      // Wie | regel 1 | regel 2.
      expect(
        _inForm<DutyPlanForm>(find.byType(StickerDivider)),
        findsNWidgets(2),
      );

      await _tap(tester, _key('duty-plan-form-row-1-remove'));
      expect(_key('duty-plan-form-row-1-remove'), findsNothing);
      expect(_key('duty-plan-form-row-0-date'), findsOneWidget);
    });

    testWidgets('een melding van de server komt uit Daans mond; een veldfout '
        'blijft een regel onder het veld', (tester) async {
      await _open(
        tester,
        setup: (http) => http.on('PATCH /teams/3/duties/assignments/120', 500, {
          'message': 'Er ging iets mis op de server.',
        }),
      );
      await _tap(tester, _key('duties-assignment-120'));
      await _tap(tester, _key('duty-edit-form-save'));

      final error = _key('duty-edit-form-error');
      expect(
        find.descendant(of: error, matching: find.byType(DaanBubble)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: error,
          matching: find.text('Er ging iets mis op de server.'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('verwijderen mislukt: het venster blijft open met de '
        'melding', (tester) async {
      await _open(
        tester,
        setup: (http) => http.on(
          'DELETE /teams/3/duties/assignments/120',
          500,
          {'message': 'Er ging iets mis op de server.'},
        ),
      );
      await _tap(tester, _key('duties-assignment-120'));
      await _tap(tester, _key('duty-edit-form-delete'));
      await _tap(tester, _key('duties-confirm-ok'));

      expect(find.text('Beurt bewerken'), findsOneWidget);
      expect(
        find.descendant(
          of: _key('duty-edit-form-error'),
          matching: find.text('Er ging iets mis op de server.'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('een veldfout onder de namen is een regel in dangerText', (
      tester,
    ) async {
      await _open(
        tester,
        setup: (http) =>
            http.routes[_index] = (_) =>
                FakeResponse(200, DutiesFixtures.multi()),
      );
      await _tap(tester, _key('duties-plan'));
      await _tap(tester, _key('duty-plan-form-save'));

      final error = _key('duty-plan-form-who-error');
      expect(
        find.descendant(of: error, matching: find.byType(DaanBubble)),
        findsNothing,
      );
      final text = tester.widget<Text>(
        find.descendant(of: error, matching: find.byType(Text)),
      );
      expect(text.data, 'Kies wie de dienst doet.');
      expect(text.style?.color, AssistjeDesign.dangerText);
    });

    testWidgets('wijzigen: Daan alleen bij een persoonsdienst; een gekozen '
        'datum in 600 met een inkt-icoon', (tester) async {
      await _open(tester);
      await _tap(tester, _key('duties-assignment-120'));
      expect(_key('duty-sheet-daan'), findsOneWidget);
      expect(
        tester.getSize(_key('duty-edit-form-save')).height,
        greaterThanOrEqualTo(52),
      );
      // Iets bestaands: "Opslaan".
      expect(
        find.descendant(
          of: _key('duty-edit-form-save'),
          matching: find.text('Opslaan'),
        ),
        findsOneWidget,
      );
      // Verwijderen wit met rode letters onderaan het venster (scherm 10).
      final delete = _key('duty-edit-form-delete');
      expect(tester.widget(delete), isA<DangerButton>());
      expect(
        find.descendant(of: delete, matching: find.text('Verwijderen')),
        findsOneWidget,
      );
      expect(
        tester.getRect(delete).top,
        greaterThan(tester.getRect(_key('duty-edit-form-save')).bottom),
      );
      await closeSheet(tester);

      await _toGroups(tester);
      await _tap(tester, _key('duties-assignment-130'));
      expect(find.text('Beurt bewerken'), findsOneWidget);
      expect(_key('duty-sheet-daan'), findsNothing);

      final date = _key('duty-edit-form-date');
      final value = tester.widget<Text>(
        find.descendant(of: date, matching: find.text('wo 14 okt')),
      );
      expect(value.style?.fontWeight, FontWeight.w600);
      final icon = tester.widget<Icon>(
        find.descendant(of: date, matching: find.byType(Icon)).first,
      );
      expect(icon.color, AssistjeDesign.ink);
    });

    testWidgets('eindtijd voor de begintijd: een regel eronder en niet '
        'opslaan; na middernacht mag wel', (tester) async {
      Future<void> open(String from, String to) async {
        final json = DutiesFixtures.groups();
        final data = json['data'] as Map<String, dynamic>;
        ((data['assignments'] as List).first as Map<String, dynamic>)
          ..['starts_at'] = from
          ..['ends_at'] = to;
        await tester.pumpWidget(const SizedBox());
        await _open(
          tester,
          setup: (http) => http.routes[_index] = (_) => FakeResponse(200, json),
        );
        await _tap(tester, _key('duties-assignment-130'));
      }

      await open('20:00', '18:00');
      expect(_key('duty-edit-form-times-error'), findsOneWidget);
      await _tap(tester, _key('duty-edit-form-save'));
      expect(_key('duty-edit-form-save'), findsOneWidget);
      await closeSheet(tester);

      await open('20:00', '00:30');
      expect(_key('duty-edit-form-times-error'), findsNothing);
    });

    testWidgets('groep: leden als witte kaart, label in smalle hoofdletters, '
        'Toevoegen 52, geen Daan boven de sheet', (tester) async {
      await _open(tester);
      await _toGroups(tester);
      await _tap(tester, _key('duties-group-add'));

      expect(_key('duty-sheet-daan'), findsNothing);
      final members = _inForm<DutyGroupForm>(_key('duties-check-list'));
      expect(
        find.descendant(of: members, matching: find.byType(StickerCheckTile)),
        findsNWidgets(2),
      );
      expect(
        find.descendant(of: members, matching: find.byType(StickerDivider)),
        findsOneWidget,
      );
      final label = tester.widget<Text>(
        _inForm<DutyGroupForm>(find.text('LEDEN')),
      );
      expect(label.style?.fontFamily, DesignType.cond().fontFamily);
      expect(label.style?.color, AssistjeDesign.ink);
      expect(
        tester.getSize(_key('duty-group-form-save')).height,
        greaterThanOrEqualTo(52),
      );
      // Een nieuwe groep: "Toevoegen", niet "Opslaan".
      expect(
        find.descendant(
          of: _key('duty-group-form-save'),
          matching: find.text('Toevoegen'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('groep opslaan zonder naam op een klein toestel: het veld komt '
        'in beeld', (tester) async {
      await _open(tester);
      await _toGroups(tester);
      await _tap(tester, _key('duties-group-add'));
      tester.view.physicalSize = const Size(375 * 3, 300 * 3);
      await tester.pumpAndSettle();
      await _tap(tester, _key('duty-group-form-save'));
      final message = find.text('Geef de groep een naam.');
      expect(message.hitTestable(), findsOneWidget);
    });

    testWidgets('groep zonder mensen in de pool: Daan zegt het', (
      tester,
    ) async {
      await _open(
        tester,
        setup: (http) => http.routes[_index] = (r) {
          final response = _byType(r);
          final data =
              (response.body! as Map<String, dynamic>)['data']
                  as Map<String, dynamic>;
          data['all_people'] = <Object>[];
          return response;
        },
      );
      await _toGroups(tester);
      await _tap(tester, _key('duties-group-add'));

      final none = _key('duty-group-form-no-people');
      expect(tester.widget(none), isA<DutiesDaan>());
      expect(
        find.descendant(
          of: none,
          matching: find.text('Niemand in de pool van deze dienst.'),
        ),
        findsOneWidget,
      );
      expect(_key('duties-check-list'), findsNothing);
    });
  });
}
