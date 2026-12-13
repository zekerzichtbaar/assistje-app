import 'dart:async';

import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/theme/theme_providers.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/fines/presentation/widgets/fine_form_sheet.dart';
import 'package:assistje/features/fines/presentation/widgets/fines_ui.dart';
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

/// Start ingelogd als [membership] en opent `/fines`.
Future<(ProviderContainer, FakeHttpAdapter)> _open(
  WidgetTester tester, {
  Map<String, dynamic>? membership,
  void Function(FakeHttpAdapter http)? setup,
}) async {
  final asTreasurer = membership == null;
  final (container, backend) = await pumpSignedIn(
    tester,
    teams: [membership ?? _treasurer],
    setup: (http) {
      http.on(
        _overview,
        200,
        asTreasurer
            ? FinesFixtures.treasurerOverview()
            : FinesFixtures.overview(),
      );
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

/// Opent "Beheer" (het ⋯ in de topbar) en daarin [action].
Future<void> _manage(WidgetTester tester, [String? action]) async {
  await tester.tap(find.byKey(const Key('shell-actions')));
  await tester.pumpAndSettle();
  if (action != null) await _tap(tester, _key(action));
}

/// Sluit de bovenste sheet via de backdrop.
Future<void> _closeSheet(WidgetTester tester) async {
  await tester.tapAt(const Offset(20, 20));
  await tester.pumpAndSettle();
}

Finder _key(String key) => find.byKey(ValueKey(key));

/// De stijl van de tekst in [finder] (een `Text` of iets met één `Text`).
TextStyle _style(WidgetTester tester, Finder finder) {
  final text = tester.widget(finder) is Text
      ? finder
      : find.descendant(of: finder, matching: find.byType(Text)).first;
  return tester.widget<Text>(text).style!;
}

/// De harde schaduw onder een [AppCard] (leeg = geen schaduw).
List<BoxShadow> _shadow(WidgetTester tester, Finder card) {
  final box = tester.widget<AnimatedContainer>(
    find.descendant(of: card, matching: find.byType(AnimatedContainer)).first,
  );
  return (box.decoration! as BoxDecoration).boxShadow ?? const [];
}

/// Het vlak van een [StickerChoicePill].
BoxDecoration _pill(WidgetTester tester, Finder pill) =>
    tester
            .widget<AnimatedContainer>(
              find.descendant(
                of: pill,
                matching: find.byType(AnimatedContainer),
              ),
            )
            .decoration!
        as BoxDecoration;

/// Een veldlabel van het bord: cond 12 in hoofdletters, inkt.
void _expectBoardLabel(WidgetTester tester, String text) {
  final style = _style(tester, find.text(text));
  expect(style.fontFamily, 'ArchivoNarrow', reason: text);
  expect(style.fontSize, 12, reason: text);
  expect(style.color, AssistjeDesign.ink, reason: text);
}

void main() {
  group('boete-sheets (licht)', () {
    testWidgets('uitdelen: Daan boven de sheet, labels cond, stippellijnen, '
        'fouten in schuld-inkt en uit Daans mond', (tester) async {
      await _open(
        tester,
        setup: (http) => http.on('POST /teams/3/fines', 422, {
          'message': 'Periode is afgesloten.',
        }),
      );
      await _tap(tester, _key('fines-give'));

      // De uitleg komt van Daan, boven de sheet; niet nog eens erin.
      final daan = _key('fine-form-daan');
      expect(daan, findsOneWidget);
      expect(
        find.descendant(
          of: daan,
          matching: find.text(
            'Nieuwe boetes komen altijd in de lopende periode.',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.text('Nieuwe boetes komen altijd in de lopende periode.'),
        findsOneWidget,
      );

      for (final label in ['WIE', 'SOORT', 'BEDRAG (€)']) {
        _expectBoardLabel(tester, label);
      }
      _expectBoardLabel(tester, 'OMSCHRIJVING (OPTIONEEL)');
      expect(find.text('Wie'), findsNothing);
      // Wie / soort / bedrag: gescheiden door stippellijnen.
      expect(
        find.descendant(
          of: find.byType(FineForm),
          matching: find.byType(StickerDivider),
        ),
        findsNWidgets(2),
      );
      // De hoofdactie in de clubkleur.
      expect(tester.widget(_key('fine-form-submit')), isA<PrimaryButton>());

      // Leeg versturen: de veldfouten in de rode inkt van de boetepot.
      await _tap(tester, _key('fine-form-submit'));
      for (final key in ['fine-form-no-person', 'fine-form-no-type']) {
        final style = _style(tester, _key(key));
        expect(style.color, finesOwedInk, reason: key);
        expect(style.color, isNot(StatusColors.red600));
      }

      // Een fout van de server zegt Daan, bovenin de sheet.
      await _tap(tester, _key('fine-form-everyone'));
      await _tap(tester, _key('fine-form-type-31'));
      await _tap(tester, _key('fine-form-submit'));
      expect(
        find.descendant(
          of: _key('fine-form-error'),
          matching: find.byType(DaanBubble),
        ),
        findsOneWidget,
      );
      expect(find.text('Periode is afgesloten.'), findsOneWidget);
    });

    testWidgets('persoon (penningmeester): kop met avatar en roze open-pil, '
        'boetes in één tikbare kaart met schaduw', (tester) async {
      await _open(
        tester,
        setup: (http) =>
            http.on(_player17, 200, FinesFixtures.player(canManage: true)),
      );
      await _tap(tester, _key('fines-row-p17'));

      final sheet = _key('person-fines-sheet');
      final avatar = tester.widget<AppAvatar>(
        find.descendant(of: sheet, matching: find.byType(AppAvatar)),
      );
      expect(avatar.size, 48);
      expect(avatar.ring, AssistjeDesign.ink);
      expect(avatar.ringWidth, AssistjeDesign.stickerBorder);

      // Het totaal in Archivo Black; krimpt in plaats van af te breken.
      final total = _style(tester, _key('person-fines-total'));
      expect(total.fontFamily, 'ArchivoBlack');
      expect(total.fontSize, 26);
      expect(
        find.ancestor(
          of: _key('person-fines-total'),
          matching: find.byType(FittedBox),
        ),
        findsOneWidget,
      );

      // Wat open staat: roze met rode letters, nooit vol rood.
      final open = tester.widget<Container>(
        find.descendant(
          of: _key('person-fines-open'),
          matching: find.byType(Container),
        ),
      );
      final openBox = open.decoration! as BoxDecoration;
      expect(openBox.color, AssistjeDesign.chosenAbsent);
      expect((openBox.border! as Border).top.color, AssistjeDesign.ink);
      final openText = _style(tester, _key('person-fines-open'));
      expect(openText.color, finesOwedInk);
      expect(openText.fontFamily, 'ArchivoNarrow');

      // De boetes: één kaart, tikbaar (penningmeester) en dus met schaduw.
      final list = _key('person-fines-list');
      expect(tester.widget<AppCard>(list).lifted, isTrue);
      expect(_shadow(tester, list), isNotEmpty);
      expect(
        find.descendant(of: list, matching: _key('fine-501')),
        findsOneWidget,
      );
      expect(tester.widget(_key('fine-501')), isA<InkWell>());

      // De status als pil van de boetepot: open roze, rode letters.
      final badge = find.descendant(
        of: list,
        matching: find.byType(FineStatusBadge),
      );
      final badgeBox =
          tester
                  .widget<Container>(
                    find.descendant(
                      of: badge,
                      matching: find.byType(Container),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(badgeBox.color, AssistjeDesign.chosenAbsent);
      expect(_style(tester, badge).color, finesOwedInk);

      // Het bedrag in Archivo Black.
      final amount = find.descendant(
        of: _key('fine-501'),
        matching: find.byWidgetPredicate(
          (w) => w is Text && w.style?.fontFamily == 'ArchivoBlack',
        ),
      );
      expect(amount, findsOneWidget);
    });

    testWidgets('persoon (speler): de kaart informeert alleen, dus zonder '
        'schaduw en niet tikbaar', (tester) async {
      await _open(
        tester,
        membership: _player,
        setup: (http) => http.on(_player17, 200, FinesFixtures.player()),
      );
      await _tap(tester, _key('fines-row-p17'));

      final list = _key('person-fines-list');
      expect(tester.widget<AppCard>(list).lifted, isFalse);
      expect(_shadow(tester, list), isEmpty);
      expect(
        find.descendant(of: list, matching: find.byType(InkWell)),
        findsNothing,
      );
      expect(_key('fine-501'), findsOneWidget);
    });

    testWidgets('persoon zonder boetes: Daan zegt het', (tester) async {
      await _open(
        tester,
        membership: _player,
        setup: (http) =>
            http.on(_player17, 200, FinesFixtures.player(fines: const [])),
      );
      await _tap(tester, _key('fines-row-p17'));

      expect(
        find.descendant(
          of: _key('person-fines-empty'),
          matching: find.byType(DaanBubble),
        ),
        findsOneWidget,
      );
      expect(find.text('Geen boetes in deze periode.'), findsOneWidget);
      expect(_key('person-fines-list'), findsNothing);
    });

    testWidgets('boete bewerken: status in de tint van de status, labels '
        'cond', (tester) async {
      await _open(
        tester,
        setup: (http) =>
            http.on(_player17, 200, FinesFixtures.player(canManage: true)),
      );
      await _tap(tester, _key('fines-row-p17'));
      await _tap(tester, _key('fine-501'));

      expect(
        _style(tester, _key('fine-edit-type')).fontWeight,
        FontWeight.w800,
      );
      _expectBoardLabel(tester, 'STATUS');
      _expectBoardLabel(tester, 'BEDRAG (€)');

      // Open gekozen: roze met rode letters, nooit vol rood.
      final open = _key('fine-status-open');
      expect(_pill(tester, open).color, AssistjeDesign.chosenAbsent);
      expect(_pill(tester, open).boxShadow, isEmpty);
      expect(_style(tester, open).color, finesOwedInk);

      // Betaald kiezen: lichtgroen met groene letters.
      await _tap(tester, _key('fine-status-paid'));
      final paid = _key('fine-status-paid');
      expect(_pill(tester, paid).color, AssistjeDesign.chosenPresent);
      expect(_style(tester, paid).color, finesGainInk);
      expect(_pill(tester, paid).boxShadow, isEmpty);
      expect(_pill(tester, open).boxShadow, isNotEmpty);
    });

    testWidgets('potboeking: datum als invoerveld, verwijderen als '
        'danger-sticker', (tester) async {
      await _open(tester);
      await _tap(tester, _key('pot-line-entry-12'));

      for (final label in ['BEDRAG (€)', 'OMSCHRIJVING', 'DATUM']) {
        _expectBoardLabel(tester, label);
      }
      final date = _key('pot-form-date');
      final field = tester.widget<Material>(
        find.descendant(of: date, matching: find.byType(Material)).first,
      );
      final t = AssistjeTokens.of(tester.element(date));
      expect(field.color, t.raised);
      final shape = field.shape! as RoundedRectangleBorder;
      expect(shape.side.color, AssistjeDesign.ink);
      expect(shape.borderRadius, BorderRadius.circular(14));
      expect(tester.getSize(date).height, greaterThanOrEqualTo(44));
      expect(
        find.descendant(
          of: date,
          matching: find.byWidgetPredicate(
            (w) => w is Glyph && w.name == GlyphName.agenda,
          ),
        ),
        findsOneWidget,
      );
      expect(tester.widget(_key('pot-form-delete')), isA<DangerButton>());
      expect(
        find.descendant(
          of: find.byType(AppSheet),
          matching: find.byType(StickerDivider),
        ),
        findsOneWidget,
      );
    });

    testWidgets('boetes beheren: soorten als stickerlijst met schakelaar, '
        'Daan legt uit', (tester) async {
      await _open(tester);
      await _manage(tester, 'fines-manage-types');

      final title = _style(tester, find.text('AUTOMATISCH'));
      expect(title.fontFamily, 'ArchivoNarrow');
      expect(title.fontSize, 14);
      expect(title.color, AssistjeDesign.ink);
      expect(_style(tester, find.text('ZELF UITDELEN')).fontSize, 14);

      expect(
        find.descendant(
          of: _key('fine-types-note'),
          matching: find.byType(DaanBubble),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('Geblesseerde spelers krijgen'),
        findsOneWidget,
      );

      // Twee lijsten (automatisch, zelf), elk een witte kaart met inkrand
      // zonder schaduw; de rijen erin.
      final cards = find.byType(FinesInfoCard);
      expect(cards, findsNWidgets(2));
      for (final card in [cards.first, cards.last]) {
        final appCard = find.descendant(
          of: card,
          matching: find.byType(AppCard),
        );
        expect(tester.widget<AppCard>(appCard).lifted, isFalse);
        expect(_shadow(tester, appCard), isEmpty);
      }
      expect(
        find.ancestor(
          of: _key('fine-type-31'),
          matching: find.byType(FinesInfoCard),
        ),
        findsOneWidget,
      );
      expect(tester.widget(_key('fine-type-toggle-31')), isA<StickerSwitch>());
      // Toevoegen is een witte stickerknop.
      expect(tester.widget(_key('fine-types-add')), isA<SecondaryButton>());
    });

    testWidgets('periode hernoemen: label cond, Daan legt uit', (tester) async {
      await _open(tester);
      await _manage(tester, 'fines-manage-rename');

      _expectBoardLabel(tester, 'NAAM VAN DEZE PERIODE');
      final note = _key('period-form-note');
      expect(
        find.descendant(of: note, matching: find.byType(DaanBubble)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: note,
          matching: find.text(
            'De boetes blijven staan waar ze staan; alleen de naam verandert.',
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Beheer: tikbare stickerrijen met schaduw, tekening links, '
        'Figtree 700 en een tikvlak van minstens 44', (tester) async {
      await _open(tester);
      await _manage(tester);

      for (final key in [
        'fines-manage-types',
        'fines-manage-rename',
        'fines-manage-new-period',
      ]) {
        final card = find.descendant(
          of: _key(key),
          matching: find.byType(AppCard),
        );
        final appCard = tester.widget<AppCard>(card);
        expect(appCard.onTap, isNotNull, reason: key);
        expect(appCard.lifted, isTrue, reason: key);
        expect(appCard.radius, AssistjeDesign.buttonRadius, reason: key);
        expect(
          _shadow(tester, card).single.offset,
          const Offset(4, 4),
          reason: key,
        );
        expect(tester.getSize(card).height, greaterThanOrEqualTo(44));
      }
      final label = _style(tester, find.text('Boetes beheren'));
      expect(label.fontSize, 16);
      expect(label.fontWeight, FontWeight.w700);

      // De tekening staat links van het label.
      final coins = find.descendant(
        of: _key('fines-manage-types'),
        matching: find.byWidgetPredicate(
          (w) => w is Glyph && w.name == GlyphName.coins,
        ),
      );
      expect(
        tester.getRect(coins).right,
        lessThan(tester.getRect(find.text('Boetes beheren')).left),
      );
      expect(
        find.descendant(
          of: _key('fines-manage-new-period'),
          matching: find.byWidgetPredicate(
            (w) => w is Glyph && w.name == GlyphName.calendarPlus,
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('donker: de oude vorm', (tester) async {
      final (container, _) = await _open(
        tester,
        setup: (http) =>
            http.on(_player17, 200, FinesFixtures.player(canManage: true)),
      );
      await container.read(themeModeProvider.notifier).set(ThemeMode.dark);
      await tester.pumpAndSettle();

      // Uitdelen: geen Daan, de uitleg en gewone labels in de sheet.
      await _tap(tester, _key('fines-give'));
      expect(_key('fine-form-daan'), findsNothing);
      expect(
        find.text('Nieuwe boetes komen altijd in de lopende periode.'),
        findsOneWidget,
      );
      expect(find.text('Wie'), findsOneWidget);
      expect(find.text('WIE'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(FineForm),
          matching: find.byType(StickerDivider),
        ),
        findsNothing,
      );
      await _tap(tester, _key('fine-form-submit'));
      expect(
        _style(tester, _key('fine-form-no-person')).color,
        StatusColors.red600,
      );
      await _closeSheet(tester);

      // Persoon: losse tegels, geen kaart.
      await _tap(tester, _key('fines-row-p17'));
      expect(_key('person-fines-list'), findsNothing);
      expect(_key('person-fines-open'), findsNothing);
      expect(tester.widget<AppCard>(_key('fine-501')).onTap, isNotNull);
      expect(
        _style(tester, _key('person-fines-total')).fontFamily,
        isNot('ArchivoBlack'),
      );
      await _closeSheet(tester);

      // Beheer: kale rijen zonder sticker.
      await _manage(tester);
      expect(
        find.descendant(
          of: _key('fines-manage-types'),
          matching: find.byType(AppCard),
        ),
        findsNothing,
      );
      await _tap(tester, _key('fines-manage-types'));
      expect(find.byType(FinesInfoCard), findsNothing);
      expect(_key('fine-types-note'), findsNothing);
      expect(tester.widget(_key('fine-types-add')), isA<TextButton>());
      expect(find.text('AUTOMATISCH'), findsOneWidget);
      await _closeSheet(tester);

      await container.read(themeModeProvider.notifier).set(ThemeMode.light);
      await tester.pumpAndSettle();
    });
  });
}
