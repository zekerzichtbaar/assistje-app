# Progress — schermen-later

## Current state
**KLAAR (slice 7, eindcontrole): alle acht schermen (6, 11, 12, 13, 7, 9, 2, 10 + dienstkaart (c)) gebouwd; elk
niet-user-gated DoD-punt aantoonbaar gehaald. Open voor de gebruiker: simulator/toesteltest en akkoord op dienstkaart (c).**
- **Niets gecommit.** Bestandenlijst per scherm in de slice-entry; `*` = had al een open wijziging (`git add -p`).
  `docs/slides/schermen-later/` staat niet in `.git/info/exclude` (repo openbaar): de gebruiker beslist.
- **Laatste volledige run (slice 7):** l10n, format, analyze exit 0; `flutter test --exclude-tags a11y` 2855 groen;
  `--tags a11y` 1198 groen; `pubspec.lock` ongewijzigd.
- **Ongemoeid:** matchday-veld, logo's/bordje, effen achtergrond, scorebord; Daan nergens weg. `_AssignmentSticker`: besluit (c).

### Gebouwd per scherm (kort)
- **6 Instellingen:** `/settings` = lijst; onderdeel via `AppRoutes.settingsSection(name)` = `/settings?tab=<name>`.
- **11 Profiel:** Meer toont "Profiel, vakantie en blessure" i.p.v. e-mailadres; Profiel zet Afwezig bovenaan.
- **12 Boetepot:** afsluiten alleen via tandwiel → "Periode afsluiten en nieuwe beginnen" (`createPeriod`).
- **13 Radje:** begint met `WheelState.startKeys`; regel `wheelFillLine` onder het rad.
- **7 Plannen:** kaart 1 (wat moet) → [herhalen] → `SectionCard` "Meer (hoeft niet)"; import achter `schedule-import-file-toggle`.
- **9 Uitslag:** `EventAction.scoreSheet` + `EventActionsRow(onScore:)` opent `showScoreSheet` direct.
- **2 Live:** `LiveAddButtons` (Goal/Tegen/Wissel/Overige) + klokknop van dit moment; rest achter `ShellBar.actions`.
- **10 (algemeen):** toevoegen = `ShellAction(add: true)` → groen rond plusje in de balk (`ActionsPill`, key `shell-actions`
  rond een `StickerAddButton` met de actie-key), of `StickerAddButton` naast de kop (Seizoenen: `SettingsSection.trailing`);
  hoofdtaak = brede groene knop met plus (`SettingsSaveButton(icon:)`). Wijzigen/verwijderen = tik op de rij (met
  `StickerChevron`), "Verwijderen" als `DangerButton` onderaan het venster, vraag in het venster (patroon `onDelete:
  Future<Object?> Function()?` + `deleted`-vlag bij de aanroeper, zoals `duty_group_sheet`).
- **10 (dienstkaart, besluit c):** afvinkknop blijft; potlood/prullenbak weg; `AppCard(onTap:)` = "Beurt bewerken"
  (pijltje vóór afvinken), `DangerButton` `duty-edit-form-delete` onderaan. Dienstenoverzicht ongewijzigd.

### Bouwstenen (uit het eindpakket, nog steeds de regel)
`StickerChevron` enig rijpijltje; weghalen = `DangerButton` onderaan het venster, of (alleen als er niets te wijzigen is: gast,
vakantie, trainer/toeschouwer zonder profiel) de rode prullenbak in de rij; kiezen = `showAppSheet` + `OptionCard`/`OptionRow`;
kopje boven de kaart = `SectionCard`; datums `dateLabel`/`dateTimeLabel`; eigen rij = `YouTag`; `AppAvatar` zonder
`background`; `StickerDivider(bleed:)`. `AppAction`-iconen moeten een `GlyphName` hebben. Openklappen: `TapInk` +
`Semantics(expanded:)` + caret.

### Werkwijze-invarianten
- Appchecks: `export PATH=$HOME/development/flutter/bin:$PATH`; `dart tool/l10n.dart --no-gen`, `flutter pub get`,
  `dart run tool/l10n.dart`, `dart format --output=none --set-exit-if-changed lib test tool integration_test`,
  `flutter analyze`, `flutter test --exclude-tags a11y` (~3 min), `flutter test --tags a11y` (~2 min).
- Beelden: tijdelijke `test/a11y/scratch_<scherm>_test.dart` met `@Tags(['a11y'])` en `registerAudit([...AuditScreen])`; draaien met
  `HIG_SHOTS_DIR=<scratchpad>/voorN flutter test <file> --tags a11y --plain-name "promax-1x"` (en `"smal-ax5"`). Scrol met
  `Scrollable.ensureVisible(..., alignment: 0.3)`. Samengesteld beeld met PIL (python3 zónder `-I`). Scratch-test daarna weg.
- `*` bepalen: `git diff --numstat HEAD > <scratchpad>/numstat.txt` vóór je eerste wijziging. Tests: `isSemantics`.

## Slice: 1 — Scherm 6 Instellingen: een gewone lijst
**Shipped** (niet gecommit). Beeld: `beelden/6/6-instellingen.png`; los: `beelden/6/los/` (voor/na, promax-1x en smal-ax5).
- **Bestanden** (`*` = had al een open wijziging):
  - `lib/features/settings/presentation/settings_view.dart` (lijst van vijf onderdelen i.p.v. de keuzelijst `settings-tabs`;
    `SettingsTab.tryParse`/`listOrder`; `settingsTabGlyph`, `settingsTabLabel`; "nieuw diensttype" alleen bij Diensten)
  - `lib/features/settings/presentation/settings_screen.dart` (leest `?tab=`, titel per onderdeel)
  - `lib/features/settings/presentation/widgets/team_tab.dart`* (clubkleur ingeklapt: `_ColorRow`; opent ook bij een kleurfout;
    LeaveGuard-fallback `/settings`)
  - `lib/features/settings/presentation/widgets/rsvp_tab.dart` (LeaveGuard-fallback `/settings`)
  - `lib/core/router/app_routes.dart` (`settingsSection`), `lib/core/router/app_router.dart` (`SettingsScreen(tab: ...)`)
  - `lib/features/duties/presentation/duties_screen.dart`* ("Naar Instellingen" opent meteen Diensten)
  - `lib/l10n/arb/settings_nl.arb` (`settingsTabSeason` = "Seizoenen"; nieuw: `settingsRow{Team,Rsvp,Features,Duties,Season}Hint`,
    `settingsColorEdit`, `settingsColorDone`, `settingsColorRow`)
  - Tests: `test/features/settings/settings_screen_test.dart`* (lijst: vijf rijen in volgorde met uitleg en pijltje; Team opent
    `/settings?tab=team`; terug naar de lijst vraagt eerst bij onbewaard, ook met de terugknop; clubkleur dicht tot tik, alleen-lezen
    opent niets; `?tab=` opent meteen, onbekend = lijst; "nieuw diensttype" alleen bij Diensten),
    `test/features/settings/settings_board_test.dart`* (lijst: tekening per rij, bezem bij Diensten, ≥54 hoog, stippellijnen;
    kleurvlakje 44 met inkrand), `test/features/settings/settings_next_test.dart`, `test/features/duties/duties_screen_test.dart`*
    (naar `?tab=types`), `test/a11y/hig_audit_test.dart`* (nieuw geval `settings+team` met de kleur open),
    `test/a11y/hig_sheets_b_test.dart`* (deadlines/dienst-audits tikken nu de rij; voorheen sloegen ze stil over als de kiezer er
    niet was).
- Checks (hele werkboom): l10n `--no-gen`, pub get, l10n, format, analyze: exit 0. `flutter test --exclude-tags a11y`: 2822 groen.
  `--tags a11y`: 1166 groen. Smal (360) en ax5 bekeken in de losse beelden.

**Key decisions**
- Onderdelen als eigen scherm via `?tab=` op dezelfde route (geen nieuwe paden): sluit aan op de weblinks en pushmeldingen
  (`/settings?tab=season`), en de terugknop/veeg doen vanzelf het goede.
- Seizoenen opent het bestaande onderdeel (overzicht + "Seizoenen beheren"), niet meteen `/seasons`, zoals de slice vroeg.
- Kleurkiezer klapt open onder de rij (details `navigatie-onboarding.md` §10: "daaronder of in een venster"); de kiezer zelf en
  het hexveld met "Voorbeeld" zijn ongewijzigd.
- Daan stond al alleen in de onderdelen (Deadlines, lege Diensten, foutstaten); daar blijft hij. De bezem blijft bij Diensten.

**Placeholder choices:**
- Tekeningen per rij: Team = `team`, Deadlines = `timer`, Functies = `wrench`, Diensten = `broom` (R7), Seizoenen = `agenda`.
  De PDF-schets heeft geen tekeningen; ze staan er voor de bezem en voor gelijkheid met Profiel/Meer.
- Volgorde zoals de PDF: Team, Deadlines, Functies, Diensten, Seizoenen. Rijtitel "Seizoenen" (was "Seizoen").
- Kleurrij: "Aanpassen" / "Klaar" met pijltje omlaag/omhoog in `primaryText`; VoiceOver: "Clubkleur #006837", waarde
  "Aanpassen".

**Runtime-unverified:** niet in de simulator bekeken; beelden uit het HIG-harnas. Vooral: de push-animatie van lijst naar
onderdeel, terugvegen met onbewaarde wijzigingen, en het openklappen van de kleurkiezer op een echte telefoon.

**Notes / leftovers**
- In het onderdeel Team staat de kaartkop "TEAM" onder de balktitel "Team" (dubbel, maar onschuldig; niet aangepast).
- Na een pushlink die met `go` (niet `push`) op `/settings?tab=…` landt, gaat terug naar home, niet naar de lijst
  (`parentPath` kent alleen het pad). Zo was het al voor alle schermen.
- Het hexveld met "Voorbeeld" is bij ax5 op smal te krap (de code loopt eruit); dat was er al vóór deze slice.

## Slice: 2 — Schermen 11 Profiel, 12 Boetepot, 13 Radje
**Shipped** (niet gecommit). Beelden: `beelden/11/11-profiel.png`, `beelden/12/12-boetepot.png`, `beelden/13/13-radje.png`;
los in `beelden/<n>/los/` (voor/na, promax-1x en smal-ax5; bij 12 ook het tandwielmenu en het venster).

**11 Profiel — bestanden** (`*` = had al een open wijziging)
- `lib/core/shell/more_screen.dart`* (regel onder je naam: `_profileSubtitle`; e-mailadres weg; VoiceOver "Naam, Profiel, …")
- `lib/features/profile/presentation/profile_screen.dart` (Afwezig vóór je gegevens)
- `lib/l10n/arb/shell_nl.arb`* (`moreProfileVacationInjury`, `moreProfileVacation`, `moreProfileInjury`)
- Tests: `test/core/shell/more_profile_row_test.dart` (nieuw: beide/alleen vakantie/trainer zonder speler/alleen blessure, geen
  e-mail), `test/features/profile/profile_next_test.dart`* (volgorde Afwezig → account; 14 tussen de blokken)

**12 Boetepot — bestanden**
- `lib/features/fines/presentation/fines_screen.dart`* (`_closePeriod` en de knop op `_SummaryCard` weg; tandwielregel opent
  het naamvenster met `freePeriodName`; nieuwe top-level `freePeriodName(overview, now)`)
- `lib/features/fines/presentation/widgets/period_name_sheet.dart`* (`renaming`-vlag: voorstel mag ongewijzigd)
- `lib/l10n/arb/fines_nl.arb`* (`finesNewPeriod` = "Periode afsluiten en nieuwe beginnen", `finesClosePeriod` = "Periode
  afsluiten" (venstertitel), `finesNewPeriodNote` met de uitleg over uitslagen/afmeldingen, `finesNewPeriodSubmit` =
  "Afsluiten en beginnen"; weg: `finesClosePeriodConfirm`, `finesPeriodClosedToast`)
- Tests: `test/features/fines/fines_management_screen_test.dart`* (afsluiten alleen achter het tandwiel, voorstel ongewijzigd →
  `POST fine-periods`, geen `close`; "leeg" wist eerst het voorstel), `test/features/fines/fines_screen_test.dart`* (geen knop op
  de kaart), `test/features/fines/fines_period_name_test.dart` (nieuw), `test/a11y/hig_sheets_b_test.dart`* (geval
  `periode-afsluiten-dialoog` → `periode-afsluiten`: tandwiel → naamvenster)

**13 Radje — bestanden**
- `lib/features/wheel/application/wheel_controller.dart` (`WheelFill`, `startKeys`, `fill`; `build` begint gevuld)
- `lib/features/wheel/presentation/wheel_screen.dart`* (regel onder het rad, key `wheel-fill-line`; `wheelFillLine`)
- `lib/l10n/arb/wheel_nl.arb` (`wheelOnPresent`, `wheelOnBench`, `wheelOnCustom`)
- Tests: `test/features/wheel/wheel_controller_test.dart` (begint met aanwezig; <2 aanwezig of geen preset → team; regel volgt
  vulknop), `test/features/wheel/wheel_screen_test.dart`* (begin gevuld met regel; Team/Eigen groepje; Wissen → leeg + Daan),
  `test/features/wheel/wheel_board_test.dart`* (Daan pas na Wissen; maten gemeten na Wissen)

Checks (hele werkboom): l10n `--no-gen`, pub get, l10n, format, analyze: exit 0. `flutter test --exclude-tags a11y`: 2833 groen.
`--tags a11y`: 1166 groen. Tijdelijke audit van de vijf gevallen op alle toestellen/tekstgroottes (48 gevallen) groen, daarna weg.

**Key decisions**
- 11: de regel in Meer kijkt naar de team-features (`vacations`, `injuries`) en of je speler bent (`playerName` of rol
  speler); `canUseVacations` uit het profiel is in Meer niet bekend, dus Meer kan "vakantie" noemen waar Profiel hem niet toont.
  Vaste afwezigheid noemt de regel niet (het voorstel noemt alleen vakantie en blessure).
- 11: "Opslaan alleen bij een wijziging" (details §4c) niet gebouwd: valt buiten de PDF-regel en de slice.
- 12: afsluiten = `createPeriod` (sluit de lopende af, nieuwe begint vandaag), zoals de details vragen. `closePeriod` in
  controller/repository blijft bestaan (en getest), maar de app roept het niet meer aan.
- 13: bron voor "aanwezig" = het bestaande `preset` uit `GET wheel` (eerstvolgende event, dezelfde als de knop "Aanwezig").
  De regel onder het rad wordt afgeleid uit de selectie (gelijk aan een vulknop of niet), zodat er geen extra staat bijkomt.

**Placeholder choices:**
- Meer-regel: "Profiel, vakantie en blessure" / "Profiel en vakantie" / "Profiel en blessure" / "Profiel".
- Boetepot: venstertitel "Periode afsluiten", knop "Afsluiten en beginnen", tekening blijft de kalender met plus (geen
  slot-tekening beschikbaar). Voorgestelde naam: kwartaal van vandaag; bestaat die al (meestal: de lopende), dan het
  volgende kwartaal; anders met "(2)". In december dus "Q1 <volgend jaar>".
- Radje: regel "Aanwezig · za 11 okt · Training", "Bank · …", "Team", "Eigen groepje"; 14 pt `muted`, gecentreerd onder het
  rad; leeg rad = geen regel.

**Runtime-unverified:** niet in de simulator bekeken; beelden uit het HIG-harnas. Vooral: Meer-regel met echte features,
het naamvenster van de boetepot met toetsenbord, en het radje dat bij openen al gevuld is (en na een draai gevuld blijft).

**Notes / leftovers**
- Profiel › Afwezig heeft nog dichte inklijnen (lijsten-kaarten §3); niet in deze slice.
- Het oude `finesClosePeriod`-woord "Afsluiten" bestaat niet meer als knop; wie oude screenshots/handleidingen heeft, zoekt
  nu achter het tandwiel.

## Slice: 3 — Schermen 7 Wedstrijd plannen en 9 Uitslag
**Shipped** (niet gecommit). Beelden: `beelden/7/7-wedstrijd-plannen.png`, `beelden/9/9-uitslag.png`; los in
`beelden/<n>/los/` (voor/na, promax-1x en smal-ax5).

**7 Wedstrijd plannen — bestanden** (`*` = had al een open wijziging)
- `lib/features/schedule/presentation/widgets/schedule_event_form.dart` (kaart 1 wat moet, kaart 2 `SectionCard` "Meer (hoeft
  niet)"; herhalen tussen beide; vak "Onze ploeg" weg; `_anchors` in de nieuwe volgorde, dus de eerste fout bij een lege
  wedstrijd is nu de tegenstander; `_boardTimes(start, end?)`)
- `lib/features/schedule/presentation/widgets/import_events_sheet.dart` (`_fileOpen`, `_FileToggle`, `_BoardSection.header`;
  "Importeren" alleen met een bestand)
- `lib/l10n/arb/schedule_nl.arb`* (nieuw `scheduleMoreTitle`; weg `scheduleOurTeam`; "(optioneel)" weg uit eind/verzamelen/
  locatie/titel/opmerking; `scheduleFileTitle` = "Ik heb een bestand"; `scheduleFileDryRun` = "Eerst laten zien wat erin komt";
  `scheduleFileDryRunResult` = "Zo komt het erin; er is nog niets opgeslagen")
- Tests: `test/features/schedule/schedule_screen_test.dart`* (volgorde van alle velden; eerste fout = tegenstander; herhalen vóór
  titel), `test/features/schedule/schedule_board_test.dart`* (kopje, geen "Onze ploeg", eind/verzamelen naast elkaar, kopregel
  ≥44, bestand open), `test/features/schedule/import_events_sheet_test.dart`* (dicht/open, semantiek, geen "dry-run",
  Importeren pas met bestand), `test/a11y/hig_sheets_a_test.dart`* (nieuw geval `programma-bestand`; let op: zelfde bestand
  als bij 9)

**9 Uitslag — bestanden**
- `lib/features/event/presentation/widgets/event_actions.dart` (`EventAction.scoreSheet`, `EventActionsRow.onScore`)
- `lib/features/event/presentation/event_detail_screen.dart`* (`_editScore`; `onFlag` voor trainer óf `lineup`)
- `lib/l10n/arb/event_nl.arb`* (`eventScoreLoadError` = "Uitslag laden mislukt")
- Tests: `test/features/event/event_score_sheet_test.dart` (nieuw: venster meteen open en opslaan, lineup-speler, laadfout,
  volleybal houdt het scherm, trainer zonder lineup kan vlaggen), `test/core/shell/route_reachability_test.dart`* (voetbal:
  geen `tap: 'report'` meer), `test/a11y/hig_sheets_a_test.dart`* (nieuw geval `/events/412+uitslag`)

Checks (hele werkboom): l10n `--no-gen`, pub get, l10n, format, analyze: exit 0. `flutter test --exclude-tags a11y`: 2838 groen.
`--tags a11y`: 1182 groen.

**Key decisions**
- 7: de PDF-regel dekt details §3 (volgorde) én §4 (bestand achter één tik); beide gebouwd. Kaart 2 blijft open (details:
  "Verzamelen" is voor spelers belangrijk). Bij een training komt herhalen vóór kaart 2, zoals §3 vraagt.
- 7: eind- en verzameltijd staan naast elkaar (of onder elkaar bij krap/grote tekst); starttijd staat alleen in kaart 1.
- 7: het vinkje staat in het opengeklapte deel ook zonder bestand (de PDF verbergt alleen "Importeren").
- 9: geen nieuw venster: `showScoreSheet` uit het verslag, met de verslagdata (`reportControllerProvider`, vastgehouden met
  `listenManual` zolang het venster open is, net als `_editFlag`). Een sport met sets maar zonder postmatch krijgt dan vanzelf
  het setvenster. Het verslagscherm blijft voor postmatch (volleybal) en oude links/deeplinks.
- 9: laden mislukt → toast "Uitslag laden mislukt" (geen terugval naar het verslagscherm).

**Placeholder choices:**
- Kopje "Meer (hoeft niet)" (letterlijk uit de details); veldlabels zonder "(optioneel)" omdat het kopje het al zegt.
- "Ik heb een bestand" als kopregel in Archivo Black met een pijltje omlaag/omhoog (18 pt, `ink`), geen tekening.
- Uitkomst van de proef: "Zo komt het erin; er is nog niets opgeslagen" (was "Proefimport: …").
- Foutmelding "Uitslag laden mislukt".

**Runtime-unverified:** niet in de simulator bekeken; beelden uit het HIG-harnas. Vooral: het openklappen van "Ik heb een
bestand" in het echte venster, en de tik op "Uitslag" op een echte verbinding (er is geen laadindicator tijdens het ophalen
van het verslag; alleen een tik-trilling).

**Notes / leftovers**
- Tijdens het ophalen van het verslag (eerste tik op "Uitslag") staat er geen laadstatus op de knop; een tweede tik wordt
  genegeerd (`_scoreBusy`). Bij traag netwerk kan dat even stil voelen.
- De webversie heeft de oude volgorde van het formulier (details §3 noemt dat als nadeel).
- Wedstrijddag §8 (schermtitel "Wedstrijdverslag" → "Uitslag") is niet gedaan: valt buiten scherm 9.
- Een bericht van de server bij een proefimport kan zelf nog "dry-run" bevatten; dat is servertekst.


## Slice: 4 — Scherm 2 Live: alleen wat je nu nodig hebt
**Shipped** (niet gecommit). Beeld: `beelden/2/2-live.png`; los: `beelden/2/los/` (voor/na, promax-1x en smal-ax5: vóór de
aftrap, eerste helft, rust, laatste deel, afgelopen, kijker, Gebeurtenis/Goal/Wissel/Overige, menu per fase). Werk van een
onderbroken eerdere slice-4-worker (klokbediening, deelfunctie, arb) is overgenomen en afgemaakt; scratch-test weer weg.

**Wat er per moment staat (wie bijhoudt)** — in beeld | achter ⋯:
- vóór de aftrap: Aftrap, "Klok stond te laat aan" | Meldingen (als enige actie: eigen belknop in de balk)
- speelt (niet laatste deel): Goal/Tegen/Wissel/Overige, Rust | Klok gelijkzetten, Beëindigen, Meldingen, Delen
- rust: vier soorten, Start 2e helft (met minuut), Toch nog geen rust | idem
- laatste deel: vier soorten, Beëindigen | Pauze, Klok gelijkzetten, Meldingen, Delen
- afgelopen: vier soorten (wit), Delen-rij, bij gelijke beker Verlenging/Strafschoppen | Speelduur aanpassen (mm:ss),
  Heropenen (niet tijdens strafschoppen), Verslag verwijderen (of Wedstrijd herstellen zonder gebeurtenissen)
- Kijkers: geen ⋯; meekijkers + Meldingen-knop en de Delen-rij blijven in beeld. Waarschuwingen (doorgelopen klok, te lang
  doorgespeeld, per ongeluk gestart) blijven in beeld. Bevestiging bij Rust/Beëindigen/Heropenen blijft, ook vanuit ⋯.

**Bestanden** (`*` = had al een open wijziging)
- `lib/features/live/presentation/live_view.dart` (vier knoppen i.p.v. "Gebeurtenis"; `_menu` → `ShellBar.actions`;
  `_toggleFollow(say:)` met toast "Meldingen: aan/uit" vanuit ⋯; Delen-rij voor wie bijhoudt pas na de eindfluit; volgknop
  op het scorebord alleen voor kijkers)
- `lib/features/live/presentation/widgets/live_add_event_sheet.dart` (`liveAddTypes`, `liveGoalTerm`, `liveAddLabel`,
  `LiveAddButtons` (2×2, onder elkaar als het breedste woord niet past); `showLiveAddEventSheet(type:)` zonder tabbladen,
  titel per soort; Goal opent meteen de spelerslijst met regel "Eigen doelpunt van de tegenstander" (vinkje en sticker
  "Eigen doelpunt? …onder Tegen" weg); Wissel vraagt meteen Eruit en dan Erin; minuut onderaan)
- `lib/features/live/presentation/widgets/live_clock_controls.dart`* (`LiveClockItem`, `liveClockMenu`, `LiveClockFlows`
  met `action(item)`; in beeld alleen de knop van dit moment; "Afgelopen · tijd"-knop, prullenbak en gelijkzet-sticker weg)
- `lib/features/live/presentation/widgets/live_scoreboard.dart` (alleen de meekijkersregel: weg zonder meekijkers én zonder
  volgknop; veld, logo's, stand, klok en schaduw ongewijzigd)
- `lib/features/live/presentation/widgets/live_share_row.dart` (`shareLive(...)` los, ook voor ⋯)
- `lib/l10n/arb/live_nl.arb`* (nieuw `liveFollowTurnOn/Off`, `liveAddTitleOpponent` "Tegendoelpunt", `liveDurationMenu`
  "Speelduur aanpassen ({time})"; weg `liveAddEvent`, `liveAddTitle`, `liveEndedDuration`, `liveOwnGoalHint`)
- Tests: `test/features/live/live_menu.dart` (nieuw: `liveMenu`, `liveMenuTap`), `test/features/live/live_screen_test.dart`
  (menu per fase, kijker zonder ⋯ met Delen/Meldingen, meldingen via ⋯ met toast, Goal = 3 tikken, Tegen = 2, hockey
  "Doelpunt"), `test/features/live/live_board_rest_test.dart` (2×2 en kleuren, onder elkaar bij 3,12×, lijst meteen open,
  minuut onderaan, Wissel Eruit→Erin, eigen doelpunt als regel, maten door alle sheets), `live_cup_test.dart`*,
  `live_share_row_test.dart` (trainer deelt via ⋯, na afloop de rij), `test/features/sport_parity/sport_parity_test.dart`
  (knoppen per sport), `test/a11y/hig_sheets_a_test.dart`* (live-gevallen via de knoppen/⋯; nieuw `goal-formulier`, `menu`;
  let op: zelfde bestand als scherm 7/9), `test/a11y/hig_sheets_b_test.dart`* (heropenen via ⋯),
  `integration_test/cup_shootout_test.dart` (beëindigen in beeld of via ⋯; niet gedraaid: vraagt toestel + backend)

Checks (hele werkboom): l10n `--no-gen`, pub get, l10n, format, analyze: exit 0. `flutter test --exclude-tags a11y`: 2843 groen.
`--tags a11y`: 1198 groen. `pubspec.lock` ongewijzigd.

**Key decisions**
- De ⋯ is het bestaande `ShellBar.actions`-mechanisme (één actie = eigen icoon in de balk, zoals overal).
- Na de eindfluit is Goal wit: dan is Delen (of de bekerkeuze) de volgende stap (details §2: "Gebeurtenis wordt wit").
- Wie bijhoudt maar de live-functie uit heeft: geen klokacties en geen Meldingen; Delen (met deellink) zit dan wel achter ⋯.
- Vier soorten per sport uit `rules` zoals voorheen: Goal/Tegen alleen met `tracks_scorers`, Overige alleen met kaarten of
  momenten (kaarten, strafcorners, lat enz. vallen daaronder). Strafschoppen ongemoeid.
- **Afwijking van details §3:** Daans uitleg bij Tegen is blijven staan, omdat OVERVIEW zegt "Daan nergens weghalen".
  Tegen kost nog steeds 2 tikken.
- Sticker "Eigen doelpunt? Dat leg je vast onder Tegen." weg: de soort kies je op het scherm en Tegen staat ernaast
  (details: wie de verkeerde soort kiest, sluit het venster).
- Speelduur staat in het menu als "Speelduur aanpassen (269:00)": details §2 noemde de oude knop een verkapte mededeling.

**Placeholder choices:**
- Knoppen zonder icoon, alleen het woord (zoals de schets); Goal groen (primary), de rest wit (secondary).
- Sheettitels: Goal = het sportwoord ("Goal"/"Doelpunt"), Tegen = "Tegendoelpunt", Wissel = "Wissel", Overige = "Overige".
- Menu-iconen: bel (uit) / rinkelende bel, gevuld (aan); Delen `shareNetwork`; Pauze `pause`; Beëindigen `stop` (rood).
- Menuteksten "Meldingen aanzetten"/"Meldingen uitzetten"; toast "Meldingen: aan"/"Meldingen: uit".
- Grens voor onder elkaar: breedste woord + 46 pt past niet in een halve breedte.

**Runtime-unverified:** niet in de simulator bekeken; beelden uit het HIG-harnas. Vooral: twee sheets direct op elkaar
(Goal → spelerslijst, Wissel → Eruit → Erin) op een echt toestel, de belknop als enige actie vóór de aftrap, delen vanuit ⋯
op de iPad (het deelmenu wijst naar het hele scherm), en `integration_test/cup_shootout_test.dart`.

**Notes / leftovers**
- De voor-beelden van de eerste helft/rust zijn gescrold naar de klokbediening, de na-beelden niet altijd; vergelijk op inhoud.
- De webversie (PWA) heeft nog de oude live-indeling.


## Slice: 5 — Scherm 10 algemeen deel: één manier voor toevoegen, wijzigen en verwijderen
**Shipped** (niet gecommit). Beelden: `beelden/10/10-wijzigen-verwijderen.png`, `beelden/10/10-toevoegen.png`,
`beelden/10/10-dienstkaart-vakje.png` (nu + schets, niet gebouwd); los: `beelden/10/los/` (`voor_`/`na_`, promax-1x en
smal-ax5; `schets_*.png`). Scratch-tests weer weg.

**De regel (details `geld-taken-stijl.md` §3, §6 en tabel B):**
- Toevoegen: hoofdtaak van het scherm = brede groene knop met plus en woord; anders het groene ronde plusje naast de kop,
  of in de balk als het scherm geen kop heeft. De kleine witte knop met plus alleen binnen een venster.
- Wijzigen/verwijderen: tik op de rij = openen en wijzigen; "Verwijderen" wit met rode letters onderaan het venster, met een
  vraag. Prullenbak in de rij alleen als er niets te wijzigen is. Drie puntjes alleen bij meer dan wijzigen + verwijderen.

**Bestanden** (`*` = had al een open wijziging)
- Toevoegen in de balk: `lib/core/shell/shell_bar.dart` (`ShellAction.add`), `lib/core/shell/floating_pills.dart`*
  (`ActionsPill`: één `add`-actie = `StickerAddButton` binnen key `shell-actions`), en `add: true` in
  `lib/features/savings/presentation/savings_screen.dart`*, `lib/features/agreements/presentation/agreements_screen.dart`,
  `lib/features/player_management/presentation/player_management_view.dart`, `lib/features/settings/presentation/settings_view.dart`*
- Hoofdtaak met plus: `lib/features/settings/presentation/widgets/settings_ui.dart` (`SettingsSaveButton.icon`),
  `lib/features/messages/presentation/messages_screen.dart`* ("Nieuw bericht"), `lib/features/feedback/presentation/feedback_screen.dart`*
  ("Feedback geven")
- Seizoenen › Periodes: `lib/features/seasons/presentation/widgets/seasons_sections.dart`* (plusje naast de kop i.p.v. witte knop
  onder de lijst; key `seasons-period-add` blijft)
- Boetesoorten: `lib/features/fines/presentation/widgets/fine_types_sheet.dart`* (potlood en prullenbak weg; naam + pijltje is
  tikbaar, key `fine-type-edit-<id>`, ≥44 hoog), `.../fine_type_sheet.dart`* (`onDelete`, `DangerButton` `fine-type-form-delete`,
  vraag met `fines-confirm-ok`; toast "Verwijderd"/"Uit de lijst gehaald"/"Opgeslagen")
- Instellingen › Diensten: `lib/features/settings/presentation/widgets/duty_types_tab.dart`* (prullenbak weg, `onDelete` weg),
  `.../duty_type_sheet.dart` (`onDelete`, `DangerButton` `settings-duty-form-delete`), `settings_view.dart`* (`_deleteDutyType`
  weg; verwijderen via de sheet, toast "Diensttype verwijderd")
- l10n: `lib/l10n/arb/settings_nl.arb`* (weg: `settingsDutyRemove`), `lib/l10n/arb/fines_nl.arb`* (weg: `finesTypeEditLabel`,
  `finesTypeDeleteLabel`)
- Tests: nieuw `test/core/shell/one_way_to_add_test.dart` (plusje in de balk: vorm, 44, tikt, uitgeschakeld, gewone actie blijft
  wit; vier schermen met het plusje; Berichten/Feedback brede knop met plus, ≥52), `test/features/fines/fines_management_screen_test.dart`*
  (geen potlood/prullenbak, naam tikbaar met pijltje, Verwijderen in het venster, niet bij nieuw),
  `test/features/settings/settings_screen_test.dart`* (verwijderen via het venster, annuleren stuurt niets; nieuw: geen
  Verwijderen bij een nieuw type), `test/features/settings/settings_board_test.dart`* (geen knop in de rij),
  `test/features/seasons/seasons_board_test.dart` (plusje in de kop)

Checks (hele werkboom): l10n `--no-gen`, pub get, l10n, format, analyze: exit 0. `flutter test --exclude-tags a11y`: 2853 groen.
`--tags a11y`: 1198 groen. `pubspec.lock` ongewijzigd.

**Key decisions**
- Bewust níet veranderd, want het voldoet al aan de regel of valt onder de uitzondering: Spelers › trainers en toeschouwers
  (geen wijzig-endpoint; het scherm zegt zelf "wijzigen hun naam zelf, bij Profiel"), Vakanties (Profiel en los scherm), gast
  bij Aanwezigheid en trainingspunten (zwart, K-292), Seizoensperiodes (⋯ heeft ook Afsluiten), wedstrijd/training (⋯),
  Afspraken/Boetes/Potregels/Dienstgroepen (al tik + Verwijderen onderaan). Agenda/Aanwezigheid/Diensten hadden het plusje al.
- Rijaanduiding: het potlood bij Afspraken en Berichten blijft (eindpakket R6 besliste over pijltje vs. potlood).
- Boetesoorten: alleen de naam is tikbaar (het bedrag ernaast is een eigen invoerveld).
- Vensters-tekst §5 (knopwerkwoord) was al gedaan in het eindpakket (R4).
- Spaarpot §11a/b (lege staat zonder knop; potlood + archief in de balk) en de ⋯ met één actie bij een afgesloten periode
  zijn andere punten: niet gedaan.

**Placeholder choices:**
- Het plusje in de balk heeft dezelfde maat als naast een kop (rond 40 in een tikvlak van 44); de witte knoppen in de balk
  zijn 44 vierkant, dus hij is iets kleiner dan de terugknop.
- Plusje bij Berichten en Feedback 16 pt, zoals "Boete uitdelen".
- In de dienstkaartschets: pijltje vóór het vakje, vakje = `StickerCheckBox` (26) in een tikvlak van 44.

**Runtime-unverified:** niet in de simulator bekeken. Vooral: het groene plusje in de balk naast de bel/terugknop op een echt
toestel, en twee vensters op elkaar (Boetesoorten → Boetesoort bewerken → bevestiging).

**Open vraag (needs_input): het vakje op de dienstkaart `_AssignmentSticker`** (beeld `beelden/10/10-dienstkaart-vakje.png`)
- (a) Vakje zoals de PDF: vakje rechts (aan = groen met vink + label GEDAAN), tik op de kaart = wijzigen (pijltje), Verwijderen
  onderaan "Beurt bewerken" (nieuw, de sheet heeft die knop nog niet). Eén knop i.p.v. drie per beurt. De kaart wordt niet lager
  (het datumblok bepaalt de hoogte), anders dan details §5 schatte.
- (b) Huidige knoppen houden (afvinken, potlood, prullenbak). Dan wijkt Diensten af van de regel; de rest van scherm 10 staat.
- (c) Tussenvorm: de afvinkknop van nu blijft (vierkant, groen als gedaan), potlood en prullenbak weg; tik op de kaart =
  wijzigen, Verwijderen in het venster.

## Slice: 6 — Scherm 10 dienstkaart: besluit (c) tussenvorm
**Besluit van de gebruiker (28-12-2026, via de orchestrator):** **(c) tussenvorm** voor de dienstkaart "Jouw beurten"
(`_AssignmentSticker`, beeld `beelden/10/10-dienstkaart-vakje.png`): de grote afvinkknop van nu blijft; potlood en
prullenbak gaan weg; tik op de kaart opent "Beurt bewerken", met "Verwijderen" (rood) onderaan in dat venster.

**Shipped** (niet gecommit). Beeld: `beelden/10/10-dienstkaart.png` (voor/na: kaart promax-1x, kaart smal-ax5, venster);
los: `beelden/10/los/{voor,na}_{promax-1x,smal-ax5}_duties+{dienstkaart,beurt-bewerken}.png`. Scratch-test weer weg.
- Kaart: `AppCard(onTap: onEdit)`; rij = datumblok, titel/detail, `StickerChevron`, afvinkknop
  (`duties-assignment-<id>-done`, labels "Afvinken als gedaan"/"Toch niet gedaan" zoals nu). Datumblok, titel, detail,
  maten en het GEDAAN-label ongewijzigd. VoiceOver: de kaart is één knop ("ma 12 okt / titel / wie"), afvinken een eigen knop.
- Venster: `showDutyEditSheet(onDelete:)` / `DutyEditForm.onDelete`; `DangerButton` `duty-edit-form-delete` onder Opslaan,
  vraag "Verwijder de beurt van {datum}?" (`confirmDuties`, dezelfde als vroeger bij de prullenbak); een fout blijft in het
  venster (`duty-edit-form-error`). Scherm: `_edit` met `deleted`-vlag → toast "Verwijderd" of "Opgeslagen"; `_delete` weg.
- Bijvangst: smal-ax5 liep vóór de wijziging 26 px over (GEDAAN-label naast drie knoppen); nu niet meer.

**Bestanden** (`*` = had al een open wijziging)
- `lib/features/duties/presentation/duties_screen.dart`* (`_AssignmentSticker` tussenvorm; `_edit` met `onDelete`; `_delete` weg)
- `lib/features/duties/presentation/widgets/duty_assignment_sheet.dart`* (`onDelete`, `_delete`, `DangerButton`)
- `lib/l10n/arb/duties_nl.arb`* (weg: `dutiesEdit` "Wijzigen", nergens meer gebruikt)
- Tests: `test/features/duties/duties_screen_test.dart`* (wijzigen via tik op de kaart; verwijderen via het venster, annuleren
  stuurt niets; bordtest: geen potlood/prullenbak, pijltje vóór afvinken, kaart = knop; nieuw: "tik op de kaart opent Beurt
  bewerken; afvinken opent niets"; helper `_cardNode`), `test/features/duties/duty_sheets_test.dart`* (open via de kaart;
  Verwijderen = `DangerButton` onder Opslaan; nieuw: "verwijderen mislukt: het venster blijft open met de melding"),
  `test/a11y/hig_sheets_a_test.dart`* (`beurt-wijzigen` opent via `duties-assignment-120`)

Checks (hele werkboom): l10n `--no-gen`, pub get, l10n, format, analyze: exit 0. `flutter test --exclude-tags a11y`: 2855
groen. `--tags a11y`: 1198 groen. `pubspec.lock` ongewijzigd.

**Key decisions**
- De hele kaart is het tikvlak (`AppCard.onTap`, krimpt bij indrukken), niet alleen de tekst; de afvinkknop wint zijn eigen tik.
- "Jouw beurten" op het dienstenoverzicht (`duty_overview_screen.dart`, spelers) niet veranderd: daar zijn geen knoppen.

**Placeholder choices:**
- Pijltje 10 vóór de afvinkknop en 8 na de tekst (zoals `_GroupRow`); de afvinkknop staat 12 van de rechterrand.

**Runtime-unverified:** niet in de simulator bekeken: de kaart indrukken (krimpen) terwijl je op de afvinkknop tikt, en de
bevestiging boven het venster "Beurt bewerken" op een echt toestel.


## Slice: 7 — Eindcontrole van de Definition of Done
**Shipped:** geen codewijziging; alleen controle en deze handoff.
- **Beelden:** alle acht mappen `beelden/{6,11,12,13,7,9,2,10}/` hebben een samengesteld beeld en `los/` met `voor_`- én
  `na_`-beelden (10 ook `schets_*` en `10-dienstkaart.png`).
- **Bestandenlijsten met `*`:** aanwezig in de entries van slice 1 (6), 2 (11/12/13), 3 (7/9), 4 (2), 5 en 6 (10).
- **Ongemoeid:** `event_match_hero.dart` en `event_match_field.dart` geen diff t.o.v. HEAD; `agenda_b4.dart` (+ test) heeft een
  open wijziging van vóór deze taak (mtime 27-12 19:25, vóór OVERVIEW 22:03; eindpakket punt 13 "COMPLEET") en staat in geen
  enkele bestandenlijst hier; `striped_background.dart`/thema geen diff. `live_scoreboard.dart`: alleen commentaar + de
  voorwaarde voor de meekijkersregel (slice 4); veld, logo's, stand, klok, schaduw ongewijzigd.
- **Daan:** in alle 74 door deze taak aangeraakte bestanden (mtime na OVERVIEW) is het aantal Daan-aanroepen per lib-bestand
  gelijk aan HEAD; `FinesDaan` in het periodevenster kreeg alleen een `title`. Daan bij Tegen (live) is gebleven.
- **Werkboom:** geen `test/a11y/scratch_*`; `git log -1` = `a64759e`; `pubspec.lock` ongewijzigd.

Checks (hele werkboom): l10n `--no-gen`, pub get, l10n, format, analyze: exit 0. `flutter test --exclude-tags a11y`: 2855
groen. `--tags a11y`: 1198 groen.

**`[user-gated]` — acceptatielijst voor de gebruiker**
1. Akkoord op de dienstkaart volgens besluit (c) tussenvorm (`beelden/10/10-dienstkaart.png`).
2. Bekijken in de simulator en toesteltest, met de Runtime-unverified-punten als checklist:
   - 6: lijst Instellingen, onderdeel openen en terug met onbewaarde wijziging; clubkleur openklappen.
   - 11: Meer-regel "Profiel, vakantie en blessure" met echte features; Profiel met Afwezig bovenaan.
   - 12: tandwiel → "Periode afsluiten en nieuwe beginnen", naamvenster met toetsenbord.
   - 13: radje is bij openen al gevuld met wie aanwezig is, en blijft gevuld na een draai; "Wis" bij eigen groepje.
   - 7: "Ik heb een bestand" openklappen in het echte venster; volgorde tegenstander/datum/tijd eerst.
   - 9: tik op "Uitslag" op een echte verbinding (geen laadindicator tijdens het ophalen).
   - 2: Goal → spelerslijst en Wissel → Eruit → Erin (sheets op elkaar); belknop als enige actie vóór de aftrap; delen
     vanuit ⋯ op de iPad; `integration_test/cup_shootout_test.dart` (toestel + backend).
   - 10: groen plusje in de balk naast bel/terugknop; Boetesoorten → Boetesoort bewerken → bevestiging (vensters op
     elkaar); dienstkaart indrukken terwijl je afvinkt; bevestiging boven "Beurt bewerken".
3. Placeholder-keuzes uit de slices 1–6 nalopen (teksten, maten, iconen), en beslissen over committen per scherm
   (`git add -p` voor `*`-bestanden) en of `docs/slides/schermen-later/` in de repo mag.
