import 'package:assistje/core/router/app_router.dart';
import 'package:assistje/core/router/app_routes.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/agenda/data/models/agenda_models.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_add_event_button.dart';
import 'package:assistje/features/agenda/presentation/widgets/agenda_b4.dart';
import 'package:assistje/features/duties/presentation/widgets/duties_ui.dart';
import 'package:assistje/features/savings/presentation/widgets/savings_grid.dart';
import 'package:assistje/features/training_teams/presentation/widgets/training_teams_ui.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../helpers/api_fixtures.dart';
import '../../helpers/shell.dart';
import 'widget_harness.dart';

/// Een knop met een eigen voorleeslabel gooit met `excludeSemantics` ook de
/// tikactie van zijn `GestureDetector` weg. Hier staat vast dat VoiceOver en
/// TalkBack hem toch kunnen bedienen, als eigen knoop, ook in een tikbare
/// kaart.
void main() {
  /// Pompt [child] in een tikbare kaart met een eigen tekst.
  Future<void> pumpInCard(
    WidgetTester tester,
    Widget child, {
    required bool dark,
    required VoidCallback onCard,
  }) => pumpThemed(
    tester,
    Center(
      child: AppCard(
        onTap: onCard,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [const Text('De kaart'), child],
        ),
      ),
    ),
    dark: dark,
  );

  /// De knop met precies [label]: een eigen knoop met een tikactie die alleen
  /// hem uitvoert, niet de kaart eromheen.
  Future<void> expectTappable(
    WidgetTester tester,
    Widget Function(VoidCallback? onTap) build, {
    required String label,
    required bool dark,
    bool checkDisabled = true,
  }) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    var cardTaps = 0;
    await pumpInCard(
      tester,
      build(() => taps++),
      dark: dark,
      onCard: () => cardTaps++,
    );

    final node = find.semantics.byLabel(label);
    expect(node, findsOne);
    expect(node, isSemantics(isButton: true, hasTapAction: true));
    tester.semantics.tap(node);
    await tester.pump();
    expect(taps, 1);
    expect(cardTaps, 0);

    tester.semantics.tap(find.semantics.byLabel('De kaart'));
    await tester.pump();
    expect(taps, 1);
    expect(cardTaps, 1);

    if (checkDisabled) {
      await pumpInCard(tester, build(null), dark: dark, onCard: () {});
      await tester.pumpAndSettle();
      expect(
        find.semantics.byLabel(label),
        isSemantics(hasTapAction: false),
        reason: 'uitgeschakeld: geen actie',
      );
    }
    semantics.dispose();
  }

  testBothThemes('StickerIconButton', (tester, dark) async {
    await expectTappable(
      tester,
      (onTap) => StickerIconButton(
        label: 'Meldingen',
        icon: const Icon(Icons.notifications),
        onTap: onTap,
      ),
      label: 'Meldingen',
      dark: dark,
    );
  });

  testWidgets('StickerIconButton: dezelfde haptiek als een tik', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pumpThemed(
      tester,
      Center(
        child: StickerIconButton(
          label: 'Meldingen',
          icon: const Icon(Icons.notifications),
          onTap: () {},
        ),
      ),
      dark: false,
    );
    await tester.tap(find.byType(StickerIconButton));
    await tester.pumpAndSettle();
    final byTouch = haptics.length;
    tester.semantics.tap(find.semantics.byLabel('Meldingen'));
    await tester.pumpAndSettle();
    expect(byTouch, greaterThan(0));
    expect(haptics, hasLength(2 * byTouch));
    semantics.dispose();
  });

  testBothThemes('Podium: een tikbare plek', (tester, dark) async {
    await expectTappable(
      tester,
      (onTap) => Podium(
        first: PodiumPlace(
          name: 'Sem',
          initials: 'SW',
          value: '14',
          label: 'Topscorer',
          onTap: onTap,
        ),
      ),
      label: 'Sem, 14, Topscorer',
      dark: dark,
    );
    // Niet tikbaar: ook geen knop.
    final semantics = tester.ensureSemantics();
    await tester.pumpAndSettle();
    expect(
      find.semantics.byLabel('Sem, 14, Topscorer'),
      isSemantics(isButton: false, hasTapAction: false),
    );
    semantics.dispose();
  });

  testWidgets('AppOptionPicker als filterknop (licht): opent de sheet', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var cardTaps = 0;
    Widget picker({required bool enabled}) => AppOptionPicker<int>(
      icon: PhosphorIconsBold.calendar,
      buttonLabel: 'Periode: Heel seizoen',
      chipLabel: 'Heel seizoen',
      sheetTitle: 'Periode',
      options: const [
        AppPickerOption(value: 1, label: 'Najaar', key: Key('najaar')),
      ],
      selected: null,
      onSelected: (_) {},
      enabled: enabled,
    );
    final node = find.semantics.byLabel('Periode: Heel seizoen');

    await pumpInCard(
      tester,
      picker(enabled: false),
      dark: false,
      onCard: () => cardTaps++,
    );
    expect(node, isSemantics(isButton: true, hasTapAction: false));

    await pumpInCard(
      tester,
      picker(enabled: true),
      dark: false,
      onCard: () => cardTaps++,
    );
    await tester.pumpAndSettle();
    expect(node, isSemantics(isButton: true, hasTapAction: true));
    tester.semantics.tap(node);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('najaar')), findsOneWidget);
    expect(cardTaps, 0);
    semantics.dispose();
  });

  testBothThemes('DutiesStickerButton', (tester, dark) async {
    await expectTappable(
      tester,
      (onTap) => DutiesStickerButton(
        label: 'Verwijderen',
        onTap: onTap,
        child: const Icon(Icons.delete),
      ),
      label: 'Verwijderen',
      dark: dark,
    );
  });

  testBothThemes('SavingsCell', (tester, dark) async {
    await expectTappable(
      tester,
      (onTap) => SavingsCell(
        paid: false,
        pending: false,
        semanticLabel: 'Sam nov betaald',
        onTap: onTap,
      ),
      label: 'Sam nov betaald',
      dark: dark,
    );
  });

  testBothThemes('StepButton', (tester, dark) async {
    await expectTappable(
      tester,
      (onTap) => StepButton(
        icon: PhosphorIconsBold.plus,
        semanticLabel: 'Punt erbij',
        onPressed: onTap,
      ),
      label: 'Punt erbij',
      dark: dark,
    );
  });

  testBothThemes('StickerAddButton', (tester, dark) async {
    await expectTappable(
      tester,
      (onTap) => StickerAddButton(label: 'Toevoegen', onTap: onTap!),
      label: 'Toevoegen',
      dark: dark,
      checkDisabled: false,
    );
  });

  testBothThemes('B4RsvpDots: kiezen, maar niet de kaart openen', (
    tester,
    dark,
  ) async {
    final semantics = tester.ensureSemantics();
    final picked = <AttendanceStatus>[];
    var cardTaps = 0;
    Widget dots({required bool interactive}) => Localizations.override(
      context: tester.element(find.byType(Scaffold)),
      locale: const Locale('nl'),
      delegates: const [AppLocalizations.delegate],
      child: B4RsvpDots(
        options: const [AttendanceStatus.present, AttendanceStatus.absent],
        selected: null,
        interactive: (_) => interactive,
        onPick: picked.add,
      ),
    );
    await pumpThemed(tester, const SizedBox(), dark: dark);
    await pumpInCard(
      tester,
      dots(interactive: true),
      dark: dark,
      onCard: () => cardTaps++,
    );
    await tester.pumpAndSettle();
    final absent = find.semantics.byPredicate(
      (n) =>
          n.getSemanticsData().flagsCollection.isButton &&
          n.label != 'De kaart',
    );
    expect(absent, findsNWidgets(2));
    tester.semantics.tap(absent.last);
    await tester.pumpAndSettle();
    expect(picked, [AttendanceStatus.absent]);
    expect(cardTaps, 0);
    semantics.dispose();
  });

  testWidgets('tabbalk: een tab is te activeren', (tester) async {
    final semantics = tester.ensureSemantics();
    final (container, _) = await pumpSignedIn(
      tester,
      teams: [ApiFixtures.membership()],
    );
    final more = find.semantics.byLabel('Meer');
    expect(more, isSemantics(isButton: true, hasTapAction: true));
    tester.semantics.tap(more);
    await tester.pumpAndSettle();
    expect(container.read(routerProvider).state.uri.path, AppRoutes.more);
    semantics.dispose();
  });
}
