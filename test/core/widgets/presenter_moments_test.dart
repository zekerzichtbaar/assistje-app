import 'dart:math' as math;

import 'package:assistje/core/widgets/widgets.dart';
import 'package:assistje/features/event/data/models/event_detail_models.dart';
import 'package:assistje/features/fines/data/fines_repository.dart';
import 'package:assistje/features/fines/data/models/fines_models.dart';
import 'package:assistje/features/fines/presentation/widgets/fine_form_sheet.dart';
import 'package:assistje/features/fines/presentation/widgets/fines_ui.dart';
import 'package:assistje/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_harness.dart';

/// Daan buiten de RSVP: het rad, een uitgedeelde boete en speler van de
/// wedstrijd.
void main() {
  Future<AppLocalizations> l10nOf(WidgetTester tester) async {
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
    return l10n;
  }

  testWidgets('rad: "Pech, naam." met een wisselende tweede regel', (
    tester,
  ) async {
    final l10n = await l10nOf(tester);
    final line = presenterLineForWheel(l10n, 'Kees', random: math.Random(1));
    expect(line.title, 'Pech, Kees.');
    final bodies = {
      for (var seed = 0; seed < 40; seed++)
        presenterLineForWheel(l10n, 'Kees', random: math.Random(seed)).body,
    };
    expect(bodies, contains('Aan jou de eer vandaag.'));
    expect(bodies.length, greaterThan(1));
  });

  testWidgets('afmelden en kijken: wisselende titel, regel per soort', (
    tester,
  ) async {
    final l10n = await l10nOf(tester);
    final absentTitles = {
      for (var seed = 0; seed < 40; seed++)
        presenterLineForAbsent(l10n, 'match', random: math.Random(seed)).title,
    };
    expect(absentTitles, contains('Jammer!'));
    expect(absentTitles.length, greaterThan(1));
    expect(
      presenterLineForAbsent(l10n, 'match').body,
      'Dan duim ik vanaf de bank voor het team.',
    );
    expect(
      presenterLineForAbsent(l10n, 'training').body,
      'Tot de volgende training!',
    );

    final watchTitles = {
      for (var seed = 0; seed < 40; seed++)
        presenterLineForWatching(
          l10n,
          'match',
          random: math.Random(seed),
        ).title,
    };
    expect(watchTitles, contains('Een supporter erbij!'));
    expect(
      presenterLineForWatching(l10n, 'match').body,
      'Langs de lijn telt ook.',
    );
  });

  testWidgets('boete: bij één persoon bedrag en naam, anders het aantal', (
    tester,
  ) async {
    final l10n = await l10nOf(tester);
    const overview = FinesOverview(
      period: FinePeriod(id: 1),
      rows: [
        FineRow(key: 'p17', playerId: 17, name: 'Kees'),
        FineRow(key: 'u4', userId: 4, name: 'Trainer Tom'),
      ],
    );
    const one = FineDraft(
      targets: FineTargets(playerIds: [17]),
      typeId: 1,
      amountCents: 200,
    );
    expect(
      fineGivenLine(l10n, overview, one, 1),
      matches(RegExp(r'^€\s?2,00 voor Kees\. Het is voor de pot\.$')),
    );
    const staff = FineDraft(
      targets: FineTargets(userIds: [4]),
      typeId: 1,
      amountCents: 50,
    );
    expect(fineGivenLine(l10n, overview, staff, 1), contains('Trainer Tom'));
    const all = FineDraft(
      targets: FineTargets.everyone(),
      typeId: 1,
      amountCents: 100,
    );
    expect(
      fineGivenLine(l10n, overview, all, 2),
      '2 boetes uitgedeeld. Nu nog innen.',
    );
  });

  test('boete gekregen: alleen wat er sinds je vorige bezoek bij kwam', () {
    const mine = FineRow(key: 'p17', count: 3, totalCents: 700, isMe: true);
    // Eerste bezoek: niks zeggen.
    expect(fineReceivedSince(null, mine), isNull);
    expect(fineReceivedSince((count: 3, totalCents: 700), mine), isNull);
    expect(fineReceivedSince((count: 2, totalCents: 500), mine), 200);
    // Een boete eraf (kwijtgescholden) is geen nieuwe boete.
    expect(fineReceivedSince((count: 4, totalCents: 900), mine), isNull);
  });

  group('motmWinFor', () {
    test('alleen bij een gesloten stemming die jij (gedeeld) won', () {
      const tally = [
        MotmTally(playerId: 7, votes: 4),
        MotmTally(playerId: 9, votes: 2),
      ];
      expect(motmWinFor(const MotmState(tally: tally, selfId: 7)), (
        votes: 4,
        shared: false,
      ));
      expect(motmWinFor(const MotmState(tally: tally, selfId: 9)), isNull);
      expect(
        motmWinFor(const MotmState(isOpen: true, tally: tally, selfId: 7)),
        isNull,
      );
      expect(motmWinFor(const MotmState(tally: tally)), isNull);
      expect(
        motmWinFor(
          const MotmState(
            tally: [
              MotmTally(playerId: 7, votes: 3),
              MotmTally(playerId: 9, votes: 3),
            ],
            selfId: 9,
          ),
        ),
        (votes: 3, shared: true),
      );
    });
  });

  testWidgets('het grote moment: Daan groot, titel, regels en één knop', (
    tester,
  ) async {
    // Een telefoon, niet het 800×600-testscherm: de sheet moet passen.
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpThemed(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showPresenterMoment(
            context,
            title: 'Jij bent speler van de wedstrijd.',
            lines: const ['4 stemmen van je teamgenoten.'],
            buttonLabel: 'Dank je, Daan',
          ),
          child: const Text('open'),
        ),
      ),
      dark: false,
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));

    expect(find.byKey(const Key('presenter-moment')), findsOneWidget);
    expect(find.text('Jij bent speler van de wedstrijd.'), findsOneWidget);
    expect(find.text('4 stemmen van je teamgenoten.'), findsOneWidget);
    final avatar = tester.widget<PresenterAvatar>(find.byType(PresenterAvatar));
    expect(avatar.presenter, Presenter.daan);
    expect(avatar.size, 120);

    await tester.tap(find.byKey(const Key('presenter-moment-ok')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(find.byKey(const Key('presenter-moment')), findsNothing);
  });
}
