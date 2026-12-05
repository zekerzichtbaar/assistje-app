import 'package:assistje/core/theme/assistje_design.dart';
import 'package:assistje/core/theme/assistje_tokens.dart';
import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import 'widget_harness.dart';

/// De gedeelde widgets in de nieuwe stijl: knoppen (`lib/buttonStyles.ts`),
/// bevestigsheet (`Confirm.tsx`), lege staat (`EmptyState.tsx`) en de
/// presentator (`Presenter.tsx`).
void main() {
  BoxDecoration boxOf(WidgetTester tester, String label) {
    final box = tester.widget<AnimatedContainer>(
      find.ancestor(
        of: find.text(label),
        matching: find.byType(AnimatedContainer),
      ),
    );
    return box.decoration! as BoxDecoration;
  }

  group('knoppen', () {
    testWidgets('danger: wit met rode letters en inkrand, nooit vol rood', (
      tester,
    ) async {
      var taps = 0;
      await pumpThemed(
        tester,
        Center(
          child: DangerButton(label: 'Verwijderen', onPressed: () => taps++),
        ),
        dark: false,
        design: AppDesign.next,
      );
      final box = boxOf(tester, 'Verwijderen');
      expect(box.color, Colors.white);
      expect((box.border! as Border).top.color, AssistjeDesign.ink);
      expect((box.border! as Border).top.width, 2);
      expect(box.boxShadow, isNotEmpty);
      final text = tester.widget<Text>(find.text('Verwijderen'));
      expect(text.style!.color, AssistjeDesign.dangerText);
      expect(text.style!.fontWeight, FontWeight.w700);

      await tester.tap(find.text('Verwijderen'));
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('danger in donker: oppervlak, dunne rand, zachtrood', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        Center(
          child: DangerButton(label: 'Weg', onPressed: () {}),
        ),
        dark: true,
        design: AppDesign.next,
      );
      final t = AssistjeTokens.of(tester.element(find.text('Weg')));
      final box = boxOf(tester, 'Weg');
      expect(box.color, t.surface);
      expect((box.border! as Border).top.color, t.line);
      expect(box.boxShadow, isEmpty);
      final text = tester.widget<Text>(find.text('Weg'));
      expect(text.style!.color, AssistjeDesign.dangerTextDark);
    });

    testWidgets('sm: h-9 en text-sm, md: h-11 en 15 px', (tester) async {
      await pumpThemed(
        tester,
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PrimaryButton(
                label: 'Klein',
                size: AppButtonSize.sm,
                onPressed: () {},
              ),
              SecondaryButton(label: 'Groot', onPressed: () {}),
            ],
          ),
        ),
        dark: false,
        design: AppDesign.next,
      );
      // Zichtbaar h-9; het tikvlak eromheen blijft 44 pt.
      expect(
        tester
            .getSize(
              find.ancestor(
                of: find.text('Klein'),
                matching: find.byType(AnimatedContainer),
              ),
            )
            .height,
        moreOrLessEquals(36),
      );
      expect(
        tester.getSize(find.byType(PrimaryButton)).height,
        moreOrLessEquals(44),
      );
      expect(tester.widget<Text>(find.text('Klein')).style!.fontSize, 14);
      expect(
        tester.getSize(find.byType(SecondaryButton)).height,
        moreOrLessEquals(44),
      );
      expect(tester.widget<Text>(find.text('Groot')).style!.fontSize, 15);
      // Secondary is wit met inkt in de nieuwe stijl.
      expect(boxOf(tester, 'Groot').color, Colors.white);
      expect(
        tester.widget<Text>(find.text('Groot')).style!.color,
        AssistjeDesign.ink,
      );
    });

    testWidgets('ghost: geen sticker (geen rand, geen schaduw)', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        Center(
          child: GhostButton(label: 'Later', onPressed: () {}),
        ),
        dark: false,
        design: AppDesign.next,
      );
      final box = boxOf(tester, 'Later');
      expect(box.border, isNull);
      expect(box.boxShadow, isEmpty);
    });

    testWidgets('danger klassiek: witte pill met rode letters', (tester) async {
      await pumpThemed(
        tester,
        Center(
          child: DangerButton(label: 'Weg', onPressed: () {}),
        ),
        dark: false,
      );
      expect(
        tester.widget<Text>(find.text('Weg')).style!.color,
        StatusColors.red700,
      );
    });
  });

  group('bevestigsheet', () {
    /// Pompt een knop die de vraag stelt, tikt erop en geeft een getter
    /// voor het antwoord terug.
    Future<bool? Function()> ask(
      WidgetTester tester, {
      required bool destructive,
    }) async {
      bool? result;
      await pumpThemed(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showConfirmDialog(
                context,
                title: 'Speler verwijderen?',
                message: 'Dit kan niet ongedaan worden gemaakt.',
                confirmLabel: 'Verwijderen',
                cancelLabel: 'Annuleren',
                destructive: destructive,
                confirmKey: const Key('ok'),
                cancelKey: const Key('cancel'),
              );
            },
            child: const Text('open'),
          ),
        ),
        dark: false,
        design: AppDesign.next,
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return () => result;
    }

    testWidgets('een sheet met een dangerknop; bevestigen geeft true', (
      tester,
    ) async {
      final result = await ask(tester, destructive: true);

      expect(find.byType(AppSheet), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Speler verwijderen?'), findsOneWidget);
      expect(
        find.text('Dit kan niet ongedaan worden gemaakt.'),
        findsOneWidget,
      );
      expect(find.byType(DangerButton), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Verwijderen')).style!.color,
        AssistjeDesign.dangerText,
      );

      await tester.tap(find.byKey(const Key('ok')));
      await tester.pumpAndSettle();
      expect(result(), isTrue);
      expect(find.byType(AppSheet), findsNothing);
    });

    testWidgets('niet destructief: primary; Annuleren geeft false', (
      tester,
    ) async {
      final result = await ask(tester, destructive: false);
      expect(find.byType(PrimaryButton), findsOneWidget);
      expect(find.byType(DangerButton), findsNothing);

      await tester.tap(find.byKey(const Key('cancel')));
      await tester.pumpAndSettle();
      expect(result(), isFalse);
      expect(find.byType(AppSheet), findsNothing);
    });
  });

  group('lege staat', () {
    testWidgets('nieuwe stijl: de getekende versie wint van het icoon', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        const EmptyState(
          icon: PhosphorIconsDuotone.calendarBlank,
          glyph: GlyphName.agenda,
          title: 'Nog niets gepland',
        ),
        dark: false,
        design: AppDesign.next,
      );
      final glyph = tester.widget<Glyph>(
        find.byKey(const ValueKey('empty-state-glyph')),
      );
      expect(glyph.name, GlyphName.agenda);
      expect(glyph.size, 46);
      expect(find.byType(PhosphorIcon), findsNothing);
    });

    testWidgets('klassiek of zonder glyph: het Phosphor-icoon', (tester) async {
      await pumpThemed(
        tester,
        const EmptyState(
          icon: PhosphorIconsDuotone.calendarBlank,
          glyph: GlyphName.agenda,
          title: 'Nog niets gepland',
        ),
        dark: false,
      );
      expect(find.byType(Glyph), findsNothing);
      expect(find.byType(PhosphorIcon), findsOneWidget);
    });
  });

  group('presentator', () {
    testWidgets('kaartje boven de tabbalk, gaat na 3,8 s vanzelf weg', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showPresenterNote(
              context,
              'Top, jij bent nummer 5.',
              body: 'Het begint ergens op te lijken.',
            ),
            child: const Text('rsvp'),
          ),
        ),
        dark: false,
        design: AppDesign.next,
      );
      await tester.tap(find.text('rsvp'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('presenter-note')), findsOneWidget);
      expect(find.text('Top, jij bent nummer 5.'), findsOneWidget);
      expect(find.text('Het begint ergens op te lijken.'), findsOneWidget);
      final avatar = tester.widget<PresenterAvatar>(
        find.byType(PresenterAvatar),
      );
      expect(avatar.presenter, Presenter.daan);
      expect(avatar.size, 40);

      await tester.pump(PresenterNote.visibleFor);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('presenter-note')), findsNothing);
    });

    testWidgets('tikken sluit; een nieuw kaartje vervangt het oude', (
      tester,
    ) async {
      var n = 0;
      await pumpThemed(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showPresenterNote(
              context,
              'Kaartje ${++n}',
              presenter: Presenter.assistje,
            ),
            child: const Text('rsvp'),
          ),
        ),
        dark: false,
        design: AppDesign.next,
      );
      await tester.tap(find.text('rsvp'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('rsvp'));
      await tester.pumpAndSettle();
      expect(find.text('Kaartje 1'), findsNothing);
      expect(find.text('Kaartje 2'), findsOneWidget);

      await tester.tap(find.byKey(const Key('presenter-note')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('presenter-note')), findsNothing);
      hidePresenterNote();
    });

    testWidgets('wat hij zegt na "Ik ben er" (cheerForRsvp)', (tester) async {
      late AppLocalizations l10n;
      await tester.pumpWidget(
        Localizations(
          locale: const Locale('nl'),
          delegates: AppLocalizations.localizationsDelegates,
          child: Builder(
            builder: (context) {
              l10n = AppLocalizations.of(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(presenterCheerForRsvp(l10n, 1, 'training'), (
        title: 'Top, jij bent de eerste.',
        body: 'De rest volgt vanzelf.',
      ));
      expect(presenterCheerForRsvp(l10n, 3, 'match'), (
        title: 'Top, jij bent nummer 3.',
        body: 'Zo staat er straks een team.',
      ));
      expect(
        presenterCheerForRsvp(l10n, 4, 'activity').body,
        'Hoe meer zielen, hoe meer vreugd.',
      );
      expect(
        presenterCheerForRsvp(l10n, 5, 'training').body,
        'Het begint ergens op te lijken.',
      );
      expect(
        presenterCheerForRsvp(l10n, 10, 'training').body,
        'Genoeg voor vijf tegen vijf.',
      );
      expect(
        presenterCheerForRsvp(l10n, 30, 'training').body,
        'Genoeg voor elf tegen elf.',
      );
    });
  });
}
