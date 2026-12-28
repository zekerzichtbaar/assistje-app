import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/shell/floating_pills.dart';
import 'package:assistje/core/shell/shell_bar.dart';
import 'package:assistje/core/theme/app_theme.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../features/agreements/agreements_fixtures.dart';
import '../../features/feedback/feedback_fixtures.dart';
import '../../features/messages/messages_fixtures.dart';
import '../../features/player_management/pm_fixtures.dart';
import '../../features/savings/savings_fixtures.dart';
import '../../features/settings/settings_fixtures.dart';
import '../../helpers/api_fixtures.dart';
import '../../helpers/fake_http_adapter.dart';
import '../../helpers/pump.dart';
import '../../helpers/shell.dart';
import '../widgets/widget_harness.dart';

Future<void> _pill(WidgetTester tester, ActionsPill pill) => tester.pumpWidget(
  MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: AppTheme.light(testTeamHex),
    home: Scaffold(body: Center(child: pill)),
  ),
);

final _trainer = ApiFixtures.membership(
  role: 'trainer',
  abilities: const ['lineup', 'training_points', 'fines'],
  features: const {'savings': true, 'messages': true, 'agreements': true},
);

/// Scherm 10: toevoegen gaat overal op één manier. Het groene ronde plusje
/// (naast een kop, of in de balk als het scherm geen kop heeft); de brede
/// groene knop met plus en woord alleen voor de hoofdtaak van een scherm.
void main() {
  group('balk', () {
    testWidgets('één toevoegactie: het groene ronde plusje, dat meteen '
        'toevoegt', (tester) async {
      var tapped = 0;
      await _pill(
        tester,
        ActionsPill(
          onTap: () => tapped++,
          single: ShellAction(
            key: const ValueKey('add-it'),
            icon: PhosphorIconsBold.plus,
            label: 'Nieuwe pot',
            add: true,
            onTap: () {},
          ),
        ),
      );
      final add = find.byKey(const ValueKey('add-it'));
      expect(tester.widget(add), isA<StickerAddButton>());
      expect(
        find.descendant(
          of: find.byKey(const Key('shell-actions')),
          matching: add,
        ),
        findsOneWidget,
      );
      expect(find.byType(StickerIconButton), findsNothing);
      expect(find.bySemanticsLabel('Nieuwe pot'), findsOneWidget);
      expect(tester.getSize(add), const Size(44, 44));

      await tester.tap(find.byKey(const Key('shell-actions')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tapped, 1);
    });

    testWidgets('uitgeschakeld: half doorzichtig, tikken doet niets', (
      tester,
    ) async {
      var tapped = 0;
      await _pill(
        tester,
        ActionsPill(
          onTap: () => tapped++,
          single: const ShellAction(
            key: ValueKey('add-it'),
            icon: PhosphorIconsBold.plus,
            label: 'Nieuwe pot',
            add: true,
            onTap: null,
          ),
        ),
      );
      expect(
        tester.widget<StickerAddButton>(find.byType(StickerAddButton)).onTap,
        isNull,
      );
      await tester.tap(find.byKey(const Key('shell-actions')));
      await tester.pump();
      expect(tapped, 0);
    });

    testWidgets('een gewone actie blijft de witte knop met zijn icoon', (
      tester,
    ) async {
      await _pill(
        tester,
        ActionsPill(
          onTap: () {},
          single: ShellAction(
            key: const ValueKey('share'),
            icon: PhosphorIconsBold.shareNetwork,
            label: 'Delen',
            onTap: () {},
          ),
        ),
      );
      expect(find.byType(StickerAddButton), findsNothing);
      expect(find.byType(StickerIconButton), findsOneWidget);
    });
  });

  group('schermen', () {
    for (final (path, key, setup) in [
      (
        '/savings',
        'savings-new',
        (FakeHttpAdapter h) => h.on(
          'GET /teams/3/savings',
          200,
          SavingsFixtures.overview(canManage: true),
        ),
      ),
      (
        '/agreements',
        'agreements-add',
        (FakeHttpAdapter h) => h.on(
          'GET /teams/3/agreements',
          200,
          AgreementsFixtures.overview(canManage: true),
        ),
      ),
      (
        '/players',
        'pm-add',
        (FakeHttpAdapter h) =>
            h.on('GET /teams/3/players', 200, PmFixtures.overview()),
      ),
      (
        '/settings?tab=types',
        'settings-duty-add',
        (FakeHttpAdapter h) =>
            h.on('GET /teams/3/settings', 200, SettingsFixtures.response()),
      ),
    ]) {
      testWidgets('$path: toevoegen is het groene plusje in de balk', (
        tester,
      ) async {
        final (container, _) = await pumpSignedIn(
          tester,
          teams: [_trainer],
          setup: setup,
        );
        container.read(routerProvider).go(path);
        await pumpUntilFound(tester, find.byKey(ValueKey(key)));
        expect(
          tester.widget(find.byKey(ValueKey(key))),
          isA<StickerAddButton>(),
        );
      });
    }

    for (final (path, key, setup) in [
      (
        '/messages',
        'messages-compose',
        (FakeHttpAdapter h) =>
            h.on('GET /teams/3/messages', 200, MessagesFixtures.overview()),
      ),
      (
        '/feedback',
        'feedback-create',
        (FakeHttpAdapter h) =>
            h.on('GET /teams/3/feedback', 200, FeedbackFixtures.list()),
      ),
    ]) {
      testWidgets('$path: de hoofdtaak is een brede groene knop met plus', (
        tester,
      ) async {
        final (container, _) = await pumpSignedIn(
          tester,
          teams: [_trainer],
          setup: setup,
        );
        container.read(routerProvider).go(path);
        await pumpUntilFound(tester, find.byKey(ValueKey(key)));
        final button = find.byKey(ValueKey(key));
        expect(
          find.descendant(of: button, matching: find.byType(PrimaryButton)),
          findsOneWidget,
        );
        final plus = find.descendant(
          of: button,
          matching: find.byWidgetPredicate(
            (w) => w is Icon && w.icon == PhosphorIconsBold.plus,
          ),
        );
        expect(plus, findsOneWidget);
        expect(tester.getSize(button).height, greaterThanOrEqualTo(52));
      });
    }
  });
}
