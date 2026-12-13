# Voortgang — stijl-kern

## Current state
Compacte waarheid; details en geschiedenis staan per slice in het log hieronder (nummer tussen haakjes).
- **Eén stijl, licht-only** (1): geen `AppDesign`/`isNextOf`. Licht is een tak in hetzelfde bestand (`if (!dark) return _board(…)`);
  donker rendert de oude boom. De bewuste uitzonderingen staan met slicenummer bij het donkere DoD-punt in `OVERVIEW.md`.
- **Fundament** (2): crème tokens (`sunken` `#f6f1e1`, `raised` `#fffdf4`, `ink` `#0c120d`, `inkSoft`, `muted`); maaibanen via
  `StripedBackground`, dus **nooit** `backgroundColor: t.sunken` op een Scaffold. Maten en kleuren uit `assistje_design.dart`:
  `stickerBorder` 1,5, `cardRadius` 18, `buttonRadius` 14, `shadow(StickerLift.card|button|dot)` 4/3/2, `pressedOffset`.
  Tekent iets ook in donker: `design.cardCorner|buttonCorner|fieldCorner` (donker 16/12/20; 36), niet de vaste maten.
- **Keuze gebruiker, wint van het bord** (4b): randen 1,5, titel 34 zonder streep, actieve pill in clubkleur; ander zon-geel blijft geel.
- **Regel 2:** tikbaar = schaduw, informeert = inkrand zonder. Een kaart met velden of schakelaars is plat; een kaart met tikbare rijen 4.
- **Kleur per soort:** gras winst/raak, roze `chosenAbsent` verlies/tegen/mis, wit gelijk, zon jij/onze/gekozen, perzik dienst/te laat;
  nooit rood (alleen letters in `dangerText`). Groene en donkerrode letters: `AssistjeDesign.gainInk`/`owedInk` (34). "Onze/jouw" rij in een lijst = zon-sticker (ronding 12, schaduw 2, marge 2/6).
- **Letters:** Archivo Black voor koppen en cijfers, cond-hoofdletters voor labels; grote bedragen krimpen (`FittedBox`), breken nooit.
- **Eén scheef ding** (2–3°) en **hooguit één Daan** per scherm, tab of sheet: uitleg of formulierfout bovenin; een veldfout klein onder
  het veld (`SettingsHint.boardErrorStyle`); een alleen-lezenmelding is een paneel (`SettingsNotice`).
- **Schermregels:** `ScreenHeader(titleKey: Key('placeholder-title'))`, zijmarge 18, tussenruimte 14; hoofdactie 52 (`SettingsSaveButton`).
  Wat de app meer weet dan het bord blijft staan. Copy van een bord in de feature-arb geldt ook in donker.
- **Bouwstenen** (3, 4) in `lib/core/widgets`: `AppTabPills`, `StickerIconButton`, `DayHeader`, `StickerDivider`, `YouTag`, `StickerSwitch`,
  `DaanToast`, `DaanBubble`, `EmptyState`, `TiltedTile`, `Podium`, `AppCard(tint:, lifted:)` (`color` = plat kaart-in-kaart),
  `AppOptionPicker.chipLabel`. Sheets (7): wit, inkrand, ronding 28; `showAppSheet(above:)` zet Daan erboven.
- **Gedeeld buiten core:** `settings_ui.dart` (`SettingsFieldLabel`, `SettingsDaan`, `SettingsTag`, `SettingsToggleRow`, `SettingsOptionTile`;
  22), `SettingsRow`/`SettingsGroup` (elk scherm ermee verandert mee), `event_sticker.dart` (`EventChoiceSticker`; 23), `FinesPill` (25),
  `DutiesDateBlock` (25), `live_board.dart` (32), `LightTeamMark` in `event/…/light_team_mark.dart`
  (wedstrijddetail en live; 34). Bevroren: `LiveButton`/`LiveTone` en de publieke API van `live_ui.dart`.
- **Deur-schermen** zijn altijd licht, zonder `if (dark)`: `door_board` (16), `join_board` (17), `signup_board` (20), `intro_board` (21).
- **Gebouwd:** alle 12 borden (5–16) en de ronde zonder bord (17–34), per slice in het log.
- **Core-restpunten** (35): sheettitel Archivo Black 20; een scrollende sheet neemt de zijmarge in het scrollvlak mee (schaduw blijft heel);
  leeg vakje en ongekozen pil met inkrand; initialen krimpen in het rondje; `LiveMinuteField` groeit mee met de tekst.
- **Schermlezer** (36): een knop met `Semantics(excludeSemantics: true)` krijgt zelf `container: true` en dezelfde `onTap` als de tik,
  anders valt de actie weg. Bewaakt in `test/core/widgets/semantics_tap_test.dart`.
- **Stand:** de drie gaten uit de eindreview zijn dicht (36). Alleen `[user-gated]` staat nog open.
- **Open, gebruiker:** simulatorreview naast het canvas, zie `ACCEPTANCE.md`. Een gekozen pil of knop in een formulier of op het wedstrijddetail is plat (keuze gebruiker, 13 december); tabs en de periodepillen van de boetepot houden hun schaduw, volgens het bord.
- **Tabbalk** ongewijzigd, vastgepind in `test/core/shell/tab_bar_unchanged_test.dart` (25). Een nieuwe glyph moet in alle vier de maps.
- **l10n:** keys in `lib/l10n/arb/<feature>_nl.arb`, dan `dart run tool/l10n.dart`; `app_nl.arb` en `generated/` zijn gitignored.
- **a11y** (`test/a11y`): meet tegen de donkerste baan; `contrastFalsePositives` alleen met reden en akkoord van de gebruiker. Screenshots:
  `HIG_SHOTS_DIR=<map> flutter test test/a11y/hig_audit_test.dart --plain-name "_events_412_lineup"`.
- **Verifiëren:** `export PATH=~/development/flutter/bin:$PATH`; `flutter analyze`, `flutter test`, `dart format --set-exit-if-changed lib
  test integration_test`. Bordtests: `test/features/team/board_test_helpers.dart`, thema via `themeModeProvider.notifier`.

## Slice 1: de klassieke tak opgeruimd (10 december 2026)
- Shipped: klassieke takken weg uit 92 bestanden in `lib/` (core/widgets, core/shell en alle
  features), plus de ongebruikte klassieke widgets (o.a. `EventCard`, `RsvpButton`,
  `BirthdayCard`, `AttendanceRowTile`/statussheet, `AccountCard`, `TeamsCard`,
  `DeleteAccountCard`, de glazen tabbalk, het klassieke scorebord, `LiveEmojiPicker`).
  Bevestigen is op beide platformen de sheet. Tests omgezet naar de enige stijl; klassiek-only
  tests verwijderd. Integratietests (`rsvp_test`, `login_test`, `support/app.dart`) op de
  B4-keys. `docs/slides/nieuwe-stijl` is hierin opgegaan.
- a11y-fixes (stonden al in productie sinds 4 december): tijdlijnregels live 40 → 44 pt
  (ruimte ertussen kleiner, niets verschuift); formatiechips opstelling 42 → 44 pt (rand als
  `foregroundDecoration`); tikvlak "Foto verwijderen", naam/e-mailveld
  (`SettingsFieldRow(textField:)`) en vaste-dagpillen ≥ 44 pt; pushschakelaars op Profiel en
  in `notification_preferences_screen` krijgen een VoiceOver-label; bevestigingssheet
  `scrollable: true` (liep bij AX5 op se 231 px over).
- Key decisions: contrastmeldingen die aantoonbaar meetfouten zijn (tekst onder de vervagende
  kop/tabbalk, 44 pt-tikvlak rond een dunne link) staan met reden in `contrastFalsePositives`.
- Notes / leftovers:
  - Live toont de naam van het deel ("2e helft") nergens meer (klassiek-only, sinds 4 dec);
    check uit `sport_parity_test` gehaald. Terugbrengen hoort bij het bord Wedstrijd live.
  - Daans ballon (`presenter-note`) blijft na een aanmelding over de knoppen van de
    pushvraag-sheet liggen; tests tikken hem weg. Meenemen bij de Daan-bouwstenen.
  - Dode parameters: `appSwitch(activeTrackColor:)`, `AppTabPills.darkTrack`,
    `StickerCheckTile.dense`, `AppButtonBase.border`; ongebruikte `glass*`-tokens; `AppIconCard`
    en `ProfileCardHeader` alleen nog via `test/core/app_icon`. Ongebruikte l10n-keys o.a.
    `liveBadge`, `liveStatusReport`, `liveReact`, `attendanceNoGuests`, `settingsSwatch*`,
    `profileTeamsBody`, `dutyOverviewEmptyTitle`.
  - De vijf agent-worktrees in `.claude/worktrees/` kunnen weg.
- Runtime-unverified: alleen de agenda is in de simulator bekeken (start goed, ziet eruit als
  vóór de slice); de andere schermen en de a11y-fixes niet live doorgeklikt.

## Slice 2: fundament licht (10 december 2026)
- Shipped: crème tokens; vaste maaibanen onder elke pagina (`StripedBackground` +
  `StripedPageTransitionsBuilder`, Scaffolds in licht doorzichtig; 32 Scaffolds die zelf
  `t.sunken` zetten opgeschoond; kop-fade en Wrapped-afdekking op `t.sunken`); stickermaten uit
  één bron (`stickerBorder`/`cardRadius`/`buttonRadius`/`shadow(StickerLift)`/`pressedOffset`),
  alle ±30 aanroepers omgezet (`hardShadow`, `stickerDrop`, `stickerRadius`, `AppCard.lip` weg);
  `AppCard`, `SettingsGroup` en agendarijen als sticker (inkrand + schaduw 4, ingedrukt schuiven);
  knoppen ronding 14, rand 2,5, schaduw 3 (verticale padding 5 zodat sm 36 hoog blijft);
  invoervelden crème-wit. Nieuwe test `test/core/widgets/striped_background_test.dart`
  (banen scrollen niet mee, gepusht scherm krijgt ze, donker geen banen, maten, AppCard).
- Key decisions:
  - Scaffold licht doorzichtig i.p.v. crème: anders zijn de banen onzichtbaar. DoD-regel
    hierop aangepast.
  - Tabbalk krijgt zijn oude lichte grijzen vast mee (`tabBarTokens`), zodat hij ongewijzigd blijft.
  - Kaarten met tikbare inhoud (groepen, lijsten) krijgen schaduw, net als `.grp`/`.stk` op de
    borden; alleen echt informerende kaarten `lifted: false`.
  - a11y-contrast meet tegen de donkerste baan (`debugSolidGround`), niet tegen de banen.
- Notes / leftovers:
  - In donker worden randen 2,5 i.p.v. 2 (één bron voor `stickerBorder`); schaduwen in donker
    ongewijzigd. Wil je donker exact houden, dan een `borderWidth`-getter per modus.
  - Veel plekken tekenen nog eigen randen van 2/1,5 en rondingen 8–16 (scoretegels, pills,
    chips); die volgen in fase 2/3 per bouwsteen of bord.
  - Drie voetregels op Profiel (scrollend Android-geval) als contrast-uitzondering: halve pixel na
    scrollen.
  - Leftovers slice 1 staan nog open (deelnaam live, Daan-ballon over pushvraag, dode parameters,
    ongebruikte l10n-keys, agent-worktrees).
- Placeholder choices: lijntinten `#e3dcc6`/`#eee8d5`/`#e9e2cc` en `inkSoft` `#2a332c` staan niet
  op de borden; graag beoordelen in de simulator.
- Runtime-unverified: alleen de agenda live bekeken (iPhone 18 Pro, klopt met het stickervel);
  profiel alleen via de audit-screenshots; overige schermen, Android en het indrukgedrag niet live.

## Slice 3: bouwstenen voor lijsten en formulieren (10 december 2026)
- Shipped: de acht bouwstenen van fase 2a. Paginatitel met gele markeerstreep (`MarkedTitle`,
  per regel geschilderd); segmenten als witte plank met gele actieve sticker (alle 12 aanroepers
  gaan mee); `StickerIconButton` (44, rand 2,5, ronding 14, schaduw 3, indrukken, koraal badge) op
  bel/terug/logo/acties van de shell en de agenda-knoppen kalender en wedstrijdprogramma;
  `DayHeader` (zwart nummerblokje), gebruikt door `AgendaDayHeader`; `StickerDivider` in
  `SettingsGroup` en mechanisch in 27 featurebestanden (43 haarlijnen tussen kaartrijen);
  `YouTag` bij je dienst in de agenda; invoerveld inkrand 2,5/ronding 14 (focus clubkleur);
  `StickerSwitch` 54×32, bolletje 23. Test `test/core/widgets/bouwstenen_test.dart` (licht + donker),
  segmenttest in `app_pill_test`; bel-, segment- en Jij-verwachtingen bijgewerkt.
- Key decisions:
  - Donker blijft per bouwsteen expliciet de oude vorm (`if (dark)`), ook voor nieuwe widgets
    (`YouTag` donker = de oude clubkleurpil, icoonknop donker = rond knopje of glazen pill).
  - Badge volgt CSS: `top/right: -9` gemeten binnen de rand, dus 6,5 buiten de knop.
  - `StickerAddButton` (ronde plus in clubkleur) blijft: teamkleur = hoofdactie.
- Notes / leftovers:
  - "Jij" bij Stats (wit op het bord) en `duty_card.dart` niet omgezet: horen bij hun bord.
  - Leftovers slice 1/2 staan nog open (deelnaam live, Daan-ballon over pushvraag, dode
    parameters zoals `AppTabPills.darkTrack`, ongebruikte l10n-keys, agent-worktrees).
  - Andere schermtitels (Ranking 38, Stats 38, Poule 40) gebruiken `ScreenHeader` nog niet.
- Placeholder choices: streepjes 6 met gaten 4; focusrand invoerveld in clubkleur (bord toont
  geen focus); uit-baan schakelaar `#e9e4d2` letterlijk van het bord.
- Runtime-unverified: agenda live bekeken in de simulator (klopt met het bord); profiel alleen
  via de audit-screenshot (stippellijnen, schakelaar, icoonknoppen kloppen). Omrande invoervelden
  (inloggen, formulieren), `YouTag`, indrukgedrag en Android niet live gezien.


## Slice 4: bouwstenen met karakter (10 december 2026)
- Shipped: fase 2b. Toast als `DaanToast` (zwart, ronding 16, harde schaduw 4 in soortkleur, Daan in
  vakje 32×40 met padding 5/3); alle `showAppToast`-aanroepers en `showPresenterNote` gaan mee (licht).
  `DaanBubble` (wit, rand 2,5, ronding 18/18/4/18, schaduw 3, 15 vet bij Daan ≥ 84, anders 14).
  `EmptyState` licht = `DaanBubble` (titel + toelichting, Daan 96) + actie: alle 74 lege staten.
  `TiltedTile` (wit, rand 2,5, ronding 12, schaduw 3, Archivo Black 26, −2°; met vaste maat/`angle: 0`
  bruikbaar als scoretegel) als aftraptijd in het agendaveld (licht; donker houdt `_ScoreTile`).
  `Podium` (2-1-3, blokken 78/112/58 ijs/zon/perzik, kroontje −10°, winnaarskolom flex 1,15).
  Leftover slice 1 opgelost: een sheet sluit Daans kaartje (`showAppSheet` → `hidePresenterNote`).
  Tests: nieuw `karakter_test.dart`; `app_toast_test`, `empty_state_test`, `next_widgets_test`
  (icoon-lege-staat nu donker), `agenda_b4_test` bijgewerkt. 2147 tests groen, analyze/format schoon.
- Key decisions:
  - In licht laat `DaanToast` altijd Daan zien, ook bij `presenter: Presenter.assistje`.
  - `EmptyState.icon`/`glyph` blijven in de API (donker gebruikt ze); niet weghalen zolang donker ongewijzigd is.
- Notes / leftovers:
  - `Podium` is nog nergens ingebouwd (Ranking, fase 3). `PresenterSays` (onboarding, ballon links
    met puntje) bestaat naast `DaanBubble`; samenvoegen kan bij het onboardingbord/de laatste ronde.
  - De score in het agendaveld gebruikt nog `_ScoreTile` (cond 32, rand 2); bord Wedstrijd heeft
    54×64-tegels: meenemen bij Wedstrijd live.
  - Leftovers slice 1/2/3 verder open (deelnaam live, dode parameters, ongebruikte l10n-keys, agent-worktrees).
- Placeholder choices: fouttoast **perzik** (roze viel als schaduw weg op crème), infotoast **ijs**;
  ballon volgens Afmelden/Meldingen (ronding 18, schaduw 3), niet de heldballon van het stickervel
  (20/4); op het podium staat alleen het kroontje scheef; Daans kaartje verdwijnt direct als de
  pushvraag-sheet opent (de cheer is dan maar even te zien).
- Runtime-unverified: niet in de simulator. Gezien via een losse render (lege staat, toasts, tegel,
  podium, ballon; tijdelijk testbestand, weer weggehaald) en de audit-shot `promax-1x_agenda`
  (schuine aftrap klopt met het bord). Animatie van toast/kaartje en een lege staat in een echt scherm niet live.

## Slice 4b: dunnere randen, rustiger titel, pill in clubkleur (10 december 2026)
- Shipped: `AssistjeDesign.stickerBorder` 2,5 → 1,5 (alle stickerranden; ook de losse 2,5 in
  `signup_training_step.dart` volgt nu de constante). `MarkedTitle` tekent geen gele streep meer
  (de `_MarkPainter` is weg) en staat standaard op 34 (`ScreenHeader.fontSize` ook 34). De actieve
  optie van `AppTabPills` is in licht én donker de clubkleur met `primaryContrast` (licht houdt
  inkrand en schaduw 2). Tests bijgewerkt in `bouwstenen_test`, `app_pill_test`,
  `striped_background_test`.
- Key decisions: wens van de gebruiker gaat boven het bord: randen 1,5, titel 34 zonder streep,
  actieve pill in clubkleur; alleen de pill, het overige geel blijft.
- Notes / leftovers: de klassenaam `MarkedTitle` klopt niet meer (geen markering); hernoemen kan
  later. Ranking-slice nog niet begonnen.
- Verificatie: `flutter analyze` schoon, `flutter test` groen (2147), format schoon; screenshot via
  de hig-audit (agenda, licht) bekeken: titel zonder streep, AANKOMEND in clubgroen met witte tekst.

## Slice 5: Ranking volgens het bord (10 december 2026)
- Shipped: Ranglijst gebouwd in slice 5. Licht: titel via `ScreenHeader` (34, geen icoon),
  zijmarge 18, segmenten 20 erboven-onder; per ranglijst een kop (Archivo Black 20, glyph 26) los
  op de grond, `Podium` 2-1-3 met label "1E/2E/3E" (`hallOfFamePlace`, nieuwe l10n-key), foto via
  `PodiumPlace.avatar` (anders initialen in blokkleur); plek 4+ als `AppCard`-stickergroep met
  `StickerDivider` en `.lr`-rijen (plek cond 20, avatar 34 inkrand, waarde Archivo Black 18);
  jouw rij zon-geel met "Jij", op het podium een recht `YouTag` "JIJ" i.p.v. je naam; lege
  ranglijst = `EmptyState` (Daan). 28 tussen de ranglijsten. `Podium`/`PodiumPlace` kregen
  `onTap`, `tapKey`, `semanticsLabel`, `youLabel`. Donker (`HofCard` + oude sokkels) ongewijzigd.
  Tests: `hall_of_fame_next_test` (podium-bouwsteen; nieuw: volgorde 2-1-3, stickergroep met
  stippellijnen, "Jij" geel op podium en in de rij). 2148 groen, analyze/format schoon.
- Key decisions:
  - "Jij" komt uit het profiel (bestaande `GET /teams/{id}/profile`); de HoF-API heeft geen
    `my_player_id`. Zonder profiel niemand geel.
  - Op het podium staat "Jij" recht (`tilt: 0`): het kroontje is het scheve ding.
  - Winnaarslabel is altijd de plaats ("1E"); "Topscorer" kent de app alleen als API-titel.
- Notes / leftovers:
  - Plek 4+ blijft achter de uitklapknop (bord toont ze altijd); je gele rij zie je pas na
    uitklappen. Te heroverwegen met de gebruiker.
  - Vlag-minuten op het podium alleen voor de schermlezer; in de rij naast de waarde.
  - `StatsScreenTitle` (stats_ui) gebruikt de HoF nu alleen nog in donker; Stats volgt in zijn bord.
  - `AppTabPills.darkTrack` nog steeds dode parameter. Overige leftovers slice 1–4 open.
- Placeholder choices: lucht 28 tussen ranglijsten; de lege staat (Daan, padding 40) is groot
  tussen twee ranglijsten; graag beoordelen.
- Runtime-unverified: niet in de simulator. Gezien via `hig_audit_test --plain-name hall-of-fame`
  (promax-1x): titel, pill, koppen, podium en Daan kloppen. Uitklappen, de gele rij, tikken en
  Android niet live.

## Slice 6: Wedstrijd live volgens het bord (10 december 2026)
- Shipped: Wedstrijd gebouwd in slice 6. Licht (`lib/features/live/presentation/`): kopregel met de
  wedstrijd in cond 15 en het zwarte LIVE-label (`LiveChip`, koraal stipje) zolang er gespeeld wordt;
  zijmarge 18, lucht 14. `LiveField` (in `live_scoreboard.dart`): veld als eigen sticker, ploegrondjes
  54 (wij clubkleur met initialen of logo op wit), bordje met tegels 54×64 (`TiltedTile`, onze tegel
  zon-geel) dat als geheel −2° scheef staat, daaronder de klok: zwart blokje met groene cijfers
  (`AssistjeDesign.grass`, cond 14, `mm:ss`). Daaronder een witte `AppCard` (`live-panel`) met
  meekijkers (oog in ijs) + meldingenknop (44, getekende bel, zon-geel als aan), deelregel (zin 14
  inkSoft, knop 44) en voor beheerders klokbediening + "Gebeurtenis", gescheiden door `StickerDivider`.
  Tijdlijn: kop "Tijdlijn" (Archivo Black 22, nieuwe l10n `liveTimelineTitle`), elk moment een sticker
  (minuut cond 22, icoon 30, wie Archivo Black 16, wat 13 muted, duimpjes rechts als `.thumb`, de jouwe
  zon-geel met schaduw 2); tegendoelpunt en eigen doelpunt roze (`chosenAbsent`); niet tikbaar = rand
  zonder schaduw; lege tijdlijn = `EmptyState` (Daan). `LiveNotice` licht perzik met inkrand (schaduw
  als tikbaar); speelduurknop licht een stickerknop. `TiltedTile` kreeg `minWidth`/`minHeight` (groeit
  mee met twee cijfers en grote tekst, vult geen ruimere ouder).
  Tests: `live_next_test` groep "bord Wedstrijd (licht)" (scheef bordje −2°, gele eigen tegel, zwarte
  klok met groene cijfers, roze tegengoal met "De Buren · 1–1", schaduw alleen als tikbaar, Daan bij
  lege tijdlijn, donker houdt `MatchStickerCard`/`EventMatchField`); `karakter_test` minimummaat.
  Bestaande live-tests bijgewerkt (klok `12:00`, namen op het veld in hoofdletters, ondertitel met
  stand, moment van de tegenstander zonder kanten). 2155 groen, analyze/format schoon.
- Fix uit slice 5: `hallOfFamePlace` stond alleen in het gegenereerde (gitignored) `app_nl.arb`; nu in
  `lib/l10n/arb/stats_nl.arb`. Een verse checkout had niet gebouwd.
- Key decisions:
  - De klok toont `mm:ss` zoals het bord (`67:12`), niet meer `12'`/`45+2'`; blessuretijd is voor
    kijkers dus niet apart zichtbaar. Donker houdt `labelAt`.
  - De naam van het deel ("2e helft") niet teruggebracht: het bord toont hem niet (leftover slice 1
    hiermee gesloten als n.v.t.).
  - Licht: één kolom zonder thuis/uit-kanten; wie het is staat in de titel (tegenstander: hun naam).
  - Titel van een goal = de scorer, niet "Goal Sem": de sportterm verschilt per sport. Onze goal-rij
    wit zoals het bord (niet veldgroen zoals NEXT_SLIDE suggereerde).
  - Duimpjes staan naast de tikbare regel, niet erin (geen geneste knoppen voor VoiceOver).
- Notes / leftovers:
  - `LiveShootoutBoard` (strafschoppen) en de "volgend deel"-strook (`t.raised`) niet aangepast: niet op
    het bord, voor de laatste ronde.
  - De middencirkel van het bord valt buiten het veld (onzichtbaar in de CSS), dus niet gemaakt.
  - "Live" staat zowel als topbartitel als LIVE-label; de shell-titel blijft (tests lezen hem).
  - a11y: deelregel als contrast-uitzondering in `strafschoppen` (se: onder de zwevende tabbalk).
  - Overige leftovers slice 1–5 open (dode parameters zoals `AppTabPills.darkTrack`, ongebruikte
    l10n-keys, agent-worktrees, `MarkedTitle` hernoemen, HoF-uitklapknop).
- Placeholder choices: meldingsvlak perzik (bord toont het niet); LIVE-label ook naast de topbartitel;
  scorer als titel; duimpjes max. 124 breed rechts (meer dan twee lopen door op een tweede regel).
- Runtime-unverified: niet in de simulator. Gezien via de audit-shots (`promax-1x`, `se-ax5`,
  `+beheer`, `+strafschoppen`): klopt met het bord. Tikken/indrukken, de lopende klok, emoji in de
  duimpjes en Android niet live.

## Slice 7: Afmelden en Meldingen volgens het bord (10 december 2026)
- Shipped: Afmelden gebouwd in slice 7. Meldingen gebouwd in slice 7.
  - **Sheetvlak** (`app_sheet.dart`, keuze gebruiker: alle sheets): in licht wit met inkrand rondom
    behalve onderaan, ronding 28, zwarte greep 46×6 (marge 16), geen zachte schaduw. Nieuw
    `showAppSheet(above:)`/`AppSheet.above`: staat boven de sheet en valt er `aboveOverlap` 14 over (de
    sheet wordt erna getekend, dus ligt over Daans onderkant); telt mee in de 88 %; alleen licht en niet
    zolang het toetsenbord open is. Donker ongewijzigd.
  - **Afmelden** (`absence_reason_sheet.dart`): Daan 104 met "Balen! Wat is er?" rechts boven de sheet
    (22 van de kant). Titel Archivo Black 26 in de sheet, daaronder cond 14 in hoofdletters
    "soort · dag · tijd" (`absenceReasonSubtitle`, nieuwe `eventKindLabel` in `event_card.dart`;
    agenda en eventdetail geven hem mee). Redenen in twee kolommen, chips ≥ 56 (wit, inkrand, ronding 14,
    glyph 26 + Figtree 700 16; gekozen = `chosenAbsent` + schaduw 3, `Semantics(selected)`). "OF TYP HET
    ZELF" cond 13; knop "Afmelden" `AppButtonBase` 52 hoog in de clubkleur. Sheet is `scrollable`.
    Nieuwe glyph `thermometer` voor "Ziek".
  - **Werking (keuze gebruiker, licht én donker):** een tik kiest een reden, nog een tik laat los,
    "Afmelden" verstuurt. Typen haalt de keuze weg; kiezen wist de getypte tekst.
  - **Meldingen** (`notifications_screen.dart`, `notification_tile.dart`): zijmarge 18, 12 tussen
    meldingen. "1 ONGELEZEN" als geel cond-labeltje (12, inkrand, pil; key `notifications-unread-tag`).
    Ongelezen = `AppCard` (schaduw 4) met groen stipje 12 met inkrand; gelezen = `Material` wit 55 % met
    rand inkt 45 %, geen schaduw (`NotificationTile.readFill`/`readBorder`). Titel Figtree 800 16, tekst
    14 `inkSoft`, datum cond 12 in hoofdletters, glyph 30 zonder vak. Onder een volledig geladen lijst
    Daan 80 met "Dat was alles. Je bent bij!" (`notificationsAllCaughtUp`, key `notifications-daan`).
    Veegachtergrond ronding 18.
  - Tests: nieuw `test/features/agenda/absence_reason_sheet_test.dart` (Daan boven de sheet en 14 over de
    rand, stickervlak, kiezen roze + schaduw zonder te versturen, typen/kiezen sluiten elkaar uit, Daan weg
    bij toetsenbord, donker zonder Daan, subtitelregel); `notifications_screen_test` groep "bord Meldingen
    (licht)" (sticker vs gelezen, stip, geel label, Daan onder de lijst en niet in donker, niet zolang er
    meer te laden is). Reden-flows in `agenda_screen_test`, `event_detail_screen_test` en
    `integration_test/rsvp_test.dart` tikken nu ook op "Afmelden". 2164 groen, analyze/format schoon,
    a11y: sheets 252 en schermen 144 groen.
- Key decisions:
  - Niet-gekozen redenen zonder schaduw (bord), ondanks regel 2: de gekozen chip springt eruit.
  - Alleen de afmeld-sheet heeft de grote titel; andere sheets houden hun kleine titel (laatste ronde).
  - In donker kreeg de gekozen chip een rand in de clubkleur (de keuzestand bestond daar niet).
- Notes / leftovers:
  - DoD-regel Daan: alleen de bank in de opstelling staat nog open.
  - Bestaande waarschuwing in `app_sheet_test` ("omlaag slepen", greep-hittest) was er al; niet aangepakt.
  - Overige leftovers slice 1–6 open (dode parameters zoals `AppTabPills.darkTrack`, ongebruikte
    l10n-keys, agent-worktrees, `MarkedTitle` hernoemen, HoF-uitklapknop).
- Placeholder choices: `thermometer`-tekening van het bord (niet uit vogels3); Daan verdwijnt bij open
  toetsenbord; stip, label en gelezen-rand 1,5 i.p.v. 2; datumregel in `muted` (`#4a544c`, bord `#3a443d`).
- Runtime-unverified: niet in de simulator. Gezien via de audit-shots `promax-1x`/`se-ax5` van
  `events_412+reden` en `notifications`, plus `promax-1x_events_412+carpool` (nieuw sheetvlak op een
  andere sheet). Tikken/kiezen, het toetsenbord, vegen, gelezen meldingen (staan niet in de fixture) en
  Android niet live; `integration_test/rsvp_test.dart` aangepast maar niet gedraaid.

## Slice 8: Opstelling volgens het bord (10 december 2026)
- Shipped: Opstelling gebouwd in slice 8. Licht (`lib/features/lineup/presentation/`):
  - **Grond:** Scaffold doorzichtig (zette `t.sunken`, de banen waren onzichtbaar).
  - **Opbouw** (`_stickerBody`): 18 van de kant, 14 ertussen. Formatiekeuze = `AppTabPills` (fullWidth bij
    ≤ 4, anders schuivend; cond 15 via nieuwe `AppTabPills.labelSize`), actieve in de clubkleur. Veld in de
    verhouding van het bord (350/354 van de breedte), krimpt als de bank anders niet past maar niet onder
    230 (`_minFieldHeight`): dan schuift de pagina (`CustomScrollView` + `SliverFillRemaining`,
    `ClampingScrollPhysics`, dus geen scroll als het past).
  - **Veld** (`_StickerField`): inkrand 1,5, ronding 18, schaduw 4 (alleen voor bewerkers); statuslabel
    rechtsboven 16/14 in cond 11 hoofdletters ("2/6 · OPGESLAGEN"). `fieldPainterFor(variant, sticker:)`:
    voetbal licht = banen 35 `#61f6a9`/`#55eb9c`, witte lijnen 3 op 85 % (buitenlijn 10/ronding 6,
    middenlijn, cirkel 84, strafschopgebieden 44 % × 62).
  - **Spelers:** `PlayerDot` (rondje 50 wit, inkrand, schaduw 2, initialen Archivo Black 15 of foto, zwart
    rugnummerpilletje op −6/−6; vak 62×58 zodat badges tikbaar blijven) + `NamePill` (cond 11 hoofdletters).
    C in `lineupCaptainFill` `#ffc93c` met inkrand. Lege plek: 46, `DashedCirclePainter`, wit 50 %.
    Tegels licht 90×80 (donker 84×72).
  - **Bank:** `AppCard` (`lineup-bench-card`, padding 12/14/14, schaduw alleen voor bewerkers), Daan als
    heel poppetje (`PresenterAvatar` 45), kop cond 14, hint Figtree 13 `muted`; perzik plank (16, inkrand,
    ronding 6) staat stil over de hele breedte op 22 onder de rondjes; tegels 90 breed met hetzelfde
    `PlayerDot`. Slepen erboven: groep zon-geel. Daans tip ongewijzigd.
  - Tests: groep "bord Opstelling (licht)" in `test/features/lineup/lineup_screen_test.dart` (doorzichtige
    Scaffold, veld als sticker + verhouding, spelerrondje, stippelplek, segmenten ≥ 44, Daan en plank,
    kijkstand zonder schaduw, donker de oude vorm). Bestaande tests op hoofdletters/tikken via tekst.
    2172 groen, analyze/format schoon, a11y opstelling + deelsheet groen.
- Key decisions:
  - Hints in zinsvorm zoals het bord ("Tik of sleep om op te stellen") in `lineup_nl.arb`: geldt ook donker.
  - Kijkstand: veld en bank rand zonder schaduw (regel 2).
  - Tikken op een formatie in tests via `find.text('1-4-4-2')`; `lineup-formation-*`-keys bestaan alleen
    nog in donker. Labels en namen op het veld zijn hoofdletters (`.cond`).
- Notes / leftovers:
  - DoD-regel Daan nu helemaal af.
  - Hockey/korfbal/volleybal/neutraal: sticker-kader wel, tekening (verloop, vignet) nog de oude; ronde
    zonder bord.
  - Keeper en centrale verdediger overlappen op kleine toestellen (posities uit de API, was er al).
  - Een eerste volle testrun gaf 1 fout die bij herhalen niet terugkwam (run duurde 8:40 i.p.v. 2:21; welke
    test is niet bewaard). Bij een volgende rood eerst opnieuw draaien.
  - Overige leftovers slice 1–7 open (dode parameters zoals `AppTabPills.darkTrack`, ongebruikte l10n-keys,
    agent-worktrees, `MarkedTitle` hernoemen, HoF-uitklapknop).
- Placeholder choices: aangetikte speler amber ring 3; slepen boven de bank kleurt hem zon-geel; C-, wissel- en
  weghaalknopjes met inkrand (weghalen blijft rood); "aangepast na delen" amber-800 i.p.v. amber-300 (leesbaar
  op crème); minimale veldhoogte 230.
- Runtime-unverified: niet in de simulator. Gezien via `hig_audit_test --plain-name _events_412_lineup`
  (`promax-1x` klopt met het bord; `se-ax5` schuift met veld 230). Maaibanen (audit toont effen crème),
  slepen, de sleep-preview, schuiven op SE en Android niet live.

## Slice 9: Stats volgens het bord (10 december 2026)
- Shipped: Stats gebouwd in slice 9. Licht (`lib/features/stats/presentation/`):
  - **Kop:** `ScreenHeader` (34, `placeholder-title`), zijmarge 18; export als `StickerIconButton` 44 (download,
    label "Exporteer", spinner tijdens exporteren; key `stats-export` op het tikvlak) naast de titel. Topbar ongewijzigd.
  - **Filterknoppen:** seizoen/periode/weergave als witte stickers (40 hoog, rand 1,5, ronding 12, schaduw 2,
    Figtree 700 14 + pijltje) in een `Wrap` (`stats-filters`, 8 ertussen), tikvlak 44. Nieuw
    `AppOptionPicker.chipLabel` (licht: toont alleen de keuze, VoiceOver leest `buttonLabel`) en
    `SeasonPickerButton.compact`; Ranking en Instellingen gebruiken ze niet en blijven gelijk.
  - **Spelerskaart** (`StatsPlayerCard._light`): `AppCard` padding 14/16, 14 tussen kaarten; jouw kaart via
    nieuw `AppCard.tint` zon-geel (blijft sticker). Avatar 46 met inkrand, initialen Archivo Black 14 op lila/ijs
    om en om per plek (`statsAvatarFill`, nieuw `AppAvatar.background`/`initialsStyle`). Naam Figtree 800 17,
    rugnummer `#7` als zwart cond-pilletje, "Jij" = `YouTag(fill: wit, tilt: −3)`, daaronder "positie · titel" 13
    `inkSoft` (titels houden `TitleIcon`).
  - **Opkomst:** twee kolommen (14 ertussen), label + percentage cond 12 inkt, `StickerBar` 14 hoog; vulling
    `attendanceKindColor`: training lila, wedstrijd veldgroen, onder 60% perzik. Geen tekeningen bij de balken.
  - **Cijfers** (`_Figures`) onder een `StickerDivider`: één cijfer zoals het bord ("610 MINUTEN · 8
    WEDSTRIJDEN", Archivo Black 28 + cond 13, nieuwe l10n `statsTileMinutesLong`); meer cijfers (doelpunten,
    assists, vlag) in gelijke kolommen, getal 28 (schaalt omlaag) met cond 12 eronder.
  - **Rechts in de kop** blijven vormstipjes (licht: stickertjes 10 met inkrand; veldgroen/roze/ijs/wit),
    kaarten (inkrand) en de gesorteerde waarde (Archivo Black 18).
  - Tests: `stats_next_test` groep "bord Stats (licht)" (ScreenHeader + export, filterknoppen als sticker ≥ 44,
    sticker- en gele kaart met scheve witte Jij, avatar, balken, groot minutencijfer, kolommen, vormstipjes,
    donker de oude vorm) en `attendanceKindColor`. `stats_screen_test` (periodeknop toont "Heel seizoen") en
    `stats_export_screen_test` (icoonknop met label) bijgewerkt. 2181 groen, analyze/format schoon, a11y `_stats`
    (se/promax, 1x/ax5) groen.
- Key decisions:
  - Cijfers die het bord niet toont (doelpunten, assists, vlag, vorm, kaarten, medaille, gesorteerde waarde)
    blijven staan, in de stijl van het bord: weglaten kost informatie.
  - In licht is de wedstrijdbalk nooit geel (60–79% was zon; zon = jij/winnaar). Donker houdt `attendanceStickerColor`.
  - Export als icoonknop van het bord in de kop van het scherm, niet in de topbar (non-scope).
- Notes / leftovers:
  - `StatsScreenTitle` wordt nu alleen nog in donker gebruikt (Stats en Ranking).
  - Bij AX5 zakt de exportknop onder de titel (gedrag van `ScreenHeader`); naam kort af ("Sam de …").
  - Overige leftovers slice 1–8 open (dode parameters zoals `AppTabPills.darkTrack`, ongebruikte l10n-keys,
    agent-worktrees, `MarkedTitle` hernoemen, HoF-uitklapknop).
- Placeholder choices: export zonder het woord "Exporteer" (alleen icoon); avatarkleur om en om lila/ijs per
  plek (betekenisloos); vormstipjes in soortkleuren (niet op het bord); cijferkolommen met cond 12 i.p.v. 13
  (anders past "MIN · 8 W." niet in vier kolommen).
- Runtime-unverified: niet in de simulator. Gezien via de audit-shots `promax-1x_stats` (klopt met het bord:
  filters, gele kaart, lila/ijs, balken, 610) en `se-ax5_stats`. Indrukken, de exportspinner, het deelmenu,
  meer dan één cijferkolom op een echt toestel en Android niet live.

## Slice 10: Poule volgens het bord (10 december 2026)
- Shipped: Poule gebouwd in slice 10. Licht (`lib/features/poule/presentation/`):
  - **Kop:** `ScreenHeader` (34, `placeholder-title`), zijmarge 18 (donker 12); ondertitel Figtree 600 15 inkt,
    "BIJGEWERKT …" cond 12 hoofdletters `muted`, 6 ertussen; 14 tot de segmenten en 14 eronder (donker 12).
    Segmenten klopten al (cond 14, 40 hoog, tikvlak 44).
  - **Stand** (`PouleStandingTable._sticker`): `AppCard` padding 4/0/6; kopregel 34 cond 12 `muted`; kolommen via
    `_StandingColumns` (26 / flex / 26 / 38 / 34, 6 ertussen; groeien tot 1,4× mee met de tekst, daarna `FittedBox`:
    cijfers breken niet meer af zoals "+1/0" bij AX5). Rijen 48, `StickerDivider` (inspring 6) behalve boven onze rij.
    Plek cond 17, naam Figtree 600 15 (ellips), G 15, +/- cond 15, P Archivo Black 17, alles inkt.
  - **Onze rij:** zon-geel, inkrand 1,5, ronding 12, schaduw 2, 50 binnen de rand, marge 2/6, naam 800. Op plek 1
    `_LeaderTag` "KOPLOPER" (cond 10, veldgroen, pil, +4°, key `poule-leader`) rechtsboven over de rand; ook in het
    VoiceOver-label (nieuwe l10n `pouleLeader` in `poule_nl.arb`).
  - **Logo** (`PouleLogo`, nieuw `own`): licht altijd een rondje met inkrand 1,5 buiten (keys `poule-logo`,
    `poule-logo-initials`); initialen Archivo Black size/3, wij wit op de clubkleur; met logo wit + `NetworkLogo`.
    Stand 30, wedstrijden 28.
  - **Uitslagen/Programma** (`PouleMatchDayCard._sticker`, geen bord): `DayHeader` (nummerblokje, weekdag, maand;
    nieuw `first`), zonder datum `SectionLabel`; wedstrijden in een `AppCard` 4/0/6 met stippellijnen; onze wedstrijd
    als zon-gele rij (key `poule-match-ours`, tikbaar naar de activiteit); verlies roze (`chosenAbsent`), donker
    houdt rood.
  - **Fix (licht én donker):** `_TeamName` mat clubnamen in de standaardletter van het platform i.p.v. Figtree en
    kortte ze te vroeg in ("Roda '… 3"); meet nu met `DefaultTextStyle.merge`.
  - Tests: groep "bord Poule (licht)" in `test/features/poule/poule_screen_test.dart` (kop via `ScreenHeader` + cond,
    marges 18/14, stand als sticker met stippellijnen, onze rij geel/schaduw 2/hoogte, Koploper +4° en alleen op plek 1,
    logo 30 met inkrand, wij in clubkleur, dagkop, onze uitslag geel, verlies roze zonder rood, tikken werkt, donker de
    oude vorm). 2186 groen, analyze/format schoon, a11y `_poule` (se/promax, 1x/ax5) groen.
- Key decisions:
  - Koploper alleen als `isOwn && position == 1` (geen nieuwe API-velden).
  - Uitslagen/Programma volgen de regels van het bord Poule: onze wedstrijd = zon (jij), uitslag = veld/roze.
- Notes / leftovers:
  - `AppTabPills.darkTrack: true` staat nog in `poule_screen.dart` (dode parameter, net als elders).
  - Bij AX5 valt "KOPLOPER" half over de "P" van de kopregel (labeltje groeit max. 1,5×).
  - Tijd/statustegels (`_Tile`) houden schaduw 2 hoewel ze alleen informeren; statusnoot onder een programma-
    wedstrijd ("Afgelast") blijft Figtree 12 `muted`.
  - Overige leftovers slice 1–9 open (dode parameters, ongebruikte l10n-keys, agent-worktrees, `MarkedTitle`
    hernoemen, HoF-uitklapknop).
- Placeholder choices: onze wedstrijd als zon-gele rij; agenda-dagkop zonder jaar; verlies roze; Koploper-rand 1,5
  (bord 2); kopregel in `muted` `#4a544c` (bord `#3a443d`).
- Runtime-unverified: niet in de simulator. Gezien via de audit-shots `promax-1x`/`se-1x`/`se-ax5` van `_poule`,
  `+uitslagen`, `+programma` (klopt met het bord). Tikken, verversen, echte clublogo's (audit toont initialen) en
  Android niet live.

## Slice 12: Boetepot volgens het bord (11 december 2026)
- Shipped: Boetepot: gebouwd in slice 12. Licht (`lib/features/fines/presentation/`):
  - **Kop:** topbar ongewijzigd (terug, titel, bel uit `ShellBar`), geen `ScreenHeader`. Zijmarge 18 (donker 12), 14 tussen de blokken.
  - **Periodes** (`_PeriodChip`, lokaal; `StickerChoicePill` ongemoeid): 40 hoog, ronding 12, inkrand 1,5, cond 14 hoofdletters. Gekozen in de clubkleur met schaduw 2, de rest wit zonder; tikvlak 44. De schuivende rij knipt de schaduw niet af (`Clip.none`). Tekst "Q3 2026 · AFGESLOTEN".
  - **Samenvatting** (`_SummaryCard._sticker`): `AppCard` padding 0, schaduw 4. Perzik band (inkrand 1,5 onderaan, 14/16, twee kolommen, gap 12): spaarvarken/munten 30, cond 12 label, Archivo Black 28 (krimpt via `FittedBox` i.p.v. af te breken; open `#8f1010`). Daaronder 12/16 één cond 12-regel `muted` "DEZE PERIODE · LOOPT SINDS 1 OKT. 2026", totalen Figtree 800 16. Badge en afsluitknop ongewijzigd (gedeeld via `_periodAction`).
  - **Sectiekoppen:** `FinesSectionTitle(board: true)`: cond 14, 4 van de kant, 18 erboven, 8 eronder (alleen licht; de sheets veranderen niet).
  - **Per persoon** (`_PeopleCard`/`_PersonRow`): één `AppCard` (padding 0, schaduw) met `StickerDivider`. Rij 10/14: avatar 40 met inkrand, lila/ijs om en om (`_avatarFill`), initialen Archivo Black 12, naam Figtree 800 16, regel 13 `muted`, totaal Archivo Black 17, pil "€ 2,50 OPEN" (cond 11, `chosenAbsent`, `#8f1010`, inkrand, 1/7). Jouw rij (`isMe`): zon-gele sticker (ronding 12, schaduw 2, marge 6/2), geen stippellijn erboven, even hoog en avatars in lijn. Rijen tikbaar (`fines-row-<key>`).
  - **Pot** (`_PotCard._sticker`): één `AppCard` padding 0 met stippellijnen. Glyph 30 (`_potGlyph`), titel 700 15, regel 13, bedrag Archivo Black 16 (erin `#0d5c34`, eruit `#8f1010`).
  - **Donker** ongewijzigd: `StickerChoicePill`, `MatchStickerCard` met gele band, losse `_PersonTile`-kaarten, oude pot.
  - Tests: groep "bord Boetepot (licht)" in `test/features/fines/fines_screen_test.dart` (8 tests, waaronder donker de oude vorm). Bestaande tests aangepast aan de nieuwe copy; `fines_management_screen_test` leest de perioderegel als één cond-regel. 72 fines-tests groen, analyze/format schoon, a11y `_fines` en `hig_sheets_b` groen.
- Key decisions:
  - Copy van het bord in `fines_nl.arb` (geldt ook in donker, zoals bij slice 8): `finesPeriodClosed` "{name} · afgesloten", `finesStaff` "staf", `finesNotCounting` "telt niet mee".
  - Perioderegel zonder naam (die staat in de kiezer). Met maar één periode is er geen kiezer, en dan staat de naam er wel in.
  - De pot heeft voor spelers geen schaduw (regel 2) en voor de penningmeester wel. Het bord tekent hem met schaduw.
  - Bedragen in de band krimpen bij grote tekst, net als bij Poule. In de oude vorm brak "€ 37,5 / 0" bij se-ax5.
  - Periodes als lokale widget, niet `AppTabPills`: het bord heeft losse stickers zonder plank.
- Notes / leftovers:
  - De boetesheets (`fine_*_sheet.dart`, `period_name_sheet.dart`, `person_fines_sheet.dart`, `pot_entry_sheet.dart`) en het Beheer-menu (`_ManageTile`) hebben nog de oude vorm: ronde zonder bord.
  - `#8f1010`/`#0d5c34` staan lokaal in fines (`_owedInk`/`_gainInk`), net als in agenda/savings/duties. Kandidaat voor een token.
  - Bij AX5 op SE kort de naam af en valt de sticker "Q3 2026 · AFGESLOTEN" deels buiten beeld (de rij schuift).
  - `fine_edit_sheet.dart` staat in de diff, maar dat komt uit eerder werk op de branch (laatst gewijzigd 10 december om 10:00). Deze slice heeft hem niet aangeraakt.
  - De eerste a11y-run duurde 18 min, omdat hij wachtte op het compileren door parallelle siblings. Een half af `duties_screen.dart` van een sibling brak tussendoor even de compilatie.
- Placeholder choices: een positieve boeking met de hand = munten, uitgave = bier, onbekende soort = munten; avatarkleur lila/ijs om en om per rij; perioderegel in `muted` `#4a544c` (bord `#3a443d`); jouw rij zon-geel (het bord toont hem niet); "Rik Groen #10" met één spatie (was twee).
- Runtime-unverified: niet in de simulator bekeken. In de audit-shot `promax-1x_fines` klopt het scherm met het bord. In `se-ax5_fines` blijven de bedragen op één regel. De penningmeesterweergave en de gele rij zijn alleen in widgettests gezien. Indrukken, verversen, periode wisselen en Android niet live.

## Slice 13: Diensten volgens het bord (10 december 2026)
- Shipped: Diensten gebouwd in slice 13. Licht (`lib/features/duties/presentation/`), alleen `DutiesScreen` (`/duties`):
  - **Opbouw** (`_boardContent`): zijmarge 18 (donker 12), 14 tussen de blokken. De kop (terug, titel, bel) blijft de shell-topbar. Soortsegmenten = `AppTabPills` (`duties-types`), `fullWidth` bij ≤ 4 soorten (anders schuift de plank zelf), actieve in de clubkleur.
  - **Blokkop** (nieuw `DutiesSectionTitle` in `duties_ui.dart`): cond 14 hoofdletters, het aantal als zwart pilletje (witte cijfers, padding 0/7, key `duties-count`) als `WidgetSpan`, zodat het bij AX5 achter het laatste woord meeloopt. `SectionLabel` en `DutiesCard` zijn ongewijzigd, want `/diensten` gebruikt ze.
  - **Stickerknop** (nieuw `DutiesStickerButton` in `duties_ui.dart`): vlak in een vulling naar keuze, inkrand 1,5, schaduw per `StickerLift`, tikvlak ≥ 44 rond een kleiner vlak, `Semantics` met `onTap` plus tooltip. Uitgeschakeld = 0,4 zonder schaduw. In de kop: "Eerlijk verdelen" wit 44 (shuffle) en toevoegen veldgroen 44 (plus), schaduw 3.
  - **Uitleg** 13 `muted`, 10 onder de kop, 4 opzij, buiten de kaart (`duties-hint`).
  - **Beurten** (`_AssignmentSticker`): één `AppCard` per beurt, padding 12/14, rechts en onder 2 minder voor de tikvlakken.
    - Datumblok `_BoardDate`: 52 breed, ronding 10, inkrand. Zon-gele band met weekdag cond 11, dag Archivo Black 20 (1,15), maand 12. Grote tekst krimpt binnen het blok (`FittedBox`).
    - Titel Figtree 800 16, wie/tijd/notitie 14 `inkSoft`.
    - Acties, 8 ertussen, elk met tikvlak 44:
      - "Gedaan": 40 hoog, padding 0/12, ronding 12, schaduw 2, vinkje 16, Figtree 800 14.
      - Wijzigen: 40×40 zon-geel met potlood.
      - Verwijderen: 40×40 wit met prullenbak in `dangerText`.
  - **Beurten dit seizoen** (`_BoardSeasonCounts`): 4 extra boven de kop, 8 tot de kaart. Eén sticker met rijen ≥ 46, padding 0/14, `StickerDivider` ertussen. Naam 15/600, per beurt `Glyph(dutyGlyphFor(type.icon), 20)` (max. 5), aantal Archivo Black 16 rechts (min. 22 breed).
  - **Niet op het bord, zelfde stijl:**
    - Groepenkaart (`duties-groups`): kop met aantal en veldgroene plus, één sticker met rijen en stippellijnen; zonder groepen rand zonder schaduw.
    - Omhoog/omlaag als twee stickertjes van 40 (ronding 12, schaduw 2, tikvlak 44); leden 14 `inkSoft`.
    - Lege beurtenlijst = tekst in een kaart zonder schaduw. Fout-, 403- en 404-staten blijven `EmptyState` (Daan).
    - Wedstrijdgebonden groepsdienst: "Geplande wedstrijden" plus verdelen.
  - Titel en regel van een beurt komen nu uit één helper (`_assignmentLines`) voor licht en donker; donker ziet er hetzelfde uit.
  - Tests: groep "bord Diensten (licht)" in `test/features/duties/duties_screen_test.dart`:
    - Zijmarge 18 en segmenten over de breedte.
    - Kop: zwart pilletje, plus veldgroen 44 met schaduw 3, verdelen wit; uitleg buiten de kaart.
    - Beurten: één sticker per beurt met datumblok 52 en zon-gele band. Gedaan wit/veldgroen, wijzigen zon-geel, verwijderen wit met rode prullenbak. Vlak 40 met tikvlak ≥ 44, 8 ertussen.
    - Seizoensrijen met vlag-glyphs, ≥ 46, stippellijn.
    - Groepen met stickerpijltjes; uitgeschakeld plannen zonder schaduw en op 0,4.
    - Donker de oude vorm.
    - Bestaande verwachtingen `'GEPLANDE BEURTEN  1'`, `'GROEPEN  2'` en `'GEPLANDE DATUMS  1'` omgezet naar label plus pilletje.
- Key decisions:
  - Geen "Jij"-label bij de beurt: `DutyAssignment` heeft geen "mine"-veld en er komt geen nieuwe API (non-goal).
  - "Gedaan" is wit zolang de beurt open staat en veldgroen als hij gedaan is; het bord toont alles groen. VoiceOver leest "Afvinken als gedaan" / "Toch niet gedaan". Het losse "✓ gedaan" achter de titel is in licht weg.
  - De beurtkaarten en de seizoenskaart houden schaduw 4 zoals op het bord, ook al informeert de seizoenskaart alleen (net als de stand bij Poule).
- Notes / leftovers:
  - Diensten: gebouwd in slice 13. `/diensten` (`DutyOverviewScreen`, spelerweergave) heeft nog de ronde zonder bord nodig.
  - De glyph in de soortsegmenten blijft 18 in een wit rondje van 24; dat is gedrag van `AppTabPills` in core. Het bord heeft 22 zonder rondje.
  - Het fixture-icoon `shirt` (Wassen) valt terug op het klembord-glyph, want `dutyGlyphFor` kent `tshirt` en niet `shirt`.
  - Leftovers van eerdere slices ongewijzigd (o.a. `AppTabPills.darkTrack` staat nog in de donkere tak).
- Placeholder choices:
  - Gedaan wit of veldgroen naar de status.
  - Tekst "Gedaan" = `dutiesDone` met een hoofdletter (geen nieuwe l10n-key).
  - De plus bij groepen ook veldgroen.
  - Omhoog/omlaag als twee losse stickertjes in plaats van één pil.
  - Hooguit 5 glyphs per seizoensrij.
  - Lege beurtenlijst in een kaart zonder schaduw.
  - Uitleg in `muted` `#4a544c` (bord `#3a443d`) en met de bestaande tekst "Individueel: …"; het bord laat dat woord weg.
  - Phosphor-iconen (shuffle, plus, potlood, prullenbak, caret) in plaats van de SVG's van het bord.
- Runtime-unverified: niet in de simulator bekeken. Wel via de audit-shots:
  - `promax-1x_duties` klopt met het bord: segmenten over de breedte, zwart pilletje, witte en groene knop, sticker met datumblok en drie knoppen, seizoensrijen met vlaggen.
  - `promax-1x_duties+een-of-meer`: hetzelfde, zonder verdelen, met auto-glyphs.
  - `se-ax5_duties`: de titel breekt, het pilletje staat achter "BEURTEN", het datumblok krimpt binnen 52, Gedaan groeit mee.
  - Ook een tijdelijke shot van de groepsdienst en van een gedane beurt; die testcode is weer weggehaald.
  - Niet live: indrukken, verversen, groepen schuiven op een toestel, Android, en de maaibanen (de audit toont effen crème).

## Slice 11: Agenda (deel 1) volgens het bord (11 december 2026)
- Shipped: Agenda (deel 1): gebouwd in slice 11. Licht (`lib/features/agenda/presentation/`):
  - **Training/overig** (`B4EventRow._sticker`, key `b4-event-sticker`): soort-sticker (training `lilac`, activiteit en onbekend wit), inkrand 1,5, ronding 18, schaduw 4 (tikbaar; ingedrukt schuift hij in zijn schaduw), padding 14/12/12/12 (met rondjes 10 boven/rechts/onder, want hun tikvlak is 2 groter).
    - Links `Glyph` 34: training `timer` (de stopwatch van het bord), activiteit `party`, anders `agenda`. De tijdkolom is weg.
    - Titel Archivo Black 17: de eigen titel van een activiteit, anders de soort. Daaronder cond 13 (letter-spacing .03em) "20:00 ·" plus de chip.
  - **"N ER"-chip** (`_ThereChip`, key `b4-there`, nieuwe l10n `agendaB4There` "{count} er"):
    - Veldgroen, inkrand 1,5, ronding 6, padding 0/5; wit bij 0. VoiceOver leest "N aanwezig".
    - Kom jij er net bij, dan wipt hij één keer (scale, niet met "beweging beperken").
    - Regel en chip staan in een `Wrap`: bij grote tekst schuift de chip naar de volgende regel.
    - Wat de app meer toont blijft eronder: afgelast, blessure/vakantie, toeschouwers, en het reactiebalkje met "N open".
  - **Reactiebalkje** (`B4RespondedLine`, ook in de wedstrijdkaart): licht in de soortkleuren (veldgroen/roze/ijs) op een witte baan. Geen rood meer; donker houdt de oude kleuren.
  - **RSVP-rondjes** (`B4RsvpDots`, `.dot`):
    - 40, wit, inkrand 1,5, in een tikvlak van 44 met 1 ertussen (5 tussen de rondjes).
    - Gekozen = `b4RsvpKindColor` (nieuw: `grass` / `chosenAbsent` / `ice`) plus schaduw 2. Iconen in inkt, kruisje 15.
    - Werking en animaties ongewijzigd. Donker houdt `_Tone` (nu alleen de donkere kleuren).
    - De aanwezigheidslijst volgt vanzelf en loopt niet over.
  - **Dienst** (nieuw `B4DutySticker`; `B4DutyRow` licht = de sticker): `AppCard(tint: peach)`, padding 14/10/12/10, `DutyIcon` 32, titel Archivo Black 16, rechts `YouTag` +3°.
    - Cond 13 "11:00–13:00 · SAM": tijd, dan groep, dan voornamen; alleen een eindtijd wordt "TOT 18:00".
    - Notities in Figtree 13 `muted`.
  - **Mijn taken** (`DutyCard` licht = `B4DutySticker` met `onTap`, daardoor met schaduw): de datum staat in een `AgendaDayHeader` erboven (key `task-day-…`). Het datumtegeltje is weg.
  - **Jarige** (`B4BirthdayRow`, geen bord, key `b4-birthday-sticker`): `AppCard(tint: sun)`, taartje 34 links, naam Archivo Black 17, "WORDT 24" cond 13, rechts de foto 36 met inkrand. De confetti blijft.
  - **Lijst** (`agenda_screen.dart`, licht): zijmarge 18 (donker 12; de kop springt niet meer 4 in). Rijen op één dag staan 12 uit elkaar, de dagkop houdt zijn 18 erboven, en "Nog N tonen" krijgt 12 erboven.
  - Tests: groep "bord Agenda (licht)" in `test/features/agenda/agenda_b4_test.dart`:
    - Training: lila sticker met schaduw 4 en inkrand, timer 34, titel, cond-regel, groene chip en VoiceOver-label; het balkje zonder rood.
    - Activiteit: wit met `party`.
    - Rondjes, voor alle drie de keuzes: gekozen in de soortkleur met schaduw 2, de rest wit zonder schaduw; rondje 40, tikvlak ≥ 44, 5 ertussen; iconen in inkt.
    - Dienst: perzik met `YouTag` +3°. Jarige: zon. Beide zonder schaduw.
    - Mijn taken: met schaduw, zonder `DateTile`; tikken werkt.
    - Donker: de oude vorm.
    - Bestaande tests omgezet naar het bord.
- Key decisions:
  - Dienst- en jarigenrij in de agenda hebben een rand zonder schaduw (regel 2: ze zijn niet tikbaar), terwijl het bord de dienst wél met schaduw tekent. Terugzetten kan met `lifted`.
  - Mijn taken krijgt dagkoppen in plaats van een datum in de kaart.
  - Zijmarge 18 ook op de agenda; de kop schuift daardoor 2 pt naar binnen.
  - `B4RespondedLine` krijgt in licht de soortkleuren, dus ook in de wedstrijdkaart.
- Notes / leftovers:
  - Deel 2 (wedstrijdkaart) moet nog:
    - `B4MatchField`/`_TeamMark`: logo's 46 met inkrand 1,5, namen cond 12, een wit label "Competitie · uit".
    - De regel "Verzamelen 13:15 · [13 ER]", met `_ThereChip` en `agendaB4There` die al klaarliggen.
    - De Figtree-regel "Jij rijdt · nog 1 plek vrij".
    - Rondjes 10 uit elkaar.
    - Veldrand onderaan en de rand van de volg-live-knop van 2 naar 1,5.
    - Daarna wordt `_CountBump` alleen nog in donker gebruikt.
  - "Jij en Sem" van het bord kan niet: de agenda weet niet welke naam van jou is.
  - "Afgelast" blijft `dangerText`: afgelast is geen afwezig.
  - In het audit-fixture zit geen training of dienst. Die heb ik bekeken via een tijdelijke render met echte fonts.
  - Overige leftovers van slice 1–10 staan nog open (o.a. `AppTabPills.darkTrack: true` in `agenda_screen.dart`).
- Placeholder choices:
  - Activiteit met de `party`-tekening, wit.
  - Chip wit bij "0 ER".
  - De chip wipt (scale 1,18, 0,5 s) in plaats van op te lichten.
  - Jarige: foto rechts, taartje links.
  - Diensttijd met en-dash.
  - Notities van een dienst nu altijd zichtbaar.
  - Mijn taken: 12 tussen de rijen.
- Runtime-unverified: niet in de simulator. Gezien via:
  - `promax-1x_agenda`: zijmarge 18, jarige als zon-sticker, rondjes wit met inkrand, balkje groen/roze.
  - `se-1x_events_412_attendance`: rondjes onder de naam, geen overloop.
  - Een tijdelijke render met echte fonts: alle rijen kloppen met het bord.

  Indrukken, het wippen van de chip, de dagkoppen in Mijn taken op een toestel, echte jarigenfoto's en Android zijn niet live bekeken.

Wave 1 ✓ (3 slices): Agenda deel 1 (11), Boetepot (12), Diensten (13) — poort groen: analyze, format, 2205 tests.

## Slice 14: Agenda (deel 2) volgens het bord (11 december 2026)
- Shipped: Agenda (deel 2): gebouwd in slice 14. Daarmee is Agenda gebouwd in slice 11 en 14. Licht (`lib/features/agenda/presentation/widgets/agenda_b4.dart`):
  - **Kaart** (`_B4EventRowState._matchSticker`, key `b4-match-sticker`): witte sticker, ronding 18, inkrand 1,5, schaduw 4. Ingedrukt schuift hij in zijn schaduw. Tikken gaat nog naar de wedstrijd.
  - **Veld** (`B4MatchField._board`, key `b4-match-field`):
    - Maaibanen van 32 via `CustomPaint`, padding 12/14/14, inkrand 1,5 onderaan.
    - Linksboven het label (`b4-field-label`, 12/10): wit, inkrand 1,5, pil, padding 2/8, cond 11. VoiceOver leest "Competitie, uit".
    - Het label komt uit wat de app al weet. Soort: `league`/`cup`/`friendly` → Competitie/Beker/Oefenwedstrijd. Kant: thuis/uit uit `ownSide`. Weet de app geen van beide, dan is er geen label.
    - De ploegen staan 8 onder het label, in de flow, zodat het label bij grote tekst niet over de rondjes valt.
  - **Ploegen** (`_TeamMark._sticker`): kolom van 84 (`Flexible` + `SizedBox`, krimpt alleen als het bordje de ruimte nodig heeft), 6 tussen rondje en naam.
    - Rondje 46 (`b4-own-mark`/`b4-opponent-mark`) met inkrand 1,5 eroverheen. Initialen in Archivo Black 13 (`FittedBox`). Zonder logo staan wij in `t.primary` met `primaryContrast`; de tegenstander is wit. Echte logo's (`NetworkLogo`) blijven, op wit.
    - Naam (`_TeamName`): cond 12 in hoofdletters, gecentreerd, hooguit 2 regels. Past het langste woord niet, of de naam niet in 2 regels, dan krimpt hij (tot 70%) in plaats van midden in een woord te breken.
  - **Midden:** "AFTRAP" cond 11, 5 erboven, de schuine `TiltedTile` (`b4-kickoff`) met padding-bottom 16. De uitslag zijn twee `TiltedTile`'s (`b4-score-home`/`-away`, angle 0, min 40×40, rand 1,5, schaduw 3), 6 ertussen, samen 2° scheef. "Eindstand" of de speeltijd staat erboven, de toevoeging ("4–3 N.S.") eronder in `inkSoft`.
  - **Onderkant:** padding 10/12/10/14 (met rondjes 2 minder voor het tikvlak), 10 tussen kolom en rondjes.
    - Links: de cond 13-regel "VERZAMELEN 13:45 ·" plus `_ThereChip` (`b4-there`) in een `Wrap`. Daaronder de meerijregel (`b4-carpool`, Figtree 13 `muted`): "Jij rijdt", "Jij en N anderen rijden" of "N rijden". Dan de stand: afgelast, toeschouwers of het reactiebalkje.
    - Rechts: `B4RsvpDots(gap: 10)` of "Volg live".
  - **Diensten en route** (`b4-match-extras`) staan onder een `StickerDivider`: hetzelfde `B4InfoItem`, dienst links en route rechts. Verzamelen en rijders staan in licht niet meer in die strook.
  - **Volg live:** rand `AssistjeDesign.stickerBorder`, schaduw van een knop. De knop is nu min. 36 hoog en max. 132 breed, met een label van hooguit 2 regels: bij grote tekst groeit hij mee in plaats van te knippen. In donker zie je dat alleen bij grote tekst.
  - **`_CountBump`:** wordt alleen nog in donker gebruikt. `middle()` (`"N aanwezig"`) wordt alleen nog in donker gebouwd.
  - **`B4RsvpDots.gap`:** nieuwe optionele parameter (standaard 5; licht: tikvlak 44, dus `gap - 4` ertussen; donker blijft 6). Bestaande aanroepers zijn ongewijzigd.
  - **l10n** (`agenda_nl.arb`): `agendaB4League` "Competitie", `agendaB4Home` "Thuis", `agendaB4Away` "Uit", `agendaB4CarpoolYouAnd` (meervoud: "Jij en 1 ander rijden" / "Jij en {count} anderen rijden").
  - **Tests:** groep "bord Agenda wedstrijdkaart (licht)" in `test/features/agenda/agenda_b4_test.dart`, 7 tests:
    - Label: wit, inkrand, op 12/10, tekst competitie/beker/thuis of geen label.
    - Veldrand onderaan 1,5; schuine aftrap.
    - Rondjes 46 met inkrand 1,5, clubkleur/wit, kolom 84, initialen, logo's.
    - Namen cond 12, en krimpen in plaats van breken.
    - Verzamelregel met groene chip; meerijregels uit `carpool`, inclusief uit/0/null.
    - Rondjes 10 uit elkaar en 12 van de rand.
    - Uitslag als stickertegels, samen -2°.
    - Volg live met rand 1,5 en schaduw 3.
    - Tikken, RSVP en het wippen van de chip.
    - Donker de oude vorm.
  - **Bestaande tests omgezet:** "N aanwezig" → "N ER" en "Arnhemia 2" → "ARNHEMIA 2" in `agenda_b4_test`/`agenda_screen_test`. De infostrooktest is nu de lichte variant.
- Key decisions:
  - Het label en de namen in hoofdletters, zoals het bord (`.cond`).
  - Het label staat in de flow, niet `Positioned`, zodat hij bij grote tekst de ploegen niet raakt.
  - Een logo staat op wit, ook ons eigen logo: de clubkleur alleen zonder logo. De initialen in `primaryContrast` in plaats van vast wit, voor lichte clubkleuren.
  - Diensten en route onder een stippellijn in de kaart, in plaats van de crème strook tussen veld en regels.
  - De uitslag draait als één bordje (zoals op Wedstrijd), niet per tegel.
  - De volg-live-knop groeit mee bij grote tekst; dat geldt ook voor donker, waar het bij gewone tekst niets verandert.
- Notes / leftovers:
  - `b4Initials("Vogels 3")` geeft "VO" (het bord: "V3"). Dat is de bestaande functie, ongewijzigd.
  - Het bord toont twee rondjes (afwezig, aanwezig); de app houdt er drie, in de eigen volgorde.
  - "Nog 1 plek vrij" kan niet: plekken staan niet in de agenda-API.
  - Donker: `agendaB4CarpoolYouLabel` zegt "met 1 anderen" of "met 0 anderen". Dat zat er al in en is niet aangeraakt.
  - Een afgelopen wedstrijd toont ook "VERZAMELEN 13:45 · [8 ER]". De oude strook liet de verzameltijd ook in het verleden zien.
  - De padding telt vanaf de buitenrand: de inkrand ligt erover (`foregroundDecoration`), net als in slice 11.
  - `EventMatchField` (wedstrijddetail) heeft nog de oude vorm: ronde zonder bord.
  - Er stond een tijdelijke render met echte fonts in `test/features/agenda/`. Die is weer weg.
- Placeholder choices:
  - Een eigen logo op wit.
  - Initialen in `primaryContrast`.
  - Zonder soort alleen "THUIS"/"UIT", zonder beide geen label. Oefen = "OEFENWEDSTRIJD · THUIS" (bestaande key).
  - Zonder verzameltijd alleen de chip.
  - Meerijcopy "Jij en N anderen rijden" in `muted`.
  - Dienst en route onder een stippellijn, met 10 boven en onder.
  - Scoretegels min. 40×40 met 6 ertussen. De toevoeging in `inkSoft` in plaats van opacity 0,75.
  - Namen krimpen tot 70% en worden daarna afgekort.
  - Volg live hooguit 132 breed.
- Runtime-unverified: niet in de simulator bekeken. Wel gezien:
  - In `promax-1x_agenda` en `se-ax5_agenda` (audit): label, rondjes, schuine aftrap, verzamelregel, rondjes 10 uit elkaar, stippellijn met dienst en route. Bij AX5 breken de namen op woordgrenzen.
  - In een tijdelijke render met echte fonts (licht 1x en AX5, en donker): "COMPETITIE · UIT", "BEKER · THUIS" met lange namen, live met Volg live, verleden met 2–2 en "4–3 N.S.", afgelast, en donker ongewijzigd.
  - Niet live bekeken: indrukken, het wippen van de chip, de tikkende speeltijd, echte logo's, Android.

## Slice 16: Inloggen volgens het bord (11 december 2026)
- Shipped: Inloggen: gebouwd in slice 16.
  - **Nieuw `lib/features/auth/presentation/widgets/door_board.dart`** (de deur van het bord):
    - `DoorBoardGround`: altijd licht via `Theme(AppTheme.light(teamColor))`, zoals `intro_frame`. Donkere statusbalkiconen. `DoorFieldPainter`: banen van 48 (`#61f6a9`/`#55eb9c`), witte middenlijn, cirkel r 118 en stip r 6 op 250 van boven (lijn 4, dekking 0,7). De grond ligt vast en scrolt niet mee.
    - `DoorBoardScaffold`: de held begint op schermhoogte 96 (`heroTop`) en de kaart staat 18 van de zijkanten en 44 van onder.
      - Past het niet, dan schuift de held eerst omhoog en krimpt hij (tot 0,6, via een eigen `_HeroSlot`-renderobject). Daarna scrolt het scherm.
      - Is het toetsenbord open, dan vervaagt de held, scrolt het scherm omgekeerd en staat de kaart 16 boven het toetsenbord.
    - `DoorBoardHero`:
      - Daan 72×91 in een wit rondje van 136 met inkrand 1,5 en kaartschaduw, −4°.
      - "Assistje" in Archivo Black 54 met witte schaduw 3/3. Groeit niet mee met grote tekst en krimpt als het niet past.
      - De tagline als zon-gele pil, +2°, cond 14.
      - `compact`: alleen een rondje van 104.
    - `DoorBoardCard`: wit, inkrand 1,5, ronding 24, schaduw 4, padding 22/20/20, 14 tussen de delen.
    - `DoorBoardHeading`: Archivo Black 24, met de intro in Figtree 15/1,45 `#2a332c`.
    - `DoorBoardField`: het label in cond 13 boven het veld, 6 ertussen. Via `MergeSemantics` leest VoiceOver "E-mailadres" bij het veld.
    - `doorBoardInputDecoration`: `#fffdf4`, inkrand 1,5, ronding 14, minstens 52 hoog, padding 0/14, focus met een inkrand van 2,5.
    - `DoorBoardButton`:
      - Inkt met veldgroene Figtree 800 17, pijl 18 erachter, ronding 14, schaduw 3, minstens 54 hoog.
      - Ingedrukt schuift hij in zijn schaduw. Bezig = spinner in veldgroen.
    - `DoorBoardLink`: Figtree 700 15, tikvlak ≥ 44, gecentreerd. De onderstreping (2 dik, 4 onder de basislijn) wordt per regel zelf getekend.
    - `DoorBoardNote` (regel 6): Daans gezichtje (`PresenterFace` 32) met een crème ballon met inkrand en zonder schaduw.
      - Een fout staat in `dangerText` en wordt voorgelezen (`liveRegion`). Er komt geen rood vlak.
  - **`LoginScreen`:**
    - Held met tagline.
    - Kaart: kop + intro, "sessie verlopen" als Daan-notitie (key `login-session-expired`), label + e-mailveld, foutnotitie tussen veld en knop, knop, en twee links (`login-signup`, `login-teamlink`).
    - De werking is ongewijzigd: e-mailcheck, autofill, "versturen", teamlink plakken en install-referrer.
  - **`LoginCodeScreen`:**
    - De terugknop is `StickerIconButton` (`login-code-back`, label "Terug").
    - Compacte Daan op de middenstip (`heroTop` = 250 − 52).
    - Codeveld in de invoerstijl, met de cijfers in Archivo Black 24.
    - Dezelfde knop en links (`login-code-resend`, `login-code-other-email`).
  - **`SplashScreen`:**
    - Laadfout: dezelfde held en kaart. Kop, Daan-notitie met de fout, de knop "Opnieuw proberen" (`splash-retry`) en de link "Uitloggen".
    - Laden: dezelfde grond met de spinner.
  - l10n: `loginTagline` "De teamapp voor amateurteams" in `auth_nl.arb`.
  - Tests: groep "bord Inloggen" in `test/features/auth/login_board_test.dart` (12 tests; laadt de echte fonts, zodat de maten kloppen met het bord):
    - Grond: `paints` met veldgroen, baan 48, lijn, cirkel en stip; niet binnen de `Scrollable`.
    - Held: Daan 136, −4°, schaduw 4/4, bovenkant 96. "Assistje" in Archivo Black 54 met witte schaduw. Tagline zon-geel, +2°.
    - Kaart: wit, inkrand 1,5, ronding 24, schaduw. Ligt op 18/18/44 en is ook in donker licht.
    - Label cond 13 met 6 ertussen. Veld crème met inkrand, 52 hoog.
    - Knop: inkt met veldgroene tekst, schaduw 3, 54 hoog; ingedrukt zonder schaduw en 3/3 verschoven.
    - Links ≥ 44 en gecentreerd.
    - Hetzelfde in het donkere thema.
    - HIG-guidelines: tikvlak, label en contrast.
    - VoiceOver-label bij het veld.
    - Daan-notities: verlopen + fout, crème, geen rood vlak, tussen veld en knop.
    - SE bij 2× en 3,12×: geen overloop.
    - SE 2× met toetsenbord: veld en knop in beeld, held weg en terug.
    - Links: klembord leeg → Daan-notitie; teamlink → `/meedoen/<token>`.
    - Stap 2 in donker: kaart, Daan 104 op 250, codeveld, witte stickerterugknop met schaduw 3, links ≥ 44, terug werkt.
    - Splash-laadfout in de kaart; opnieuw proberen vraagt `/me` opnieuw op.
- Key decisions:
  - Een nieuw bestand in plaats van varianten in `door_scaffold.dart`. `DoorScaffold`, `DoorButton`, `doorInputDecoration`, `DoorError` en `MowingStripesPainter` zijn ongewijzigd, dus join, signup, onboarding, terms en geen-team zien er hetzelfde uit (hun 70 tests zijn ongewijzigd groen). `DoorLinkButton` uit join wordt in auth niet meer gebruikt.
  - Altijd licht door het thema in te wikkelen (net als `intro_frame`), plus een expliciete `AssistjeDesign(dark: false)` voor de schaduwen. Daardoor zijn ook `StickerIconButton`, de cursor en het toetsenbord (keyboardAppearance) licht. Er is geen `if (dark)`-tak.
  - De held staat op 96 vanaf de bovenkant van het scherm, niet op 96 onder de safe area. Zo loopt de middenlijn (250) net als op het bord tussen Daan en de merknaam door.
  - Met het toetsenbord open verdwijnt de held (fade van 180 ms) en scrolt het scherm omgekeerd. Veld en knop liggen dan net boven het toetsenbord. Zonder toetsenbord begint het scherm bovenaan, ook bij AX5.
  - Het label staat boven het veld en het zwevende label is weg. VoiceOver leest "E-mailadres" plus de placeholder als één tekstveld.
  - Ook het laden op de splash heeft de nieuwe grond, zodat de overgang van splash naar inloggen naadloos is.
- Notes / leftovers:
  - Deze deur-schermen hebben nog de oude deurvorm (banen van 56 met 6 % zwart, gele pilknop, zwevend label, rode foutrand). Die zijn voor de ronde zonder bord:
    - join: `join_screen`, `join_confirm_screen`, `invite_screen`, plus `DoorLinkButton`/`DoorPanel` in `join_door.dart`
    - signup: `signup_screen` en `widgets/signup_*`
    - onboarding: `intro_frame`, `intro_highlight`, met `MowingStripesPainter`
    - terms: `terms_gate.dart`
    - geen-team: `home/no_team_screen.dart`

    Tussen inloggen en aanmelden/meedoen wisselt de grond dus nog zichtbaar. Omzetten kan met de `DoorBoard*`-widgets.
  - `test/features/auth/login_flow_test.dart` staat in de diff, maar die wijziging (uitloggen onderaan de Mij-tab) komt uit eerder werk op de branch van 10 december. Deze slice heeft hem niet aangeraakt.
  - Op SE met AX5 wordt de placeholder "naam@voorbe…" afgekapt (een veld van één regel) en past de kaart niet zonder te scrollen.
- Placeholder choices:
  - Stap 2: alleen Daan (rondje 104) op de middenstip, zonder merknaam en tagline.
  - Splash-fout: de volledige held met tagline; de fouttekst als Daan-notitie; "Opnieuw proberen" met een `arrowClockwise`-icoon; "Uitloggen" als link.
  - Daan-notitie: `PresenterFace` 32 met een crème ballon (hoek linksboven 4, verder 16), Figtree 14/1,4 in 500. Een fout is 600 in `dangerText`.
  - Focusrand van het veld: inkt 2,5 in plaats van de clubkleur uit het thema. Placeholder in `muted` `#4a544c`.
  - Terugknop leest "Terug" (`shellBack`). Was de tooltip "Ander e-mailadres".
  - Codecijfers in Archivo Black 24 met letter-spacing 10. Placeholder "••••••" in dezelfde letter, `muted`.
  - Phosphor `arrowRight` bold 18 in plaats van de SVG-pijl van het bord.
  - Held krimpt tot 0,6 vóór het scrollen; kaart hooguit 460 breed op brede schermen.
  - Geen inzet-schaduw in het veld (mocht van het bord).
- Runtime-unverified: niet in de simulator bekeken. Wel gezien via een tijdelijke render met echte fonts (inmiddels weggehaald):
  - 390×844 licht en donker: klopt met het bord.
  - SE 1×: de held krimpt en alles past.
  - SE AX5: begint bovenaan en scrolt.
  - Toetsenbord op een iPhone en op SE 2×: de kaart staat boven het toetsenbord, veld en knop zijn in beeld.
  - Sessie verlopen met een fout.
  - Stap 2: licht, en donker met de knop ingedrukt.
  - Splash-fout.

  Niet live bekeken: de echte toetsenbordanimatie (vervagen van de held, omgekeerd scrollen), suggesties voor autofill en de eenmalige code, VoiceOver op een toestel, Android, en de overgang tussen splash, inloggen en aanmelden.

## Slice 15: Profiel volgens het bord (11 december 2026)
- Shipped: Profiel: gebouwd in slice 15. Licht (`lib/features/profile/presentation/`), `/profile`:
  - **Opbouw** (`profile_screen.dart`): de titel blijft in de shell-topbar, zijmarge 18 (donker 12), 14 tussen de blokken (donker 24). Skeleton ronding 18.
  - **Accountgroep** (`_BoardAccountTop` in `next_account_group.dart`):
    - Bovenrij 14/16. Avatar 68 met inkrand 1,5, initialen Archivo Black 22 op lila (krimpen via `FittedBox`), de foto als die er is.
    - Camerastickertje 34 (ijs, ronding 11, inkrand, schaduw 2, +8°, de witte camera van het bord als SVG). Het zit right −10/bottom −6 over de avatar, in een tikvlak van 44, en schuift ingedrukt in zijn schaduw.
    - Naam Archivo Black 22 (1,1, max. 2 regels). "Foto verwijderen" Figtree 600 14 `muted` met tikvlak 44.
    - Keys `profile-avatar`, `profile-avatar-sticker` en `profile-avatar-remove` zijn gebleven.
  - **Velden** (`SettingsFieldRow` licht): 10/16, label cond 12 in inkt, 3 ertussen, invoer Figtree 600 17, stippellijn erboven. Een tekstveld beslaat de hele rij en het label ligt erop (IgnorePointer). Tikken op het label zet de cursor in het veld, zoals `<label>`. De binnenruimte komt van het nieuwe `settingsFieldPaddingOf(context)` en groeit mee met grote tekst.
  - **Opslaan:** clubkleur, inkrand, ronding 14, schaduw 3, 52 hoog via `ConstrainedBox(minHeight: 52)` om `PrimaryButton` (core ongemoeid), 14 onder de groep.
  - **Sectiekop** (`SettingsGroup`-label licht): cond 14 (.06em), 4 van de kant, 4 extra erboven, 7 tot de kaart. Donker blijft 13/8.
  - **Afwezig** (`next_absence_group.dart`):
    - Rijen met `Glyph` 26: blessure `injury` met `StickerSwitch`, vakantie `vacation` (≥ 54) met ijs-pil "20 DEC – 3 JAN" (cond 13, inkrand, 2/8) en een inkt-chevron van 14. Vaste dagen krijgen `agenda`.
    - Tussen de rijen een dichte inklijn van 1,5 (nieuw `SettingsGroup(inkDividers: true)`, alleen licht), zoals op het bord.
    - Geblesseerd = de hele rij roze (`chosenAbsent`), letters inkt.
    - Dagpillen: 40 hoog met inkrand, aan roze met schaduw 2, uit wit zonder. Ze zijn zo breed als de dag; eerst rekten ze uit tot de volle breedte.
  - **Vakantiesheet** (alleen de inhoud): datumvelden zoals het thema-invoerveld (crème, inkrand, 14), labels VAN/TOT cond 12. De lijst is een witte kaart met inkrand zonder schaduw, periode 700 15, notitie 13.
  - **Rest zonder bord:**
    - `SettingsRow` licht: 12/14, titel 700 16, uitleg 13, 12 ertussen, inkt-chevron, rij die iets opent ≥ 54, nieuw optioneel `leading`.
    - Teams: rijen in dezelfde maat, logo's met inkrand.
    - App-icoontegels als sticker: gekozen zon-geel zonder schaduw, de andere wit met schaduw 2.
    - Account verwijderen: roze vlak met inkrand, tekst `dangerText` 600, het invoerveld van het thema.
    - Spelersheet: label POSITIE cond 12.
  - **Donker** is ongewijzigd: elke wijziging staat achter `dark`.
  - a11y (met akkoord van de gebruiker): in `test/a11y/hig_sheets_b_test.dart` staan bij het geval `/profile` `account-verwijderen` nu ook 'LICHT', 'DONKER' en 'SYSTEEM' in `contrastFalsePositives`, met de reden in het commentaar. Na het scrollen liggen de weergavesegmenten half onder de vervaging bovenin, en crème op crème meet 1,00.
  - Tests: groep "bord Profiel (licht)" in `test/features/profile/profile_next_test.dart` (10 tests). Gedekt:
    - zijmarge 18 en gap 14;
    - avatar 68 lila met inkrand, naam Archivo Black 22, link 600 14 met tikvlak 44;
    - camerasticker ijs, ronding 11, schaduw 2, +8°, positie en tikvlak 44;
    - velden met 3 stippellijnen, cond-label 12, invoer 600 17, label in het veld en tikken op het label focust;
    - Opslaan clubkleur, schaduw 3, 52 hoog;
    - sectiekop cond 14 (4/4/7);
    - blessurerij `injury` en `StickerSwitch`; vakantie ≥ 54 met `vacation` en ijs-pil; 2 inklijnen en geen stippellijn;
    - dagpillen; geblesseerd roze;
    - donker de oude vorm.

    Daarnaast is de verwachting voor de vakantierij omgezet naar '20 DEC – 3 JAN'.
- Key decisions:
  - Het camerastickertje ligt in de `Stack` van de hele bovenrij en niet in die van de avatar. Anders valt het deel van het tikvlak van 44 dat buiten de 68 van de avatar valt weg voor tikken. Daarom staat de avatar bovenaan en wordt de tekst ernaast gecentreerd tegen 68. Bij AX5 groeit de tekst naar beneden.
  - De dichte inklijn in "Afwezig" volgt het bord. Alle andere groepen houden de stippellijn.
  - `SettingsRow` krijgt de typografie van het bord in licht. Daardoor verandert ook `notification_preferences_screen.dart` mee (dezelfde groep met dezelfde rijen). Dat bestand zelf is niet aangeraakt.
  - Opslaan houdt de letter van `PrimaryButton` (15/700). Het bord zegt Figtree 800 17, en dat kan alleen met een wijziging in core.
- Notes / leftovers:
  - Via `SettingsGroup`/`SettingsRow` meeveranderd en na te lopen in de ronde zonder bord:
    - Meldingenvoorkeuren (`notification_preferences_screen.dart`): rijen 12/14 met titel 700 16 en uitleg 13, inkt-chevron. Dat scherm heeft geen label, dus de sectiekop doet daar niets.
    - Teaminstellingen (`settings/.../team_tab.dart`): gebruikt alleen `SettingsButton`, die niet is veranderd, dus visueel gelijk.
  - Uitloggen bleef inkt; het had nooit `dangerText`. Verwijderen en Verlaten zijn `SettingsButton` danger.
  - `AppIconCard` (de losse kaart, alleen nog in `test/core/app_icon`) heeft nog de oude kop (`ProfileCardHeader`); alleen de tegels zijn sticker.
  - Spelersheet: de annuleerknop is nog een `TextButton`.
  - De oude FP's van `account-verwijderen` ('do', 'Vervanging dienst' …) doen misschien niets meer.
  - Bij AX5 op SE breekt de naam over 2 regels en staat "Foto verwijderen" eronder. Dat past.
- Placeholder choices:
  - Vaste dagen: `agenda`-tekening; aan = roze (afwezig) met schaduw 2; dagnamen blijven "di/do" in kleine letters, Figtree 700 14 (de a11y-FP-lijst noemt ze zo).
  - Meer dan één vakantie: "+N" achter de periode in de pil. Zonder vakantie geen pil maar de uitleg eronder.
  - Geblesseerd: de hele rij roze in plaats van rode letters.
  - App-icoon: gekozen zon-geel.
  - Vak "account verwijderen" roze met inkrand.
  - Teamlogo's met inkrand.
  - Naam max. 2 regels.
  - "Foto verwijderen" 7 onder de naam met het tikvlak eronder (zoals de fix uit slice 1).
  - Inklijn 1,5 dik (bord 2).
- Runtime-unverified: niet in de simulator. Gezien via audit-shots:
  - `promax-1x_profile` klopt met het bord.
  - `se-ax5_profile`: labels en waarden overlappen niet.
  - `promax-1x_profile+android-app-icoon`: tegels en rijen.
  - Met een tijdelijke shot-test (weer weggehaald): de vakantiesheet en de roze blessurerij zonder foto.

  Niet live: donker (alleen widgettest), indrukken van het camerastickertje, focus via het label op een toestel, Android, en de maaibanen (de audit toont effen crème).

Wave 2 ✓ (3 slices): Agenda deel 2 (14), Profiel (15), Inloggen (16) — poort groen: analyze, format, 2234 tests.

## Slice 17: Meedoen, voorwaarden en geen-team op de deur van het bord (11 december 2026)
- Shipped: ronde zonder bord, deur-schermen deel 1. De grond wisselt niet meer tussen inloggen en meedoen.
  - **Nieuw `lib/features/join/presentation/widgets/join_board.dart`**, gebouwd op `door_board.dart`:
    - `JoinBoard({card, onClose})`: een `DoorBoardScaffold` met de sluitknop als `StickerIconButton` (`tapKey` `join-close`, label "Sluiten", Phosphor `x` 20) en de compacte Daan (104) op de middenstip (`heroTop` = 250 − 52, zoals bij de inlogcode).
    - `JoinBoardLoading`: de kaart met een inkt-spinner 32 (32 boven en onder).
    - `JoinBoardMessage({title, message, actionLabel, onAction, secondaryLabel, onSecondary})`: kop, dan het bericht als Daan-notitie, dan een knop en/of een link.
    - `JoinBoardLinks({links})`: links onder elkaar, zonder de 14 van de kaart ertussen.
    - `JoinBoardPanel({child, onTap, trailing})`, ronding 14, inkrand 1,5, minstens 52 hoog:
      - Tikbaar: wit met knopschaduw 3. Ingedrukt schuift hij 3/3 in zijn schaduw. `MergeSemantics` + knop, en met `trailing` een inkt-`caretRight` 16.
      - Niet tikbaar: crème `#fffdf4` zonder schaduw (regel 2).
      - Tekst: Figtree 600 16 inkt.
  - **`JoinScreen`**: elke staat zit in één `DoorBoardCard`. De stapkey `join-step-<stap>` staat nu op de kaart.
    - Rol: kop + vraag, "Ik speel mee" als `DoorBoardButton`, "Ik ben toeschouwer" als tikbaar paneel, uitleg als Daan-notitie.
    - Speler kiezen: rijen als tikbare witte stickers (rugnummer cond 15 `muted` in een kolom van 30, naam, pijltje). Daaronder de links "Mijn naam staat er niet bij" en "Terug".
    - Bevestigen: knop "Ja, dat ben ik" + link "Nee, iemand anders".
    - Naam en e-mail: `DoorBoardField`, dus het label in cond 13 boven het veld, crème veld met inkrand en geen zwevend label. Daarna de fouten, de knop, de links en de voetnoot als Daan-notitie.
    - Verstuurd: het adres in een crème paneel zonder schaduw, knop "Inloggen met een code", voetnoot als Daan-notitie.
    - Ongeldige link en laadfout: `JoinBoardMessage`.
    - Fouten (`_error` en ook `_emailError`, eerst `errorText` in het veld) zijn nu een Daan-notitie met `error: true` tussen het veld en de knop, zonder rood vlak.
  - **`JoinConfirmScreen` en `InviteScreen`**: dezelfde deur. Begroeting als kop met tekst, fout als Daan-notitie, de knop, en bij de bevestiging de voetnoot als Daan-notitie. Verlopen/ongeldig gaat via `JoinBoardMessage`.
  - **`TermsGate`**: `DoorBoardScaffold` (key `terms-gate`) met de volle held en tagline. Kaart: kop + tekst, de links "Voorwaarden" en "Privacyverklaring" onder elkaar, een foutnotitie (`terms-error`), en de knop "Akkoord" met een `check`-icoon.
  - **`NoTeamScreen`**: `DoorBoardScaffold` (key `no-team-screen`) met de volle held en tagline. Kaart: kop + tekst, de knop "Uitloggen" (`no-team-logout`, `signOut`-icoon) en de link "Team aanmelden" (`no-team-signup`).
  - l10n (`join_nl.arb`): `joinNameHint` heet nu `joinNameLabel` ("Je naam"). `joinEmailHint` ("E-mailadres (mag je overslaan)") is vervangen door `joinEmailLabel` "E-mailadres" en `joinEmailPlaceholder` "naam@voorbeeld.nl".
  - Tests: nieuw `test/features/join/join_board_test.dart` met echte fonts, 18 tests in drie groepen:
    - "deur Meedoen":
      - De grond is `DoorFieldPainter`, scrolt niet mee en de oude `MowingStripesPainter` is weg.
      - Kaart wit, inkrand, ronding 24, schaduw 4, op 18/18. Licht thema, ook in donker.
      - Daan 104 op de middenstip. Sluitknop wit met schaduw 3, 44×44.
      - Knoppen inkt met schaduw 3 en ≥ 54. Links ≥ 44 en gecentreerd.
      - Spelerrij en toeschouwer zijn witte stickers met schaduw. Ingedrukt: geen schaduw en 3/3 verschoven. Namen staan even ver in.
      - Label boven het veld (6 ertussen), crème veld, geen zwevend label.
      - Fouten (ongeldig adres en 403 demo) staan als Daan-notitie tussen veld en knop, in `dangerText` op crème. Het veld heeft geen `errorText` meer.
      - Verstuurd-paneel crème zonder schaduw. Ongeldige link.
      - Bevestiglink en uitnodiging in donker.
      - HIG (tikvlak, label, contrast) op rolkeuze en spelerslijst; de spelerrij wordt als één knop voorgelezen.
      - SE bij 2× en 3,12×: niets loopt over.
    - "deur Voorwaarden": licht en donker met de volle held, links boven de knop, mislukt als Daan-notitie, en SE AX5.
    - "deur Geen team": licht en donker, HIG, en SE AX5.
  - Bestaande tests zijn ongewijzigd groen: `join_screens_test` (16), `terms_gate_test` (2), `signup_screen_test`, `player_intro_test` en de a11y-audit `+voorwaarden` (4).
- Key decisions:
  - De bordvarianten staan in een nieuw bestand naast `join_door.dart`. Daardoor zijn `JoinDoor`, `JoinMessage`, `JoinLoading`, `DoorPanel`, `DoorLinkButton`, `DoorSubtitle` en `DoorFootnote` in vorm en gedrag onveranderd.
  - Het stapkey staat op de `DoorBoardCard`, niet op de hele scaffold. Bij een stapwissel wordt dus alleen de kaart opnieuw gebouwd; de grond, de sluitknop en Daan blijven staan.
  - Voetnoten zijn Daan-notities (regel 6). Een fout en een voetnoot kunnen dus tegelijk staan, met twee keer Daan. Dat mag al bij inloggen (sessie verlopen + fout).
  - `TermsGate` en `NoTeamScreen` importeren alleen `door_board.dart`. Ze hebben `join_door.dart` niet meer nodig.
  - Bij geen-team blijft de volgorde knop → link, zoals eerst en zoals bij inloggen. Uitloggen blijft de hoofdknop.
- Notes / leftovers:
  - **Alleen nog in gebruik door signup** (de signup-slice ruimt ze op):
    - `DoorSubtitle`, `DoorFootnote`, `DoorLinkButton`, `DoorPanel`, `JoinDoor`, `JoinLoading` en `JoinMessage` in `join_door.dart`. Met die symbolen gaat ook de import van `door_scaffold.dart` in `join_door.dart` weg.
    - `isInvalidLinkError` en `joinErrorText` gebruiken de join-schermen nog. Die blijven.
  - `door_scaffold.dart` wordt nu alleen nog gebruikt door signup, door `join_door.dart` (voor signup) en door onboarding (`intro_frame`/`intro_highlight`, `MowingStripesPainter`).
  - Op SE bij AX5 scrolt de kaart onder de vaste sluitknop door, net als bij de terugknop van de inlogcode. De placeholder "naam@voorbe…" wordt afgekapt (bekend uit slice 16).
  - Tijdens deze golf compileerde de app een paar minuten niet door half werk van een sibling (fines/duties). Mijn tests zijn daarna gedraaid, toen het weer compileerde.
- Placeholder choices:
  - Held:
    - De compacte Daan (104) op de middenstip voor alle meedoen-staten, ook laden, fouten, de bevestiglink en de uitnodiging.
    - De volle held met tagline "De teamapp voor amateurteams" bij de voorwaarden en geen-team.
  - "Ik ben toeschouwer" is een witte stickerknop met schaduw (tweede keus) en geen link.
  - Spelerrij:
    - Rugnummer in cond 15 `muted`, kolom van 30. Die kolom is er voor iedereen zodra één speler een nummer heeft.
    - Naam Figtree 600 16, inkt-pijltje 16 rechts.
    - 10 tussen de rijen.
  - Het verstuurde adres in een crème vlak (zoals een veld) zonder schaduw, gecentreerd.
  - Laden: een kaart met alleen een spinner (32 boven en onder), zodat de kaart al ligt.
  - Copy:
    - Het e-mailveld heeft het label "E-mailadres" en de placeholder "naam@voorbeeld.nl". "(mag je overslaan)" is weg, want dat staat al in de link "Sla over" en in Daans voetnoot.
    - Het naamveld heeft het label "Je naam" zonder placeholder.
  - Iconen:
    - Sluitknop Phosphor `x` 20.
    - "Akkoord" met `check`.
    - "Uitloggen" met `signOut`.
    - Overige knoppen met de standaardpijl.
  - Een `JoinBoardMessage` toont het bericht als gewone Daan-notitie (niet `error`), net als de laadfout bij het opstarten.
- Runtime-unverified: niet in de simulator bekeken. Wel gezien via tijdelijke renders met echte fonts (weer weggehaald) en de audit-shots:
  - 390×844: rol, spelerslijst, bevestigen, naam, e-mail met fout, verstuurd, ongeldige link, bevestiglink in donker en geen-team.
  - SE AX5: rol en e-mail.
  - `promax-1x`/`se-ax5` `+voorwaarden`.

  Niet live: de echte toetsenbordanimatie bij het naam- en e-mailveld (autofocus, de held verdwijnt), het indrukken van de spelerrij op een toestel, VoiceOver, Android, en de overgang van inloggen naar meedoen en terug.

## Slice 18: boete-sheets en Beheer-menu als stickers (11 december 2026)
- Shipped: ronde zonder bord, deel boetes (alleen licht; elke wijziging zit achter `dark`). Bestanden: `lib/features/fines/presentation/widgets/*` en `_ManageTile` in `fines_screen.dart`.
  - **Gedeelde bouwstenen** (`fines_ui.dart`):
    - `finesOwedInk` `#8f1010` en `finesGainInk` `#0d5c34`, publiek binnen fines.
    - `fineStatusColors`: open = roze/rode inkt, betaald = `chosenPresent`/groene inkt, kwijtgescholden = wit/inkt.
    - `FinesPill`: de pil "€ 2,50 OPEN" van slice 12 (cond 11, inkrand, 1/7).
    - `FinesFieldLabel`: licht cond 12 in hoofdletters in inkt, 6 tot het veld; donker 14/600, 4 tot het veld.
    - `FinesFieldError`: licht in `finesOwedInk` 600, donker rood-600.
    - `FinesSheetDivider`: licht een stippellijn met 16 erboven en eronder, donker 16 lucht.
    - `FinesInfoCard`: `AppCard` met `lifted: false` en stippellijnen.
    - `FinesDaan`: `DaanBubble` 64, links uitgelijnd, optioneel `title`.
    - `FinesFormError`: licht zegt Daan de fout, donker blijft het rode tekst.
    - `FineStatusBadge` licht is nu de `FinesPill` in de statustint; voorheen `dangerText` met een rand buitenom.
  - **Uitdelen** (`fine_form_sheet.dart`):
    - Daan (80) staat boven de sheet via `above:` met "Nieuwe boetes komen altijd in de lopende periode." (key `fine-form-daan`). In licht staat die zin niet nog eens in de sheet.
    - WIE / SOORT / bedrag zijn gescheiden door stippellijnen.
    - Zonder soorten zegt Daan dat in de sheet zelf en staat er geen Daan boven.
  - **Bewerken** (`fine_edit_sheet.dart`):
    - Soort in Figtree 800 17 (key `fine-edit-type`), dan een stippellijn.
    - De gekozen statuspil krijgt de tint van de status (open roze met rode letters).
    - Verwijderen blijft de danger-knop.
  - **Persoon** (`person_fines_sheet.dart`):
    - Kop: avatar 48 met inkrand op lila, periode in cond 12 `muted`, totaal in Archivo Black 26 dat krimpt via `FittedBox`, roze pil (key `person-fines-open`).
    - Boetes in één `AppCard` met stippellijnen (key `person-fines-list`). Rijen 10/14: soort 700 15, regels 13, bedrag Archivo Black 16 en een statuspil.
    - Voor de penningmeester is de kaart tikbaar en heeft hij schaduw; anders geen schaduw en geen InkWell.
    - Lege lijst: Daan zegt het.
  - **Soorten** (`fine_types_sheet.dart`):
    - Groepskoppen in cond 14 inkt.
    - Daan legt uit wie automatische boetes krijgt: vet "Geblesseerde spelers…", daaronder gasten en staf in gewone tekst.
    - Beide lijsten in een `FinesInfoCard`: rij 12/10, `StickerSwitch`, potlood in inkt, prullenbak in `finesOwedInk`, € in 700 15.
    - "Boete toevoegen" is een `SecondaryButton`.
  - **Soort toevoegen/bewerken** (`fine_type_sheet.dart`), **periode** (`period_name_sheet.dart`) en **potboeking** (`pot_entry_sheet.dart`):
    - Labels in cond.
    - De uitleg bij een periode komt van Daan onder het veld (key `period-form-note`).
    - Potboeking: stippellijn onder Erin/Eruit. De datum is een invoerveld (crème, inkrand, 14, minstens 48 hoog, glyph `agenda`). Verwijderen is in licht een `DangerButton`.
  - **Beheer-menu** (`_ManageTile`):
    - Elke rij is een `AppCard` met ronding 14 en schaduw 4; hij schuift ingedrukt in zijn schaduw.
    - Links een tekening in een vak van 26: munten, of `calendarPlus` via `AppIcon`. Hernoemen houdt het potlood, in inkt.
    - Label Figtree 700 16, een inkt-pijltje 14, minstens 52 hoog, 10 tussen de rijen.
  - Tests: nieuw `test/features/fines/fines_sheets_test.dart`, groep "boete-sheets (licht)", 10 tests. Gedekt: labels, stippellijnen, Daan boven en in de sheets, veldfouten in schuld-inkt, kaart zonder schaduw tegenover tikbaar met schaduw, roze in plaats van rood, Beheer-rijen met schaduw (4,4) en een tikvlak van minstens 44, en de oude vorm in donker. Bestaande fines-tests zijn ongewijzigd groen.
- Key decisions:
  - Daan vervangt in licht de uitlegregels en de foutmeldingen bovenaan. Veldfouten blijven klein onder het veld, maar in `finesOwedInk` in plaats van rood-600.
  - Een kaart met invoervelden of schakelaars erin (lijst met soorten) heeft geen schaduw: de kaart informeert, de knoppen erin zijn tikbaar. De lijst van één persoon heeft alleen schaduw als de rijen tikbaar zijn (penningmeester).
  - Beheer-rijen via `AppCard`, dus schaduw 4 met de bijbehorende indrukanimatie, en geen eigen knop met schaduw 3.
  - Kleuren staan dubbel: de constanten staan publiek in `fines_ui.dart`, terwijl `fines_screen.dart` zijn eigen `_owedInk`/`_gainInk` houdt (buiten scope).
  - Geen nieuwe l10n-keys; `fines_nl.arb` is niet aangeraakt.
- Notes / leftovers:
  - `fines_screen.dart` zou `finesOwedInk`/`finesGainInk` en `FinesPill` uit `fines_ui.dart` kunnen gebruiken in plaats van de eigen kopieën (`_owedInk`, `_gainInk`, de pil in `_PersonRow`).
  - In `test/a11y/hig_sheets_b_test.dart` doen de contrast-FP's 'Bedrag (€)' en 'Omschrijving (optioneel)' in licht niets meer (de labels zijn nu hoofdletters). Contrast is zonder die FP's groen; opruimen kan later (`test/a11y` is bevroren).
  - Bij AX5 op de SE valt "SD" in de avatar van de persoonssheet net buiten de cirkel. Bij `_PersonRow` op `/fines` gebeurt hetzelfde: de initialen in `AppAvatar` (core) schalen mee met de tekstgrootte.
  - In het Beheer-menu staat na de laatste rij 10 + 8 lucht (`SizedBox(8)` in `_manage` blijft voor donker).
- Placeholder choices:
  - Hernoemen houdt het potlood als lijnicoon, omdat er geen pen-glyph is. Nieuwe periode krijgt `calendarPlus`.
  - Een inkt-pijltje rechts in de Beheer-rijen.
  - De datum in de potboeking met de `agenda`-glyph.
  - Gekozen status "betaald" = `chosenPresent` met `#0d5c34`; "kwijtgescholden" = wit met inkt.
  - Daan 80 boven de uitdeelsheet (rechts, 22 van de kant) en Daan 64 in de sheets.
  - Veldfouten in `#8f1010` 600.
  - De prullenbak bij een soort in `#8f1010`.
  - De lege soortenlijst blijft gewone tekst in de kaart, niet Daan (één Daan per sheet).
- Runtime-unverified: niet in de simulator. Wel gezien via de audit-shots `promax-1x` (boete-geven, beheer, boetetypes, persoon, boete-bewerken, pot-regel, periode-hernoemen) en `se-ax5` (boetetypes, persoon). Niet live: indrukken van de Beheer-rijen, de datumkiezer, het toetsenbord bij de periode (Daan onder het veld), Android en donker (alleen de widgettest).

## Slice 19: /diensten en dienst-sheets als stickers (11 december 2026)
- Shipped: ronde zonder bord, deel "diensten". Licht (`lib/features/duties/presentation/`), donker ongewijzigd:
  - **`/diensten`** (`duty_overview_screen.dart`, `_boardContent`): zijmarge 18 (donker 12), 14 tussen de blokken, 8 van kop tot inhoud, 10 tussen beurten.
    - Blokkoppen = `DutiesSectionTitle` (cond 14): "JOUW BEURTEN" met het aantal als zwart pilletje; per dienst de tekening (`DutyIcon` 20, key `duty-overview-type-<id>-glyph`) plus de naam. Kopjes "GEPLAND"/"GROEPEN" binnen een groepsdienst: cond 12 in inkt (`DutiesFieldLabel.boardStyle()`), niet meer grijs.
    - Beurt = `_DutySticker` (`AppCard`, padding 14/12/12/12): datumblok 52 (nieuw `DutiesDateBlock` in `duties_ui.dart`) met **perzik** band (dienst), titel Figtree 800 16, eronder tijd · wedstrijd · notitie (14 `inkSoft`; de datum staat in het blok, VoiceOver leest hem als "zo 8 nov"). In "Jouw beurten" is de sticker **zon-geel** met de dienst-glyph voor de titel; elders staat het scheve `YouTag` "JIJ" erop als jij erbij bent. Met wedstrijd: schaduw 4 + inkt-chevron + doortikken; zonder: rand zonder schaduw (regel 2). Gedaan = veldgroen cond-labeltje "GEDAAN" met inkrand, zonder schaduw.
    - "En nog N — zie de agenda" = `DutiesStickerButton` (wit, 40 hoog, ronding 12, schaduw 2, tikvlak ≥ 44, pijl).
    - Groepen: één `AppCard` zonder schaduw met stippellijnen; jouw groep = zon-gele rij (ronding 12, marge 2/6, inkrand, géén schaduw) met `YouTag` wit, en geen stippellijn ernaast. Leden 14 `inkSoft`.
    - Leeg: "niets voor jou" = `DaanBubble` (key `duty-overview-mine-empty`); geen diensten = `EmptyState` (Daan, titel `dutyOverviewEmptyTitle`); niets gepland bij een dienst = kaart zonder schaduw. Fout/laden ongewijzigd.
    - `_DutyRow`/`_MineBadge` zijn nu alleen nog donker (hun lichte takken zijn weg; licht gebruikt de stickers).
  - **Sheets** (`duty_assignment_sheet.dart`, `duty_group_sheet.dart`, `duties_ui.dart`):
    - `DutiesFieldLabel` licht: cond 12 in inkt, 6 boven het veld. `DutiesErrorText` licht: bovenin het formulier uit Daans mond (nieuw `DutiesDaan`, 64, links), onder een veld (`bottom: 0`) een regel `dangerText` 600.
    - Daan boven de plansheet (`above:`, key `duty-sheet-daan`, 22 van de kant, rechts): personen "Wie de minste beurten heeft, staat bovenaan." (vervangt in licht de grijze "Gesorteerd …"-regel; bij één-of-meer staat onder de lijst alleen nog "N gekozen", key `duty-plan-form-who-count`), groepen "Bij rotatie gaan de groepen om de beurt. Een vaste groep kies je zelf." Wijzigsheet: dezelfde Daan alleen bij een persoonsdienst. Groepssheet: geen Daan erboven.
    - Delen gescheiden door `StickerDivider` (wie | regel 1 | regel 2 …; naam | leden). Aanvinklijsten = nieuw `DutiesCheckList` (witte kaart, inkrand, geen schaduw, stippellijn tussen de namen, key `duties-check-list`); niemand in de pool = Daan (`duty-plan-form-no-people`, `duty-group-form-no-people`).
    - "Nog een datum/wedstrijd" en "Weghalen" = witte stickerknoppen (40, schaduw 2, tikvlak 44, plus/kruis); regelnummer "1." cond 14. Modus blijft `StickerChoicePill`.
    - Datum/tijdveld (`_PickerField`): ronding 14, iconen in inkt en een gekozen waarde in 600 (placeholder blijft `muted`).
    - Opslaan in de clubkleur, 52 hoog (`ConstrainedBox` om `PrimaryButton`, zoals Profiel).
  - l10n: `dutiesPlanDaanPeople`, `dutiesPlanDaanGroups` in `duties_nl.arb`.
  - Tests: groep "diensten-overzicht (licht)" in `duty_overview_screen_test.dart` (8: marge/gaps/koppen, stickers + perzik band + zon-geel + "Jij" + schaduw alleen bij doortikken, "en nog"-sticker, groepen, Daan bij niets voor jou en geen diensten, lege dienst, donker de oude vorm); nieuw `duty_sheets_test.dart` groep "dienst-sheets (licht)" (9: Daan boven de sheet, labels cond, stippellijnen, Opslaan 52, aanvinkkaart, groepsregels met stickerknoppen, Daan bij een serverfout, veldfout in `dangerText`, wijzigen met/zonder Daan, groepssheet, niemand in de pool, donker de oude vorm). Aangepast: de eerste overzichtstest (JIJ/GEDAAN/regel zonder datum), "leeg toont de getekende vlag" is nu een donkertest, en de één-of-meer-test in `duties_screen_test.dart` verwacht "Niemand gekozen" plus Daans regel.
- Key decisions:
  - Perzik zit in de datumband (dienst = perzik), zon-geel in de sticker van "Jouw beurten" en in "Jij"; `/duties` houdt zijn zon-gele band van het bord.
  - Regel 2 streng: informerende beurten (zonder wedstrijd), de groepenkaart en jouw groepsrij hebben geen schaduw — afwijkend van de "onze rij schaduw 2"-gewoonte (Poule/Boetes), omdat de slice "informatie zonder schaduw" vraagt.
  - Twee kopniveaus: blokkop cond 14 (`DutiesSectionTitle`), kopje binnen een dienst cond 12 in inkt — anders zijn "KANTINE" en "GEPLAND" niet uit elkaar te houden.
  - Niets gepland bij één dienst is een stille kaart, geen Daan: bij meerdere lege diensten zouden er anders meerdere Daans staan. Daan praat bij "niets voor jou" en "geen diensten".
  - Bij een serverfout staan er twee Daans (boven de sheet en in de sheet), net als bij de boetesheets van de zusterslice.
- Notes / leftovers:
  - `DutiesDateBlock` (`duties_ui.dart`) is een kopie van `_BoardDate` in `duties_screen.dart` met een instelbare band; `/duties` kan erop overgaan (buiten de scope van deze slice).
  - `DutiesCard`, `DutiesSectionTitle`, `DutiesStickerButton` en de helperfuncties zijn niet veranderd.
  - Het lege vakje van `StickerCheckTile` heeft in licht nog de lichte `t.line`-rand (core); niet aangepast.
  - Bij AX5 blijven glyphs (dienst, 20/22) vast van maat; de dagcijfers krimpen in het blok.
- Placeholder choices: Daans regels (`dutiesPlanDaanPeople`, `dutiesPlanDaanGroups`); perzik datumband op `/diensten`; zon-gele sticker voor jouw beurten; veldgroen "GEDAAN"-label; kruis-icoon bij "Weghalen" en pijl bij "en nog"; jouw groepsrij zon-geel zonder schaduw met wit "Jij"; geen Daan boven de groepssheet en boven de wijzigsheet van een groepsdienst; kopjes binnen een dienst cond 12.
- Runtime-unverified: niet in de simulator. Gezien via audit-shots (`promax-1x`/`se-ax5` van `_diensten` en `_duties+plannen`, `+plannen-een-of-meer`, `+groep`) en een tijdelijke audit (weer weggehaald) van de groepsplanning met twee regels, een serverfout in de wijzigsheet en `/diensten` zonder eigen beurten — alle met de echte fonts, a11y groen. Niet live: indrukken/doortikken, verversen, de datum-/tijdkiezers, het toetsenbord (Daan verdwijnt dan), Android, donker (alleen widgettests) en de maaibanen (de audit toont effen crème).

Wave 3 ✓ (3 slices): Meedoen/voorwaarden/geen-team (17), Boete-sheets + Beheer-menu (18), /diensten + dienst-sheets (19) — poort groen: analyze, format, 2279 tests.

## Slice 21: de intro's (trainer en speler) op de deur van het bord (11 december 2026)
- Shipped:
  - **`IntroFrame`** (`intro_frame.dart`): `PopScope` (Android-terug = "Later") om `DoorBoardGround`. De grond is `DoorFieldPainter`: vast, niet in de pager of de lijst, altijd licht. Het lichte thema komt van de deur zelf, dus `IntroFrame` is nu een `StatelessWidget` zonder eigen `Theme`. Opbouw: bovenaan de streepjes en "Later", daaronder de `PageView`, onderaan de hoofdknop (18 opzij, 16 boven de safe area).
    - Hoofdknop: `DoorBoardButton` (inkt, schaduw 3, 54 hoog) in drie standen, met `busy`: Volgende / Naar de app (pijl), Meldingen aanzetten (`bellRinging`). De keys blijven `intro-next`/`intro-push-enable`.
    - "Later": nieuwe `IntroLaterButton` in `intro_board.dart`. Witte sticker met inkrand 1,5, ronding 14, knopschaduw 3, minstens 44×44, Figtree 700 15. Ingedrukt schuift hij in zijn schaduw. Key `intro-later` staat op het tikbare element.
    - `IntroStepDots`: 10 hoog, de huidige 26 breed, inkrand 1,5. Gedaan en huidig zijn inkt, wat nog komt is wit. Elke stip heeft key `intro-dot-<i>`. Semantiek "Stap x van y" ongewijzigd.
  - **Stappen** (`intro_highlight.dart`, `intro_invite_step.dart`, `intro_notifications.dart`): lijst met `introStepPadding` (18/16/18/24). Daan (`IntroStage` = `PresenterSays` 76, zon-gele ballon) staat bovenaan op het veld, daaronder één `IntroStickerCard`: wit, inkrand 1,5, ronding 24 zoals de deurkaart, padding 20/22/20/20, **geen schaduw** (regel 2).
    - In de kaart: `DoorBoardHeading` (Archivo Black 24), dan per punt een `StickerDivider` met een `IntroDisc` (42, inkring) en de zin in Figtree 15/1,35 500. Er zit geen grijze `Divider` meer in. Key `intro-points`.
    - Tinten (regel 3): boetes perzik, opstelling en live veldgroen (was ijs), meldingen ijs, aanmelden veldgroen, cijfers bij uitnodigen zon.
  - **Uitnodigen**: één kaart (key `intro-invite-card`) met de kop, "Deel in WhatsApp" (clubkleur, 52) en "Kopieer"/"QR-code" (wit, 44). Alle drie hebben schaduw 3. Daarna een stippellijn, "ZO WERKT HET" (cond 13, de rondjes 1-2-3 groeien niet mee met de tekst), weer een stippellijn en "Geen haast…" in Figtree 14 `inkSoft`.
    - Geen link of ingetrokken: Daan legt het uit als `DoorBoardNote`, met een knop eronder.
    - Laden mislukt: `DoorBoardNote(error: true)` met opnieuw proberen.
    - Laden: `Skeleton` 112.
    - Keys ongewijzigd (`intro-invite-active/-no-link/-revoked/-error/-loading/-how/-create/-retry/-share/-copy/-qr`).
  - **Meldingen-stap**: Daan legt eerst uit (trainer `introDaanPush`, speler `introPushBody`). Na het antwoord zegt hij de uitkomst (`introPushGranted`/`introPushDenied`). Daarvoor heeft `IntroHighlight` nu `daanKey` (zet `intro-push-granted`/`-denied` op zijn ballon); `footer` is weg.
  - **Speler-intro**: Daan heet je welkom met `playerIntroRsvpBody` in plaats van het glyph-vlak met de uitleg eronder.
  - **Push-sheet na een RSVP** (`offerPushAfterRsvp`, signatuur en gedrag gelijk):
    - Licht: Daan boven de sheet via `above:` (`DaanBubble` 80, rechts, 22 opzij, key `push-prompt-daan`) met de nieuwe zin `pushPromptDaan` "Zal ik je een seintje geven?". In de sheet de titel in Archivo Black 26 (key `push-prompt-title`), de uitleg in Figtree 15/1,45 `inkSoft`, en de knoppen "Meldingen aanzetten" (clubkleur) en "Niet nu" (wit), allebei 52. De sheet scrolt bij grote tekst.
    - Donker: precies de oude vorm (`IntroBadge` + `IntroHeading`, knoppen 44, niet scrollbaar). `above` laat de sheet in donker zelf weg.
  - Tests: nieuw `test/features/onboarding/intro_board_test.dart`, 12 tests met echte fonts:
    - Grond `DoorFieldPainter`, vast, zonder `MowingStripesPainter`; licht thema in licht en in donker.
    - Hoofdknop inkt met schaduw 3, ≥ 54, 18 opzij. "Later" wit met inkrand en schaduw 3, ≥ 44×44, 18 van rechts. Stippen met inkrand.
    - Puntenkaart zonder schaduw met inkrand 1,5, ronding 24, drie stippellijnen, geen `Divider`, kop Archivo Black 24, perzik/veldgroen rondjes.
    - Uitnodig-knoppen met schaduw, delen ≥ 52, "Zo werkt het" in dezelfde kaart.
    - Meldingen: Daan zegt eerst de uitleg en dan "Meldingen staan aan.".
    - Speler in licht en in donker.
    - HIG (`iOSTapTargetGuideline`, `labeledTapTargetGuideline`, `textContrastGuideline`) op de uitnodig-stap en de boetes-stap.
    - SE 320×568 bij 2× en 3,12×: alle vier de stappen zonder overloop, met de knoppen in beeld.
    - Push-sheet in licht nieuw, in donker oud.
  - Bestaande tests (`onboarding_intro_test`, `player_intro_test`, `push_prompt_test`) zijn **ongewijzigd** groen. Geen verwachting hoefde te veranderen.
- Key decisions:
  - De frozen `DoorBoard*`-bouwstenen leveren grond, hoofdknop, kop en notitie. Alleen "Later" is een lokale bouwsteen (`intro_board.dart`); het is een witte sticker zoals de terug- en sluitknop van de deur, geen eigen linkvariant.
  - Daan niet op de middenstip: een stap is een scrollende lijst met tekst van wisselende lengte, dus een vaste plek botst bij grote tekst. Daan staat bovenaan de lijst en tekst staat nooit los op het veld. Op een iPhone valt de middenlijn ongeveer tussen Daan en de kaart, of net achter de bovenrand van de kaart.
  - Kop, punten en uitleg in één kaart (zoals de kop van de deur in de kaart staat). Wat in de kaart tikbaar is heeft schaduw; de kaart zelf niet.
  - Push-sheet: een korte Daan-zin boven de sheet en de uitleg in de sheet. Met de hele uitleg in de ballon loopt `above` (dat buiten het scrollgebied ligt) bij grote tekst over: al bij 2× op een SE, bij 3,12× ook op een grote iPhone.
  - `IntroHeading` en het glyph-vlak van `IntroBadge` zijn alleen nog voor de donkere push-sheet. Hun vorm is ongewijzigd.
- Notes / leftovers:
  - `door_scaffold.dart` wordt niet meer door onboarding gebruikt. Na de signup-slice kan het weg.
  - Bij AX5 op de SE staat Daan onderaan zijn (hoge) ballonrij en zie je hem pas na scrollen (`PresenterSays` lijnt onderaan uit, net als bij signup).
  - Op de meldingen-stap springt de kaart omhoog als de kortere uitkomst de uitleg vervangt (niet geanimeerd).
  - Tijdens de golf compileerde signup (zusterslice) ±30 s niet. Mijn tests zijn daarna gedraaid.
- Placeholder choices:
  - Layout: Daan bovenaan op het veld, alles in één witte kaart zonder schaduw (ronding 24, padding 20/22/20/20, 18 tussen Daan en de kaart). Geen Daan op de middenstip.
  - "Later" als witte stickerknop rechtsboven, geen `DoorBoardLink`.
  - Stippen 10 hoog, de huidige 26 breed, wit voor wat nog komt.
  - Iconen: pijl op Volgende en Naar de app, `bellRinging` op Meldingen aanzetten.
  - Tinten: opstelling ijs → veldgroen, meldingen veldgroen → ijs.
  - Speler-intro: Daan zegt de welkomsttekst. Meldingen-stap: Daan zegt de uitkomst in plaats van de regel met het vinkje.
  - Copy: `pushPromptDaan` "Zal ik je een seintje geven?" (nieuw in `push_nl.arb`). De laadfout als Daan-notitie is "<pmTlLoadError> <foutreden>" in één ballon.
  - Delen 52 hoog, kopiëren en QR 44. "Geen haast…" in Figtree 14 `inkSoft` onderaan de kaart.
  - De cijfers 1-2-3 groeien niet mee met grote tekst.
- Runtime-unverified: niet in de simulator bekeken. Wel gezien via tijdelijke renders met echte fonts (weer weggehaald):
  - 390×844: alle vier trainerstappen en de uitkomst; de speler in donker.
  - SE 1×: uitnodigen en boetes.
  - SE AX5: uitnodigen en meldingen.
  - De push-sheet in licht.

  Niet live bekeken: het swipen tussen stappen, het indrukken van de knoppen, Android-terug op een toestel, VoiceOver, de echte toestemmingsvraag, de overgang van inloggen/meedoen/aanmelden naar de intro, en de donkere push-sheet (alleen de widgettest).

## Slice 22: Teaminstellingen en pushvoorkeuren als stickers (11 december 2026)
- Shipped: ronde zonder bord, deel instellingen. Licht (`lib/features/settings/presentation/`, `notification_preferences_screen.dart`), donker ongewijzigd (elke wijziging zit achter `dark`):
  - **Gedeelde bouwstenen** (`settings_ui.dart`; de publieke signaturen zijn gelijk gebleven, alleen dingen toegevoegd):
    - `SettingsSection`: in licht een eigen kop in cond 14 inkt (4/4/7, zoals de sectiekop van Profiel; `trailing` blijft werken) en een `AppCard(lifted: false)`. Dat is een witte kaart met inkrand zonder schaduw, want er staan velden, schakelaars of uitleg in. Donker blijft `SectionCard`. Nieuw: `SettingsSection.boardTitleStyle()`.
    - `SettingsToggleRow`:
      - Licht krijgt de rij van Profiel: `SettingsRow.boardPadding`, titel 700 16, uitleg 13 `muted`, 12 tot de `StickerSwitch`.
      - `inset` (key `settings-toggle-inset`) is een crème vlak (`raised` `#fffdf4`) met inkrand 1,5, ronding 14 en geen schaduw. De titel is 700 15.
    - `SettingsNotice`: in licht een crème paneel met inkrand, ronding 14 en geen schaduw (key `settings-notice-panel`). Een waarschuwing is perzik in plaats van amber. Het icoon en de titel 700 15 staan in inkt, de tekst is 13.
    - `SettingsOptionTile` (nu een StatefulWidget met dezelfde constructor; key `settings-option-face`):
      - Licht: een tikbare witte sticker met ronding 14, inkrand en schaduw 2. Ingedrukt schuift hij 2/2 in zijn schaduw.
      - Gekozen is zon-geel zonder schaduw. Uitgeschakeld heeft ook geen schaduw.
      - Het rondje is wit met inkrand, gekozen met een inkstip van 10 (`settings-option-dot`). Titel 700 15, uitleg 13 `muted`.
    - `SettingsFieldLabel`: licht cond 12 in inkt met 6 tot het veld (`boardStyle()`).
    - `SettingsHint`: licht 13 `muted`. Een fout is 13/600 in `dangerText` (`boardErrorStyle`).
    - Nieuwe helpers:
      - `settingsSide(context)` (18/12) en `settingsGap(context)` (14/12).
      - `SettingsSaveButton`: `PrimaryButton` in de clubkleur, in licht 52 hoog.
      - `SettingsDaan(title, text, inSheet)`: `DaanBubble` 80 op een tab, 64 links in een sheet.
      - `SettingsTag(label, fill)`: cond 11 in hoofdletters, inkrand, 1/7, zoals de `FinesPill`.
  - **Scherm** (`settings_view.dart`): zijmarge 18 en 14 tussen de blokken (donker 12/12). De skeleton heeft in licht ronding 18. De alleen-lezenmelding is een crème paneel.
  - **Team** (`team_tab.dart`):
    - Delen gescheiden door een stippellijn (logo | naam | kleur | opstelling).
    - Logovak wit met inkrand, ronding 14. "Geen logo" 12/600 `muted`.
    - Veldfout via `errorStyle` in `dangerText` 600.
    - Kleurvoorbeeld zonder schaduw: je kunt er niet op tikken.
    - Opslaan 52 hoog.
    - Agenda-links en "Op je laptop": icoon in inkt, label 700 15, adres 13. Kopiëren en delen zijn `StickerIconButton` 44 met schaduw (de keys staan op het tikvlak). Boven elke link een stippellijn.
  - **Seizoen** (`season_tab.dart`):
    - Seizoen 700 16 en bereik 13. Periode-rijen 12/14 met naam 700 15. Afgesloten is een `SettingsTag` (key `settings-period-closed-<id>`).
    - "Seizoenen en periodes" is een tikbare sticker (schaduw 4) met de `agenda`-glyph 26, titel 700 16, uitleg 13 en een inkt-chevron, minstens 54 hoog.
    - Verlopen is een perzik paneel.
  - **Deadlines** (`rsvp_tab.dart`):
    - De optietegels zijn stickers. In licht staan ze bij een tekstschaal van 1,6 of meer onder elkaar; eerst brak "Wekelijks" bij AX5 midden in het woord.
    - "Na de deadline" komt in licht uit Daans ballon (`SettingsDaan`, key `settings-rsvp-after`, titel plus tekst plus hint). Het is de enige Daan op de tab.
    - Opslaan 52 hoog.
  - **Functies** (`features_tab.dart`):
    - Rijen zoals op Profiel, met stippellijnen en `StickerSwitch`.
    - Subinstellingen zijn crème vlakken met inkrand en 10 ertussen. "Bij de 0" ook crème met inkrand en titel 700 15.
    - Zijmarge van de extra's 14.
  - **Diensten**:
    - Lijst (`duty_types_tab.dart`):
      - De lijst is tikbaar en heeft dus schaduw 4. Bij alleen-lezen ligt hij plat.
      - Rij 12/14 met de glyph in een crème vak van 40 (inkrand, ronding 12, key `settings-duty-glyph-<id>`) en de naam in 700 16.
      - De soorten staan als `SettingsTag` in hoofdletters: Auto in `chosenPresent`, Melden in perzik (geen amber).
      - De prullenbak staat in `dangerText`.
    - Dienstsoort-sheet (`duty_type_sheet.dart`), dezelfde regels als in slice 18/19:
      - Labels cond 12. "Als de ingedeelde zich afmeldt" is nu ook zo'n label.
      - Delen gescheiden door een stippellijn (14 erboven en eronder).
      - Een fout die niet bij een veld hoort, zegt Daan bovenin (key `settings-duty-form-error`). Een naamfout staat klein onder het veld in `dangerText` 600.
      - Icoontegels zijn witte stickers van 44 (ronding 12, schaduw 2, indrukken, 8 ertussen; key `settings-duty-icon-face`). Het gekozen icoon is zon-geel zonder schaduw.
      - Opslaan in de clubkleur, 52 hoog.
      - Er staat geen Daan boven de sheet.
  - **Pushvoorkeuren** (`/profile/notifications`):
    - Zijmarge 18.
    - De voetnoot (`profileNextNotificationsFooter`) zegt Daan onder de lijst (key `notification-preferences-daan`, 14 eronder). In licht staat er geen `SettingsFooter` meer.
    - De fout gaat via `EmptyState` (Daan).
    - De skeleton is een `AppCard` met ronding 18 zonder schaduw.
    - De rijen komen ongewijzigd uit `SettingsRow`/`SettingsGroup`.
  - Tests:
    - Nieuw `test/features/settings/settings_board_test.dart`, groep "teaminstellingen (licht)", 17 tests. Gedekt: marges en gaps, sectiekop en kaart zonder schaduw, labels en stippellijnen, Opslaan 52, veldfout, logo/voorbeeld/inset, agenda-stickerknoppen, Functies, "Bij de 0", optietegels plus indrukken, stapelen bij grote tekst, Daan op Deadlines, Seizoen (perzik, labeltje, link met schaduw), alleen-lezen, Diensten-lijst, sheet (labels, stippellijnen, icoontegels, geen Daan), sheet-fouten (Daan bovenin, naamfout), en donker in de oude vorm.
    - Nieuw `test/features/notifications/notification_preferences_screen_test.dart`, groep "pushvoorkeuren (licht)", 4 tests: marge, rijen en Daan; fout via Daan; laden; donker in de oude vorm.
    - Aangepast in `settings_screen_test.dart`, omdat de vorm het afdwong:
      - De badgeverwachtingen zijn nu 'BIJ UITWEDSTRIJD'/'BIJ WEDSTRIJD' in hoofdletters.
      - In de 422-test staat een `pumpAndSettle` na `enterText`. De sheet is nu langer dan het testvenster, en het gefocuste naamveld scrolde zichzelf terug nadat `ensureVisible` naar Opslaan was gegaan.
    - Seasons- en notifications-tests zijn ongewijzigd groen.
- Key decisions:
  - Hooguit één Daan per tab of sheet:
    - Deadlines: "Na de deadline".
    - Diensten leeg: `EmptyState`.
    - Dienstsoort-sheet: alleen bij een formulierfout.
    - Pushvoorkeuren: de voetnoot.
    - De alleen-lezenmelding blijft een crème paneel en geen Daan. Anders staan er bij alleen-lezen twee Daans op Deadlines of op een lege Diensten-tab.
  - `SettingsSection` is in licht altijd plat. `/seasons` verandert mee, en daar ligt de periodelijst nu ook plat, hoewel de rijen tikbaar zijn.
  - Veldfouten houden `errorText` (rode rand), zoals de zusterslices. Alleen de letter is in licht `dangerText` 600.
  - `HourPicker` is niet aangepast. De voorkeuzes zijn al de core-`StickerChoicePill` en het eigen getal is het thema-veld (crème, inkrand 1,5).
  - Geen nieuwe l10n-keys. `settings_nl.arb` en `notifications_nl.arb` zijn niet aangeraakt.
- Notes / leftovers:
  - `/seasons` (buiten scope):
    - Zijmarge en gaps zijn nog 12.
    - De kop met de `TextButton` "Bewerken" is 48 hoog.
    - Het eigen `_StatusTag` zou `SettingsTag` kunnen worden.
    - "Periode toevoegen" is nog een `TextButton`.
  - `SettingsGroup` (bevroren, profile) houdt op de pushvoorkeuren zijn schaduw, terwijl er alleen schakelaars in staan.
  - De sleutel `notificationsPreferencesIntro` is ongebruikt.
  - De core-`StickerChoicePill` heeft ongekozen een beige `t.line`-rand zonder schaduw en gekozen een schaduw. Dat is andersom dan de optietegel-regel.
  - Een tijdelijke audit van de andere tabs (weer weggehaald) gaf op Deadlines en Functies een contrastmelding van 1,01 op het kiezerlabel. Na het scrollen ligt dat label onder de vervaagde kop: hetzelfde valse alarm als in slice 15. De officiële audit dekt alleen de Team-tab en is groen. Er zijn geen nieuwe uitzonderingen.
  - Bij een serverfout in de dienstsoort-sheet staan er even twee Daans (toast plus sheet), zoals in slice 18/19.
- Placeholder choices:
  - Daan zegt "Na de deadline" met de hint erbij in één ballon.
  - Op de pushvoorkeuren sluit Daan de lijst af met de voetnoot; de intro blijft weg.
  - Rondje van de optietegel: wit met inkrand en een inkstip van 10.
  - Labeltjes: Auto `chosenPresent`, Melden perzik, de rest wit.
  - Icoontegels 44 met ronding 12 en 8 ertussen.
  - Kopiëren en delen als `StickerIconButton` 44.
  - Logovak wit. "Geen logo" 12/600.
  - Kleurvoorbeeld zonder schaduw.
  - Glyph-vak van een dienstsoort crème 40, ronding 12.
  - Hints in licht 13 (was 12).
  - `agenda`-glyph bij "Seizoenen en periodes".
  - Optietegels stapelen vanaf tekstschaal 1,6.
- Runtime-unverified: niet in de simulator. Gezien via audit-shots met echte fonts:
  - Officieel: `promax-1x_settings`, `+dienst`, `+dienst bij wedstrijd`, `promax-1x_seasons`.
  - Met een tijdelijke audit (weer weggehaald): Seizoen, Deadlines, Functies, Diensten en `/profile/notifications` op promax-1x/se-1x/promax-ax5/se-ax5.

  Niet live: indrukken van de optie- en icoontegels op een toestel, het deel-popover-anker van de stickerknop (iPad), slepen in de kleurkiezer, het toetsenbord in de sheet, Android, donker (alleen widgettests) en de maaibanen (de audit toont effen crème).

## Slice 20: Aanmelden op de deur van het bord (11 december 2026)
- Shipped: deur-schermen deel 2. Aanmelden, Meedoen en Inloggen liggen nu op dezelfde grond.
  - **Nieuw `lib/features/signup/presentation/widgets/signup_board.dart`**, gebouwd op `door_board.dart`:
    - `SignupBoard({card, leading})`: een `DoorBoardScaffold` met de compacte Daan (104) op de middenstip, zoals bij `JoinBoard`. Linksboven staat een knop die per staat verschilt.
    - `SignupBoardButton({tapKey, label, onTap, back})`: een `StickerIconButton` met Phosphor `x` of `caretLeft` 20 in inkt.
    - `SignupCardColumn`: een kolom met de kaartafstand (14) voor een staat die meer dan een kaartinhoud heeft (club, trainingen, jij).
    - `SignupSticker`: een witte (of zon-)sticker met inkrand 1,5, een schaduw naar keuze en ronding naar keuze.
      - Ingedrukt verdwijnt de schaduw en schuift hij in zijn schaduw.
      - Hij is zo smal als zijn inhoud, of zo breed als de ouder hem maakt.
      - `hitPadding` vergroot het tikvlak zonder dat de sticker groter wordt.
      - Semantiek: knop, `selected`, label, waarde en hint.
    - `SignupCheck`: een vinkje van 26 als sticker (wit, of gras met een inkt-`check` als hij aan staat), met puntschaduw 2.
      - De hele rij is tikbaar en minstens 44 hoog. Ingedrukt schuift het vinkje.
      - Semantiek `checked`. Tijdens het versturen is hij half doorzichtig.
  - **`signup_widgets.dart`**:
    - `SignupHeading`: een bovenregel (club, Figtree 14/700), dan `DoorBoardHeading` (titel + voetnoot), dan Daans regel als `DoorBoardNote` (key `signup-daan`).
    - `SignupProgress`: "STAP N VAN M" in cond 13 hoofdletters en een gras-`StickerBar` van 10 hoog. Het label leest gewoon voor als "Stap N van M".
    - `SignupField`: een `DoorBoardField` (label in cond boven, crème veld, geen zwevend label). Een fout staat eronder als Daan-notitie met `error: true`.
      - Het blijft altijd dezelfde `Column`. Een live fout die verschijnt, haalt het veld dus niet weg en de focus blijft staan.
    - `SignupClubMark`: een crème rondje met inkrand en de letter in Archivo Black (`FittedBox`), of het logo.
    - `SignupChoice` is weg.
  - **`SignupScreen`**:
    - Laadfout via `JoinBoardMessage` en laden via `JoinBoardLoading`, allebei met sluitknop (`join-close`).
    - Elke stap is één `DoorBoardCard` (key `signup-step-<stap>`) met eerst de voortgang.
    - Eerste stap: sluitknop `signup-close`. Daarna terugknop `signup-back`.
    - Sport: elke sport als tikbaar `JoinBoardPanel` met pijltje (`signup-sport-<sport>`), dan de foutnotitie, dan de link `signup-other-sport-link`.
    - Team: het veld `signup-designation` heeft als label het woord van de sport ("Team", "Elftal", …).
    - Bezet: kop + Daan, knop `signup-taken-login`, links eronder.
    - Jij:
      - Naam- en e-mailveld met label. De live e-mailfout staat als Daan-notitie onder het veld.
      - De bron als zon/witte pillen-stickers in een `Wrap`.
      - De twee vinkjes als `SignupCheck`.
      - Voorwaarden en privacyverklaring als twee links naast elkaar.
    - Programma: veld `signup-feed` met label, dan de foutnotitie, dan de knop.
  - **`signup_club_step.dart`**:
    - Zoeken: veld "Zoek je club" met een inkt-spinner als suffix. Resultaten als tikbare panelen (10 ertussen). "Geen resultaten" en "nog N" zijn Daan-notities. Daaronder de link "Mijn club staat er niet tussen".
    - Gekozen: een crème paneel zonder schaduw (clubmerk 96 + naam), dan de knop en de link "Andere club".
    - Handmatig: veld "Clubnaam", dan de logotegel als tikbaar paneel (crème vak 48 met plus of logo). Met een logo staat ernaast een losse `StickerIconButton` `signup-logo-remove`. Daarna de knop en de link terug naar de lijst.
  - **`signup_training_step.dart`**: zeven dag-stickers (zon als gekozen, puntschaduw 2) op een rij. Per gekozen dag een lila vlak zonder schaduw (training, regel 3) met:
    - de dagnaam in cond;
    - begin- en eindtijd als witte stickers (Archivo Black 16);
    - het veld "Veld (optioneel)".
  - **`signup_results.dart`**:
    - Verstuurd: kop, dan Daans regel + voetnoot in één notitie, het adres in een crème paneel, de knop, en de webadresregel als gecentreerde sticker (kopiëren + toast).
    - Aangevraagd: kop + tekst, het adres crème, de voetnoot als Daan-notitie, dan de link "Sluiten".
  - **`signup_other_sport.dart`**: vier velden met label, de foutnotitie, de knop, en de voetnoot als Daan-notitie.
  - **`join_door.dart`**: alleen `isInvalidLinkError` en `joinErrorText` zijn over, met de imports `api_exception` en `app_localizations`. `DoorSubtitle`, `DoorFootnote`, `DoorLinkButton`, `DoorPanel`, `JoinDoor`, `JoinLoading`, `JoinMessage` en de import van `door_scaffold.dart` zijn weg.
  - l10n (`signup_nl.arb`):
    - Hernoemd: `signupNameHint`→`signupNameLabel`, `signupEmailHint`→`signupEmailLabel`, `signupClubNameHint`→`signupClubNameLabel`, `signupOtherSportHint`→`signupOtherSportLabel` en `signupVenueHint`→`signupVenueLabel`.
    - Nieuw:
      - `signupEmailPlaceholder` "naam@voorbeeld.nl"
      - `signupClubSearchLabel` "Zoek je club"
      - `signupDesignationLabel` "Team"
      - `signupFeedLabel` "Link naar het programma"
    - Weg (dood): `signupSportSubtitle`, `signupClubSubtitle`, `signupClubManualSubtitle`, `signupYouSubtitle` en `signupTrainingsSubtitle`.
  - Tests: nieuw `test/features/signup/signup_board_test.dart` met echte fonts. De groep "deur Aanmelden" heeft 12 tests:
    - De grond is `DoorFieldPainter`, scrolt niet mee en `MowingStripesPainter` is weg.
    - Kaart wit, inkrand, ronding 24, schaduw 4, op 18/18. Ook in donker is het exact dezelfde deur.
    - Sluit- en terugknop wit met schaduw 3, 44×44.
    - Knoppen inkt met schaduw 3 en ≥ 54. Links ≥ 44.
    - Sport, club, dag en tijd zijn witte stickers met schaduw. Ingedrukt verdwijnt de schaduw en schuiven ze in hun schaduw.
    - Velden: label boven, crème vulling, geen zwevend label, geen `errorText`.
    - Fouten zijn een Daan-notitie tussen veld en knop, in `dangerText` op crème en zonder rood vlak:
      - live e-mail ongeldig (de focus blijft in het veld);
      - 429 bij de trainingen (tussen het lila vlak en de knop).
    - Trainingen: dag-sticker in zon, lila vlak zonder schaduw, tijd-sticker. Jij: bron-sticker en vinkje.
    - Verstuurd, laadfout en andere sport.
    - HIG (iOSTapTarget, labeledTapTarget, textContrast) op de sport- en clubstap.
    - SE 320×568 bij 2× en 3,12×: van sport tot verstuurd loopt niets over.
  - `signup_screen_test` (11 tests) is ongewijzigd groen, op één ding na: het stappenlabel staat nu in hoofdletters. Deze vier verwachtingen zijn aangepast:
    - `'Stap 1 van 5'` → `'STAP 1 VAN 5'` (twee keer)
    - `'Stap 2 van 5'` → `'STAP 2 VAN 5'`
    - `'Stap 5 van 5'` → `'STAP 5 VAN 5'`
  - De join-tests en `test/core/router` zijn ongewijzigd groen.
- Key decisions:
  - Elke stap is één `DoorBoardCard` met de stapkey. Bij een stapwissel wordt alleen de kaart opnieuw gebouwd; grond, knop en Daan blijven staan (net als in slice 17).
  - De voetnoot van een stap staat als tekst onder de kop, en Daans regel als notitie daaronder. Zo blijven beide teksten zoals ze waren, zonder nieuwe copy. Bij verstuurd staan ze in één notitie, want twee keer Daan direct onder elkaar las dubbel.
  - De sportkeuze en de clubresultaten gebruiken `JoinBoardPanel` uit slice 17. Zo zien kiezen in Meedoen en in Aanmelden er hetzelfde uit.
  - Lila vlak voor een trainingsdag (regel 3), zon voor wat jij kiest (dag, bron), gras voor de voortgang en het vinkje. Nergens rood, behalve `dangerText` in de notitie.
  - In de bordkaart mag geen `LayoutBuilder` (`DoorBoardScaffold` gebruikt `IntrinsicHeight`). Dag, tijd en clubletter passen zich dus aan met `FittedBox`.
  - De dag-stickers krijgen `hitPadding` 3. Zo komen de tikcellen op 390 breed op ruim 44 zonder dat de rij uit de kaart loopt.
  - De logo-verwijderknop staat naast de tegel en niet erin. Anders slikt de `MergeSemantics` van het paneel hem in.
  - Geen nieuw gedrag: controller, API, `SignupScreen({String? sport})` en alle bestaande test-keys zijn hetzelfde gebleven. Op één key na, zie hieronder.
- Notes / leftovers:
  - Key hernoemd: de kolom van de zoekweergave heette ook `signup-club-search`, net als het zoekveld zelf (een dubbele key die al bestond). De kolom heet nu `signup-club-search-view`. Het veld houdt `signup-club-search`, en geen test gebruikte de kolom-key.
  - Het stappenlabel is nu hoofdletters op het scherm (cond-labelregel 4). Een screenreader leest "Stap N van M" (`semanticsLabel`).
  - `door_scaffold.dart` heeft in `lib` geen gebruikers meer: signup is weg, en onboarding is in w4s2 weg. Alleen de bordtests importeren het nog, om te checken dat `MowingStripesPainter` weg is. Opruimen kan in een volgende slice. Die tests moeten dan een andere afwezigheidscheck krijgen of de check laten vallen.
  - Lange kaarten (jij, trainingen, andere sport) duwen Daan omhoog en dan uit beeld. De kaart scrolt onder de vaste knop linksboven door, net als bij Meedoen.
  - Op SE bij AX5 worden de koppen en Daans regels erg hoog (een paar woorden per regel). Er loopt niets over, maar het is veel scrollen.
- Placeholder choices:
  - Held: de compacte Daan (104) op de middenstip voor alle staten, ook laden, laadfout, verstuurd en aangevraagd.
  - Linksboven: sluiten (`x`) op de eerste stap en bij laden/fout/verstuurd/aangevraagd, terug (`caretLeft`) vanaf stap 2 en bij andere sport.
  - Voortgang: "STAP N VAN M" in cond 13 en een gras-balk van 10 hoog.
  - Bovenregel (clubnaam) boven de kop in Figtree 14/700 `inkSoft`, niet in hoofdletters.
  - Clubmerk: crème rondje met inkrand, letter in Archivo Black. Gekozen club: merk 96 en naam Figtree 18/700 in een crème paneel.
  - Logotegel: crème vak 48 met ronding 10, Phosphor `plus`. Verwijderen met een `x` 18-sticker ernaast.
  - Dag-stickers: twee letters in cond 14 hoofdletters, ronding 12, puntschaduw 2. Tijd-stickers: Archivo Black 16. Het streepje ertussen wordt niet voorgelezen.
  - Bron-pillen: ronding 999, cond 14 hoofdletters, zon als gekozen.
  - Vinkje: 26, gras met inkt-`check` 16.
  - Voorwaarden en privacyverklaring als twee links naast elkaar, boven de knop.
  - Webadresregel: een witte sticker met `laptop`- en kopieer-icoon, tekst gecentreerd.
  - Copy:
    - Labels "Je naam", "E-mailadres", "Clubnaam", "Zoek je club", "Veld (optioneel)", "Link naar het programma", en voor team het woord van de sport (terugval "Team").
    - Het e-mailveld (jij en andere sport) heeft de placeholder "naam@voorbeeld.nl", net als bij Meedoen. Naam en clubnaam hebben geen placeholder.
- Runtime-unverified: niet in de simulator bekeken. Wel gezien via tijdelijke renders met echte fonts (weer weggehaald):
  - 390×844: sport, club zoeken, team, jij (boven en onder, met e-mailfout), trainingen (boven en onder), verstuurd, andere sport, club handmatig, laadfout in donker.
  - SE AX5: sport en club.

  Niet live: het echte toetsenbord (autofocus, scrollPadding, de held die wegschuift), de tijdkiezer, de logokiezer, de kopieertoast, het indrukken op een toestel, VoiceOver, Android, en de overgang van inloggen naar aanmelden en terug.

Wave 4 ✓ (3 slices): Aanmelden (20), Intro's + push-sheet (21), Teaminstellingen + pushvoorkeuren (22) — poort groen: analyze, format, 2324 tests.

## Slice 25: opruimen (oude deur, dode kaart, duplicaten) + tabbalk vastgepind (11 december 2026)
**Shipped**
- `lib/features/auth/presentation/widgets/door_scaffold.dart` verwijderd (`DoorScaffold`, `MowingStripesPainter`).
  Eerst zijn import en de afwezigheidscheck uit `join_board_test.dart`, `signup_board_test.dart` en
  `intro_board_test.dart` gehaald. De check op `DoorFieldPainter` als grond blijft, en de doc-comment van
  `_expectDoor` noemt die nu. Comment in `door_board.dart` bijgewerkt: meedoen/voorwaarden/geen-team/aanmelden/intro's
  bouwen erop voort.
- `AppIconCard` (`app_settings.dart`) en `ProfileCardHeader` (`profile_ui.dart`) weg, met hun ongebruikte imports
  (`session_providers`, `profile_ui` in app_settings; `assistje_tokens` in profile_ui). De uitleg van de kaart staat
  nu boven `AppIconChoices`. De testgroep in `test/core/app_icon/app_icon_test.dart` heet `'AppIconChoices'` en pompt
  de echte gastheer `NextThemeGroup` (groep "Weergave"). Daarmee zijn de drie gedragingen gedekt: standaard clublogo,
  Assistje kiezen wordt bewaard (en terug), en geen keuze zonder clubwapen. Die laatste is de poort in
  `NextThemeGroup`, niet in de widget zelf. Comment in `hig_audit_test.dart` aangepast.
- `fines_screen.dart`: `_owedInk`/`_gainInk` weg; nu `finesOwedInk`/`finesGainInk`. De open-pil in `_PersonRow` is
  `FinesPill(key: ValueKey('fines-row-open-<key>'), label: …)`. Rand-inkt was al `AssistjeDesign.ink`, vulling
  `chosenAbsent`, letters `finesOwedInk`, dus pixels gelijk. De test controleert nu ook dat de key op een `FinesPill`
  staat en leest de `Container` erin.
- `/duties`: `_BoardDate` weg, nu `DutiesDateBlock(date:)` (zon-band) binnen
  `ExcludeSemantics(excluding: title == dutiesDateLabel(a.scheduledFor))`. Tests gebruiken de nieuwe keys
  `duties-date-block`/`-band`, en de donkertest kijkt op `find.byType(DutiesDateBlock)`. De comment boven
  `DutiesDateBlock` noemt nu beide plekken. `DutiesDateBlock` zelf heeft geen nieuwe parameter.
- Nieuw: `test/core/shell/tab_bar_unchanged_test.dart`. In licht pint hij de 8 grijzen van `tabBarTokens`; `primary`
  blijft de clubkleur. Hij controleert ook wat er getekend wordt: de balk wit met rand `#E5E7EB` en zonder schaduw,
  de pil `#F3F4F6` zonder rand, het actieve label in de clubkleur en een inactief label `#646B78`. Verder checkt hij
  dat de crème `sunken`/`ink` van de app er níet in zitten. In donker zijn de kleuren van `tabBarTokens` gelijk aan
  `AssistjeTokens.of` en tekent de balk die.

**Key decisions**
- Datumblok en VoiceOver: `_BoardDate` las niets voor, maar de kaart noemt de datum meestal nergens anders (de titel
  is de wedstrijd of de persoon/groep). Daarom leest het blok de datum nu voor ("ma 12 okt"), behalve als de titel
  zelf de datum is. Dat gebeurt bij een beurt zonder wie (een groepsdienst zonder groepsnaam), en dan zou hij twee keer
  klinken. Twee tests: de wedstrijdbeurten lezen elk de datum één keer, direct voor de titel; de beurt zonder wie leest
  hem één keer. Ik heb gecontroleerd dat de tweede test faalt (2 i.p.v. 1) als `excluding` uit staat.
- De poort "geen keuze zonder clubwapen" test ik via `NextThemeGroup`, niet via een wrapper in de test. Dat is de
  code die echt poort.

**Notes / leftovers**
- `FinesPill` zet `maxLines: 1` op het label; de oude pil had dat niet. Bij één regel zie je geen verschil. Alleen bij
  extreem grote tekst knipt de pil nu waar hij vroeger kon afbreken. Ik heb dit niet in de simulator op AX5 bekeken.
- Bij het opruimen kwam ik verder niets tegen dat binnen deze lijst viel.
- Een `git rm --cached` om te kijken of `door_scaffold.dart` getrackt was, zette per ongeluk een verwijdering in de
  index. Die heb ik meteen teruggezet met `git reset -q -- <pad>`. De index is leeg; het bestand is alleen uit de
  werkmap verwijderd.

Runtime-unverified: VoiceOver op `/duties` (de datum wordt nu voorgelezen) en de boetepot-pil. Beide zijn alleen
headless getest; de vorm hoort niet te veranderen.

## Slice 24: in-app /onboarding, voortgangskaart en /seasons als stickers (11 december 2026)
- Shipped: ronde zonder bord, licht only (elke wijziging zit achter `dark`, donker exact de oude boom).
  - **`/onboarding`** (`onboarding_screen.dart`):
    - Zijmarge 18 (donker 16).
    - Kop in de stijl van de accountkop op Profiel (`_BoardTeamHeader`):
      - Een wit logovak van 68 met inkrand en ronding 18, zonder schaduw, key `onboarding-team-logo`. Zonder logo de `rocket`-glyph 40.
      - "Welkom bij" in Figtree 14/700 `inkSoft`.
      - De teamnaam in Archivo Black 22, maximaal 2 regels.
    - Daan zegt de stand ("Nog N stappen…" of "Alles staat…"), key `onboarding-summary` op de `DaanBubble`. Dit is de enige Daan op het scherm.
    - `_Caption`: de sectiekop van Profiel (`SettingsSection.boardTitleStyle()`, 4/18/4/7).
    - De stappen staan in één `AppCard` met ronding 18, inkrand en `lifted: false`.
    - "Eerste wedstrijd" is een tikbare sticker met ronding 18 en schaduw 4.
    - Onderaan, 24 lager:
      - "Naar de app" via `SettingsSaveButton` (52 hoog).
      - "Overslaan" als `SecondaryButton` over de volle breedte (wit, schaduw 3, 44 hoog, spinner tijdens afronden).
  - **Stappen** (`onboarding_step_row.dart`):
    - Rij 12/14, titel 700 16 in inkt (een komende stap in `muted`), tekst 14 `inkSoft` of 13 `muted`.
    - De glyph (26) staat in een crème vak van 40 met inkrand en ronding 12, key `onboarding-step-<key>-tile`. Een komende stap is gedimd (0,5).
    - Gedaan is een veldgroene sticker van 26 (ronding 8, inkrand, inkt-`check` 16) zonder schaduw. Hij staat op de bestaande key `onboarding-step-<key>-done`.
    - Een inkt-pijltje 14. Een gedane rij is minstens 54 hoog.
    - Tussen de rijen een `StickerDivider` in plaats van de ingesprongen `lineSoft`-lijn.
    - `OnboardingMatchRow`: ronding 18, padding 14, titel 700 16, moment 13, inkt-pijltje.
    - Nieuw `onboardingStepGlyph()` in `onboarding_ui.dart`, gedeeld met de voortgangskaart.
  - **Voortgangskaart** (`onboarding_progress_card.dart`, signatuur gelijk):
    - Tegel 44 crème met inkrand en ronding 12, glyph 28, key `onboarding-progress-tile`.
    - Titel 700 16 in inkt.
    - Een inkt-`caretRight` 14, key `onboarding-progress-chevron`.
    - Padding 14 rondom en 14 eronder (donker 12). De schaduw 4 had hij al via `AppCard.onTap`.
  - **`/seasons`** (`seasons_screen.dart`): `settingsSide`/`settingsGap` (18/14, donker 12/12). De laad-skeleton heeft in licht ronding 18.
  - **Kaarten** (`seasons_sections.dart`):
    - Lopend seizoen:
      - De kop heeft in licht geen `trailing` meer, dus blijft hij laag (< 30).
      - "Bewerken" is een `StickerIconButton` van 44 (potlood, label "Bewerken", `tapKey` `seasons-edit`) rechts in de kaart.
      - Het seizoen staat in Archivo Black 22 met het labeltje erachter in een `Wrap`. Het bereik is 13 `muted`.
    - `_StatusTag`: in licht een `SettingsTag` (actief `chosenPresent`, verlopen perzik, afgesloten wit). In donker de oude eigen vorm. De keys staan op de buitenste widget.
    - Periode-rij:
      - 12/14, naam 700 15, regel 13 `muted`.
      - Het menu is een `StickerIconButton` van 44 met `dotsThree` (`tapKey` `seasons-period-menu-<id>`).
      - De menulogica zit nu in `_menu()`.
    - "Periode toevoegen" is een `SecondaryButton` met plus, op 14/12/14/14 onder een stippellijn.
  - **Sheets** (`season_form_sheet.dart`, `period_form_sheet.dart`, helpers in `seasons_ui.dart`):
    - Labels via `SettingsFieldLabel` (cond 12 inkt).
    - Delen gescheiden door `seasonsSheetGap()`: een stippellijn met 14 erboven en eronder (donker 16 lucht).
    - Veldfouten via `errorStyle: SettingsHint.boardErrorStyle`. Een datumfout via `SettingsHint(error: true)`.
    - Een formulierfout (422 met alleen `message`) zegt Daan bovenin (`SeasonsFormError` → `SettingsDaan(inSheet: true)`).
    - De notitie in de seizoen-sheet is een `SettingsNotice`: crème paneel met inkrand, geen schaduw, key `season-form-note`.
    - Opslaan via `SettingsSaveButton` (52).
    - Annuleren via het nieuwe `SeasonsCancelButton`: een witte `SecondaryButton` over de volle breedte, 10 onder Opslaan, keys `season-cancel`/`period-cancel`. In donker blijft het de `TextButton`.
    - Nieuwe form-keys `season-form`/`period-form`.
    - `SeasonDateField` in licht:
      - Label cond, `Material` crème met inkrand 1,5 en ronding 14, minstens 48 hoog, key `season-date-face`.
      - `agenda`-glyph 22 links, waarde 15/600 in inkt (placeholder 15 `muted`), wis-x in inkt.
      - Fout via `SettingsHint`.
  - Tests:
    - Nieuw `test/features/onboarding/onboarding_board_test.dart` met echte fonts, 12 tests. Gedekt:
      - marge 18, logo, naam en Daan;
      - sectiekoppen cond, stappenkaart plat met inkrand en 2 stippellijnen, geen haarlijnen;
      - tegel, gedaan-sticker, rij ≥ 54 met inkt-pijltje en de CTA;
      - de wedstrijdkaart met schaduw 4;
      - Overslaan als `SecondaryButton` zonder `TextButton`, en "Naar de app" 52 hoog;
      - de voortgangskaart (schaduw 4, tegel, titel, pijltje, 14 tot de tabs);
      - HIG (iOSTapTarget, labeledTapTarget, textContrast) op 390×844;
      - SE 320×568 bij 2× en 3,12×;
      - donker: scherm en kaart in de oude vorm.
    - Nieuw `test/features/seasons/seasons_board_test.dart` met echte fonts, 14 tests. Gedekt:
      - marges en gaps;
      - lage kop, Bewerken-stickerknop (44, schaduw 3), Archivo Black 22, actief-labeltje;
      - periodes: stippellijn, 700 15, wit labeltje, menu 44 dat nog werkt;
      - verlopen in perzik;
      - toevoegen als stickerknop;
      - seizoen-sheet: labels, 2 stippellijnen, crème datumveld, crème notitie, Opslaan 52, Annuleer-sticker die sluit, geen Daan;
      - formulierfout bij Daan bovenin, en datum- en naamfout in `dangerText` 600;
      - periode-sheet: nieuw met 1 stippellijn, bewerken met 2 stippellijnen en het aantal;
      - HIG op het scherm en de sheet;
      - SE bij 2× en 3,12× (scherm en sheet);
      - donker: de oude vorm.
    - Bestaande onboarding-, seasons-, settings-, agenda-, router- en route_reachability-tests zijn ongewijzigd groen. Er hoefde geen bestaande test mee te buigen.
- Key decisions:
  - "Bewerken" staat in de kaart en niet in de kop. Een tikvlak van 44 in de kop rekt hem altijd op (de `Row` van de bevroren `SettingsSection` bepaalt de hoogte, en hit-testing kan niet buiten de kop uitsteken). Het is dezelfde `StickerIconButton` die de zusterslice naar voren schoof.
  - Stappenkaart plat: de kaart informeert. Wat erin tikbaar is (de CTA en de gedane rijen met hun inkt-pijltje) laat dat zelf zien. Dit is dezelfde keus als de periodelijst op `/seasons` (slice 22).
  - "Welkom bij" bleef als tekst gelijk (geen hoofdletters), zodat `onboarding_screen_test` ongewijzigd blijft.
  - `onboarding_screen.dart` importeert nu `settings_ui.dart` (voor `boardTitleStyle` en `SettingsSaveButton`). `seasons_sections.dart` importeert `profile/.../settings_group.dart` (voor `SettingsRow.board*`), net als `season_tab.dart`.
  - Er zijn geen l10n-keys bijgekomen. `onboarding_nl.arb` en `seasons_nl.arb` zijn niet aangeraakt.
- Notes / leftovers:
  - Bij AX5 lopen de titels van gedane stappen op 1 regel met een ellips ("Krijg je tea…"), net als vroeger (`maxLines: 1`). Twee regels bij grote tekst kan later.
  - De periodelijst op `/seasons` en de stappenkaart liggen plat, terwijl er tikbare rijen in staan (zie de keuze hierboven). Een algemene regel daarvoor kan in de opruimronde.
  - De `StickerChoicePill` (core) in "Verdeling" heeft ongekozen nog de beige `t.line`-rand zonder schaduw. Dat was al bekend uit slice 22 en valt buiten scope.
  - In de seizoen- en periode-sheet staan nooit twee Daans tegelijk. Een 422 met alleen `message` geeft alleen de sheet-Daan, en een andere serverfout alleen de toast (de bestaande `_inline`-logica).
- Placeholder choices:
  - Onboarding-kop: wit logovak 68 met ronding 18, `rocket`-glyph 40 als terugval, "Welkom bij" Figtree 14/700 `inkSoft`, naam Archivo Black 22.
  - Daan zegt de samenvatting (80, gecentreerd).
  - Staptegels crème 40 met ronding 12 voor alle soorten (geen kleur per soort). Een komende stap op 0,5 dekking.
  - Gedaan: grassticker 26 met ronding 8, zonder schaduw.
  - Overslaan als witte stickerknop over de volle breedte, met een spinner tijdens het afronden.
  - Ruimte boven de onderste knop 24 (donker 32).
  - Voortgangskaart: tegel ronding 12, glyph 28, 14 eronder.
  - Seizoen in Archivo Black 22. De settings-tab Seizoen houdt 700 16.
  - Bewerken als potlood-icoonknop in de kaart.
  - Annuleer als witte stickerknop over de volle breedte, 10 onder Opslaan.
  - Datumveld met de `agenda`-glyph links en de waarde 15/600.
- Runtime-unverified: niet in de simulator. Gezien via de audit-shots met echte fonts:
  - promax-1x en se-ax5 van `_onboarding` en `_seasons`;
  - `_seasons+seizoen`.

  Niet live: het indrukken van de icoon- en stickerknoppen op een toestel, de datumkiezer, het toetsenbord in de sheets, VoiceOver, Android, donker (alleen widgettests) en de maaibanen (de audit toont effen crème).

## Slice 23: het wedstrijddetail als stickers (ronde zonder bord) (11 december 2026)
- Shipped (alles licht-only; donker loopt via `if (dark)`/de oude tak en is pixel-gelijk):
  - `event_detail_screen.dart`:
    - Zijmarge 18 (donker 12).
    - Afgelast-melding (`event-cancelled-notice`) is een `DaanBubble` (80) met de bestaande tekst.
    - "Niemand in de lijst" (`event-no-players`) is een `DaanBubble`. Bij een afgelaste activiteit blijft het de oude regel (hooguit één Daan).
    - De opkomst ligt plat en staat in de soortkleuren.
  - `event_match_field.dart`: `EventMatchField` heeft nu een lichte tak, de kop van het bord Wedstrijd zoals `LiveField`, maar binnen de kaart:
    - ploegrondjes van 54 met inkrand 1,5 en de naam in cond 12 hoofdletters (groeit tot 1,6× mee);
    - het bordje 2° scheef, met tegels 54×64 ronding 14; die van ons is zon-geel;
    - de aftrap in één tegel;
    - de status (aftrap, eindstand, afgelast, speeltijd) in een zwart klokblok met groene letters (`match-field-clock`/`match-field-above`);
    - het label is een witte pil met inkrand;
    - de onderrand van het veld is 1,5;
    - het midden krimpt via `FittedBox` en breekt nooit.
    - Keys, signatuur, `MatchStickerCard`, `FieldMowPainter` en `matchFieldInitials` zijn ongewijzigd.
  - `event_match_hero.dart`:
    - Licht is een `AppCard` (wit, inkrand), met schaduw alleen als hij tikbaar is (live of afgelopen). Hij schuift dan in zijn schaduw.
    - De datumregel staat in cond 13 hoofdletters in inkt, met `semanticsLabel` in gewone letters.
    - Donker houdt de `MatchStickerCard`.
  - `event_info_card.dart`:
    - De kaart is plat (`lifted: false`).
    - Datum en tijden staan in cond 14 hoofdletters, het label vast aan de tijd (NBSP).
    - "Afgelast" is een roze `EventStickerTag` (`event-cancelled`) naast het type.
    - De bond-labels staan in cond 12 inkt, op de basislijn van de waarde.
  - `event_sticker.dart`: nieuw `EventChoiceSticker`. Dat is een tikbare keuze: wit of `fill`, inkrand 1,5, harde schaduw (`lift`). Ingedrukt schuift hij in zijn schaduw; zonder `onTap` heeft hij geen schaduw.
  - RSVP-pillen:
    - Elke keuze is een sticker met schaduw 3. De gekozen heeft de soortkleur van de agenda (`b4RsvpKindColor`: veld, roze of ijs).
    - Tekst Figtree 15/700 in inkt.
    - Vast: geen schaduw, opacity 0,6.
  - MOTM:
    - Elke kandidaat is een sticker met schaduw 3; jouw stem is zon-geel met het groene vinkje (rand 1,5).
    - De sectiekaart is plat.
  - Carpool:
    - De sectiekaart is plat.
    - In de sheet zijn de keuzes stickers met schaduw 3, de gekozen is zon-geel, met het rondje van `SettingsOptionTile`.
    - De plekken-knoppen zijn in inkt.
  - Diensten:
    - De kaart is plat voor spelers en heeft schaduw voor de trainer (`lifted: canAssign`).
    - Jouw dienst krijgt een zon-geel rondje met inkrand; een niet-glyph-icoon krijgt perzik.
    - Het "Jij"-label is zon-geel en recht.
    - "Afgemeld" staat in de afwezig-inkt `#8F1010` (700) in plaats van amber.
    - Sheet: het vinkje is een veldgroen rondje met inkrand (`event-duty-option-check` blijft), de ronding komt uit `AssistjeDesign.buttonRadius`, en "geen opties" is een `DaanBubble` (64).
  - Inleg:
    - De afvinklijst krijgt een veldgroen rondje met inkrand en een icoon in inkt.
    - "Afgelast" en "terugbetalen" staan in inkt 700 (geen rood of amber).
    - Zonder pot (met knop) is de kaart plat.
  - Spelerslijst:
    - Jouw rij is een zon-gele sticker (ronding 12, inkrand, schaduw 2, marge 6/2, eigen `Material` zodat de tik zichtbaar is). Er staat geen stippellijn naast, en de namen blijven recht onder elkaar.
    - De aanvoerder-"C" staat in inkt.
    - Uitgeklapt staat er een `StickerDivider` in plaats van de `lineSoft`-haarlijn.
  - `EventSectionCard` heeft optioneel `lifted` (standaard `true`, dus Spelersbeheer is ongewijzigd).
  - `EventResponsesCard` heeft optioneel `lifted` (standaard `true`) en `kindColors` (standaard `false`). Alleen het detail zet ze aan, dus attendance is ongewijzigd.
  - Het skelet heeft info en opkomst plat.
  - Tests:
    - Nieuw `test/features/event/event_board_test.dart` (21 tests, echte fonts): zijmarge 18/12, plat en schaduw per kaart, de veldkop (rand, rondjes 54, 2° scheef, zon-gele tegel, klok), RSVP, MOTM, carpool-sheet, diensten (speler en trainer), inleg, jouw rij, afgelast, lege lijst, een kleurenveeg over het hele scherm (geen `StatusColors`, `#991B1B`, `#111827`, `#FF6B5E`, `t.line` of `t.lineSoft` in licht), donker in de oude vorm, en SE 320×568 bij 2× en 3,12× zonder overloop.
    - Bestaande test aangepast waar de vorm dat afdwong, alleen `event_match_hero_test`: `'Verzamelen 13:15'` werd `'VERZAMELEN 13:15'`, omdat de datumregel nu cond-hoofdletters met een vaste spatie heeft.
- Key decisions:
  - Keuzetaal binnen dit scherm: alles wat tikbaar is ligt op de grond (schaduw 3), ook de gekozen. De keuze zelf verschilt alleen in kleur: soortkleur bij RSVP, zon-geel bij jouw stem en de carpoolkeuze. Dat volgt regel 2 en de hint van de slice. Het wijkt wel af van de agenda-rondjes en de Afmelden-chips (daar zijn ongekozen keuzes plat) en van `SettingsOptionTile` (daar is de gekozen plat). Ter review.
  - Kaarten:
    - tikbaar en met schaduw: de wedstrijdkop (live of afgelopen), de spelersgroepen (rijen klappen uit), diensten voor de trainer en de pot;
    - informerend, dus plat: info met RSVP en knoppen, opkomst, MOTM, carpool, diensten voor spelers, inleg zonder pot, en de wedstrijdkop vóór de aftrap.
  - De wedstrijdkop blijft één kaart met het veld bovenin (zoals de agendakaart), met de inhoud van het bord Wedstrijd. Het bordje is het enige scheve ding; daarom is het "Jij"-label bij diensten recht.
  - Afgelast = roze (rood wordt roze). De uitleg komt van Daan. Een afgelaste wedstrijd zonder spelers krijgt geen tweede Daan.
  - `LiveField` wordt niet hergebruikt: die is een eigen sticker en hoort niet in een kaart. De lichte ploegrondjes zijn daarom een private kopie (`_LightTeamMark`) in `event_match_field.dart`.
- Notes / leftovers:
  - `_LightTeamMark` staat nu twee keer, in `event_match_field.dart` en in `live_scoreboard.dart`. Samenvoegen kan zodra live in scope is.
  - Attendance gebruikt `EventResponsesCard` nog met de oude balkkleuren (koraal voor afwezig) en schaduw. `lifted: false, kindColors: true` aanzetten in `attendance_view.dart` maakt het gelijk.
  - `#8F1010` ("afgemeld" bij diensten, via `eventStickerTintInk`) is net als `finesOwedInk` kandidaat voor een token.
  - Op een gespeelde wedstrijd kunnen al twee Daans staan (DaanChat in de nabeschouwing plus `_DaanAnnounces` bij de MOTM-uitslag als de nabeschouwing geen winnaar heeft). Dat was al zo.
  - De heldkaart is nu een `AppCard` met `onTap`. Of het indrukken van de deelknop in de nabeschouwing de kaart mee laat schuiven, moet op een toestel bekeken worden.
  - "Nog niemand aangemeld" bij carpool en de stille teksten van de stemming blijven gewone regels (hooguit één Daan per scherm).
- Placeholder choices:
  - Afgelast:
    - Daan 80 met de bestaande zin;
    - roze `AFGELAST`-label naast het type;
    - de klok in de kop zegt "AFGELAST" (zwart met groen).
  - Lege lijst: Daan 80 met "Er staat nog niemand in de lijst."
  - Teksten:
    - Datum en tijden in cond hoofdletters (detail 14, heldregel 13) met NBSP;
    - bond-labels cond 12.
  - RSVP: pil, Figtree 15/700, soortkleur gekozen.
  - MOTM: zon-gele stem, namen 12 w800/w600.
  - Carpool: zon-gele keuze met settings-rondje, plekken-knoppen in inkt.
  - Diensten:
    - jouw icoon zon-geel en overige niet-glyph-iconen perzik;
    - "Jij" zon-geel en recht;
    - "afgemeld" `#8F1010` 700;
    - sheetvinkje veldgroen 22;
    - lege sheet Daan 64.
  - Inleg: afvinkrondje veldgroen; afgelast en terugbetalen in inkt 700.
  - Teamnamen op het veld groeien tot 1,6× mee (anders breken ze midden in een woord).
- Runtime-unverified: niet in de simulator bekeken. Wel gezien via tijdelijke renders met echte fonts (weer weggehaald):
  - 390 licht: komend, gespeeld (beker, 1–2 n.v., MOTM open), afgelast, lege lijst en carpool-sheet;
  - 390 donker;
  - a11y-schermafbeeldingen SE en promax bij 1× en AX5.

  Niet live:
  - het indrukken van de keuzestickers en de heldkaart;
  - de lopende klok tijdens live;
  - haptiek;
  - VoiceOver van de hoofdletterregels;
  - de trainer-dienstensheet op een toestel;
  - Android-ripple op jouw rij.

Wave 5 ✓ (3 slices): Wedstrijddetail (23), /onboarding + /seasons (24), Opruimen + tabbalk vastgepind (25) — poort groen: analyze, format, 2374 tests.

## Slice 26: Team, spelerpagina en afwezigheid als stickers (wave 6, w6s1)
- Shipped (light only; every change sits behind `dark`, dark renders the old tree):
  - **Roster `/team`** (`roster_view`, `roster_tiles`, `roster_ui`):
    - Side margin 18 (dark 12).
    - `RosterSectionCard` gets `lifted` (default false) and `stickerRows`. In light it is a `SectionLabel` (cond, ink) above an `AppCard`; in dark it stays `SectionCard`.
    - Player sections are tappable, so they get shadow 4. The coaches card only informs, so it is flat. Rows are separated by `StickerDivider`.
    - Rows: 14/10 padding, name Figtree 700 15, position 13 `muted`, ink chevron 14, avatar with an ink ring of 1.5. Name and labels sit in a `Wrap`, so large text does not overflow.
    - **Your row:** a sun-yellow sticker with radius 12, shadow 2 and margin 2/6 (key `roster-player-mine`), with no dashed line above it and a white tilted `YouTag` "jij" inside.
      - Your player id comes from `profileControllerProvider(teamId).value?.player?.id`, the same way the Ranking does it.
      - It is only watched in light. Without a profile nobody is yellow.
    - Guest/captain badge (`RosterBadge.amber`): peach in light, sun in dark.
    - Agreements link: cream tile 40 with an ink border, title 700 16, ink chevron.
    - The loading skeleton is flat. Empty and error states are already Daan through `EmptyState`.
  - **Player page** (`player_detail_screen`, `player_header_card`, `player_sections`, `player_stats_section`):
    - Margin 18 and gap 14 (dark 12/12).
    - Every card is flat: header, manage, vacations, fixed days, achievements, duties, results, stat rows, attendance and injury.
    - Header:
      - Name in Archivo Black 22.
      - Shirt number in a white circle with an ink border and a `FittedBox`.
      - Avatar with an ink ring.
      - "Jij" is the tilted `YouTag`, the one tilted thing on the screen.
    - Results are 4 tiles with an ink border (keys `stat-<x>-tile`): matches and draws white, wins grass, losses roze. The number is Archivo Black 22 in a `FittedBox`, the label cond 11 in a `FittedBox`.
    - Stat rows:
      - Values in Archivo Black 16.
      - Card chips grass/sun/`badge` (coral) with an ink border (key `stat-card-<x>`).
      - New card key `player-stat-rows`.
    - Attendance rings: the number shrinks inside the ring and the label shrinks. In light the two rings are `Expanded` columns.
    - Fixed days: a local `_DayTag`, roze for an absent day and white otherwise, no shadow. Dark keeps `StickerChoicePill`.
    - Section glyphs in light: clipboard (Beheer) and agenda (Vaste dagen niet).
    - Injury card:
      - Flat, with `tint: chosenAbsent` while injured.
      - `Glyph.injury` 26 (key `player-injury-glyph`).
      - Title 700 16 in ink.
      - Uses `StickerSwitch` directly.
  - **Absences:**
    - `AbsencesScaffold`:
      - Margin 18 (dark 12) through the new `absencesSide`/`absencesGap`.
      - In light the intro becomes a `DaanBubble` (key `absences-intro`). Dark keeps the grey text.
    - `AbsencesSkeleton`: a flat card in light.
    - `/standing-absences`:
      - Flat card (key `standing-card`).
      - `ListTile` stays, so the existing test still reads `subtitle`. It gets `tileColor: chosenAbsent` when on, title 700 16 and `StickerSwitch`.
    - `/vacations` (Profile style):
      - One flat card `vacations-list` with dashed lines.
      - Each row: `_VacationLine` with the vacation glyph 26, range 700 15, note 13, and delete as a `StickerIconButton` 44 (`tapKey vacation-remove-<id>`, `haptic: false`).
      - Add is a 52-high `PrimaryButton` (key unchanged).
      - Feature off shows a `SettingsNotice` panel.
      - Daan:
        - The intro only shows above a filled list.
        - With an empty list, the `EmptyState` Daan says "Geen vakanties gepland." with the intro as its description.
        - Loading and error states show no intro.
    - Vacation sheet:
      - Key `vacation-form`.
      - Labels via `SettingsFieldLabel` (cond 12, ink).
      - Date fields: cream `Material` with an ink border, radius 14, min height 48, agenda glyph 22, key `vacation-date-face`.
      - Errors:
        - Field errors and the dates error use `SettingsHint(error: true)`.
        - The note's `errorStyle` is `boardErrorStyle`.
        - A form-level error is `SettingsDaan(inSheet: true)` at the top (key `vacation-form-error`, unchanged).
      - One `StickerDivider` between the dates and the note.
      - Save: `ConstrainedBox` 52 around `PrimaryButton` (`vacation-save`).
      - Cancel: a white `SecondaryButton` 10 below Save (new key `vacation-cancel`). Dark keeps the `TextButton`.
  - **Tests:**
    - New `test/features/team/board_test_helpers.dart`: fonts, colour sweep (forbidden list without `red700`, which is also `dangerText`), `cardShadow`, `expectLift`, `expectInkBorder`.
    - New `team_board_test.dart` (13), `players/player_board_test.dart` (18) and `absences/absences_board_test.dart` (20). Together they cover:
      - margins;
      - flat vs shadow;
      - colour sweep while scrolling;
      - Daan once;
      - own row;
      - sheet labels, fields and errors;
      - HIG at 390×844;
      - SE 320×568 at 2× and 3.12×;
      - the dark form.
    - Existing in-scope tests unchanged and green. None had to change.
- Key decisions:
  - **Own row on `/team`:**
    - The roster API has no "self" marker, so the id comes from your profile, as on the Ranking.
    - `GET /teams/3/profile` is now requested from `/team` in light. Agenda's `MilestoneWatcher` usually loads it already.
    - An unregistered route in tests gives a 404, which means "nobody yellow".
  - **Results tiles:** win grass, draw white, loss roze, the same as the poule form dots. The slice file hinted at grass/sun/peach, but sun means "jij" and the house rule is loss = roze.
  - **Red card chip in light:** `AssistjeDesign.badge` (coral) instead of `StatusColors.red500`.
  - **Standing-absence switch:** `StickerSwitch` has no colour parameter, so "on" keeps the club colour on the switch. The roze lives on the row.
- Notes / leftovers:
  - The Done-when grep is clean: the remaining `StatusColors`/`red600`/`0x26EF4444`/`t.line` hits in scope are all in dark branches (dark `_ResultsCard`, dark `PlayerInjuryCard`, dark `_DayRow`, dark `_DateField`, the dark-only `_VacationTile`, the ring edge `design.dark ? t.line`). The remaining `letterSpacing` + uppercase hits are all `DesignType.cond`.
  - `RosterBadge.amber` keeps its name (only used in scope); the doc says peach/sun.
  - The player name in Archivo Black 22 breaks per word at AX5 on SE ("Sam de / Vries"), with no overflow.
  - Profile's own vacation sheet still uses `StatusColors.red600` for its errors. That is out of scope (profile).
  - The first sequential a11y loop failed at loading (0 s), probably from a sibling's half-finished edits; each command re-run on its own was green.
- Placeholder choices:
  - Guest/captain label in peach (amber became peach, as with the warnings).
  - Own row has a white `YouTag` "jij".
  - Agreements tile is cream 40 with radius 12.
  - Shirt number is a white circle with Archivo Black 11.
  - Section glyphs: clipboard (Beheer), agenda (Vaste dagen).
  - Results: matches/draw white, win grass, loss roze.
  - Card chips are grass/sun/coral, 12×16 with an ink border.
  - Stat values in Archivo Black 16.
  - Day tags are 32 high with text 700 14.
  - Achievement pill is cream with an ink border and label 700.
  - Injured card is roze, with title 700 16 and body `inkSoft` when injured.
  - Standing row: "Afwezig" 600 `inkSoft` on roze.
  - Vacation rows: glyph 26 and delete as a sticker icon button.
  - Empty `/vacations`: Daan says the empty title with the intro below it.
  - Feature-off notice is `SettingsNotice` (title = "staat uit", text = body).
  - Sheet: Cancel is a full-width white sticker button; one dashed line between dates and note.
- Runtime-unverified: not in the simulator. Seen via audit shots and temporary renders with real fonts:
  - `/team` with own row, guest and injured;
  - `/players/14` as teammate, and as trainer with the injury on;
  - `/standing-absences`;
  - `/vacations` with the sheet (promax-1x, se-ax5).

  Not seen live: press feedback on the stickers, the date picker, keyboard, VoiceOver, Android, dark (widget tests only) and the mowing stripes behind the roster (the audit shows flat cream).

## Slice 27: Spelersbeheer en teamlink als stickers

### Shipped (per file)
- `lib/features/player_management/presentation/widgets/pm_ui.dart`
  - New helpers:
    - `inviteStatusFill` (white / sun / grass)
    - `pmSide` / `pmGap`, which are `settingsSide` / `settingsGap` (18 / 14 in light)
    - `pmPart`: a StickerDivider in light, a SizedBox in dark
    - `pmErrorStyle` (`SettingsHint.boardErrorStyle`)
    - `pmFormError`: in light, Daan in the sheet above the form; in dark, the old red line. The key stays the same.
    - `pmFieldHint`: dangerText 600 in light
  - In light, `PmToggleRow`, `PmNotice` and `PmFieldLabel` route to `SettingsToggleRow`, `SettingsNotice` and `SettingsFieldLabel`.
- `.../widgets/person_tiles.dart`
  - Invite dot `pm-invite-dot`: 13px in the sort colour with an ink border, instead of AppAvatar's dot.
  - Your own row (`PmSelfRow`, key `pm-self-row`): a sun sticker with radius 12, shadow 2 and margin 2/6, plus a white `YouTag`. It also works for a player profile (new param `isSelf`).
  - Buttons are `StickerIconButton` at 44, with the trash in dangerText.
  - Captain badge in peach.
  - Name is 700 15. Name plus badge is a `Wrap`, so on an SE with large text the badge moves underneath.
  - Detail uses `boardDetailStyle`.
- `.../player_management_view.dart`
  - Spacing 18 from the edge, 14 between blocks.
  - Player sections stay lifted (tappable rows). The trainer and spectator sections are flat when they contain only their own buttons.
  - No StickerDivider next to the yellow row.
  - The teamlink card is a tappable AppCard with shadow 4. Its disc `pm-teamlink-disc` is grass when active and pink when not.
- `.../widgets/player_manage_sheet.dart`
  - Name `pm-manage-name` in Archivo Black 22.
  - `pmPart` between header, buttons and toggles.
  - Captain and trainer sit in a flat card `pm-manage-roles` using `SettingsToggleRow`.
  - "Mag ook" is a `SettingsSection` (`pm-manage-abilities`) with a flat card.
  - The invite form is crème with an ink border.
  - The no-account explanation is a notice panel.
- `.../widgets/add_person_sheet.dart`
  - Form error comes from Daan (`pm-add-error`) at the top.
  - Labels are cond 12, with dividers.
  - Guest / invite / consent are `StickerCheckTile`s.
  - Consent error is in dangerText.
  - The submit button is a `SettingsSaveButton`, 52 high.
  - The teamlink hint is a tappable sticker card with a grass disc.
- `.../widgets/csv_import_form.dart`
  - Light routes to `_boardForm` / `_boardSummary`.
  - Pick, cancel and help are `SecondaryButton`s.
  - The checkboxes are `StickerCheckTile`s.
  - Help is a crème panel.
  - Import and done are `SettingsSaveButton`s.
  - A form error comes from Daan (`pm-csv-error`).
  - Row errors sit in a crème panel.
- `.../widgets/player_edit_sheet.dart`
  - Light uses `_board` (`pm-edit-form`): Daan error, cond labels, dividers.
  - Strength stars are sun with an ink outline.
  - Birthdate is a crème field with an ink border, 48 high, with a clear button.
  - Guest is a `StickerCheckTile`.
  - Save is 52.
- `lib/features/teamlink/presentation/teamlink_screen.dart`
  - Daan (`tl-daan`) carries the intro text, or the revoked / expired text. He is the only Daan.
  - The link card is flat:
    - URL box `tl-url-box`, crème with an ink border.
    - `tl-share` is a PrimaryButton, 52 high.
    - Copy and QR are side by side, stacked when text is scaled above 1.3.
    - Rotate and revoke are sm full-width Secondary and Danger buttons.
  - Inactive state: `tl-state-disc`, pink when revoked and peach when expired, and `tl-create` as a 52-high PrimaryButton.
  - "Binnengekomen" is a `SettingsSection` with dividers.
- `.../widgets/teamlink_qr_sheet.dart`
  - In light, the QR face `tl-qr-face` is white with an ink border, radius 18 and no shadow.
  - The sheet is now `scrollable: true` (see key decisions).
  - `QrImageView(key: tl-qr, …)` and the signature are unchanged.
- New: `test/features/player_management/pm_board_test.dart` (23 tests) and `test/features/player_management/teamlink_board_test.dart` (16 tests). Both use real fonts. They cover:
  - margins 18/14
  - flat vs shadow (4/3/2)
  - a colour sweep (StatusColors, t.line/lineSoft)
  - invite dot colours
  - cond labels
  - Daan for a form error in add / edit / CSV, as the only Daan, above the first label
  - field errors in dangerText 600
  - save buttons at 52
  - QR on white with `tl-qr` in light and dark
  - the dark form (12 from the edge, SectionCard, IconButton / TextButton, CheckboxListTile, red line, no Daan)
  - SE 320×568 at 2.0 and 3.12 for the screen, add (player + CSV incl. help), manage, edit, teamlink (active + expired) and the QR sheet
  - HIG (iOSTapTarget, labeledTapTarget, textContrast) at 390×844 on the screen and sheets

### Key decisions
- **Lifted vs flat:**
  - A card whose rows open something is lifted: players, guests, the teamlink card.
  - A card with only its own buttons is flat: trainers without a player profile, spectators, the roles / "Mag ook" cards in the manage sheet, the link card and "binnengekomen" on `/teamlink`.
- **Self row:** a sun sticker with a white YouTag. This is the only tilted element on the screen, and there are no dividers around it.
- **`/teamlink`:** Daan replaces the intro / state text in the card (in dark, the text stays in the card).
- **Errors:** form errors come from Daan at the top of the sheet; field errors are small dangerText 600.
- **`PmToggleRow`** maps to `SettingsToggleRow` in a flat card.
- **QR sheet `scrollable: true`, also in dark.** On an SE with large text the explanation under the QR overflowed by 41px, in dark too (pre-existing). When everything fits, the sheet looks exactly the same; it only scrolls when it overflows. This is the one deliberate change to the dark tree (Flexible + SingleChildScrollView around the content). The orchestrator may limit it to light if needed.
- Existing tests unchanged, no arb keys added, `pm_fixtures.dart` unchanged.

### Notes / leftovers
- `StickerCheckTile`'s empty box still has a `t.line` border in light (core, not in scope). The colour sweep skips the StickerCheckTile subtree.
- `StatusColors.red700` has the same value as `AssistjeDesign.dangerText`. The sweep therefore allows red700 (trash icon, field errors, revoke).
- The players header with the count comes from `SectionCard` (core). Its style is not checked here.
- The audit screenshot "players+toevoegen" in hig_audit does not show an open sheet (pre-existing in the audit harness). The board test covers the add sheet via `shell-actions`.
- The strength stars have no sticker shadow. The monospace URL renders as boxes in tests because the font is not in FontManifest; on a real device it renders fine.
- All `StatusColors.red600` / `t.line` hits in scope sit in dark branches: `_personFields`, `_playerFields`, `_form`/`_PickButton`, the dark `build` of the edit sheet, and the dark branch of `pmFormError`/`pmFieldHint`. There are no letterSpacing hits.

### Placeholder choices
- invite dot: grass (accepted), sun (pending), white (none)
- captain badge in peach
- teamlink card disc: grass (active) / pink (revoked / expired)
- inactive teamlink disc: pink with a prohibit icon (revoked) / peach with a clock (expired)
- stars: sun with an ink outline; empty is ink at 45%
- the teamlink hint in the add sheet as a tappable sticker card with a grass disc
- rotate / revoke as sm full-width Secondary / Danger buttons
- copy and QR stacked when text is scaled above 1.3
- CSV pick as a white SecondaryButton instead of the dashed box
- name in the manage sheet and the CSV summary title in Archivo Black 22

### Runtime-unverified
- No simulator run. Only test renders and the audit screenshots have been seen.
- Not exercised live:
  - press states of the stickers
  - the share popover
  - the keyboard over the sheets
  - the QR sheet scrolling on a real SE
  - the date picker
  - dark in the app

## Slice 28: Aanwezigheid en trainingsteams als stickers (11 december 2026)

### Shipped (per file)

**Attendance**
- `lib/features/attendance/presentation/attendance_view.dart`
  - Margins: 18 in light, 12 in dark; 14 between blocks.
  - `EventResponsesCard(lifted: dark, kindColors: true)`, so the card is flat in the sort colours.
  - Locked or cancelled: a `DaanBubble` (`attendance-locked`). Empty and editable: a `DaanBubble` (`attendance-empty`). There is never more than one Daan on the screen.
  - The list is one flat `AppCard` (`attendance-list`) with `StickerDivider`s between rows. Your own row (`meProvider` user id == `row.userId`) is a sun sticker and has no dotted line next to it.
  - The dark locked card now uses `dangerTextDark` directly. It is the same value as before.
- `widgets/attendance_row_tile.dart`
  - New param `own` (light only).
  - Badges become `EventStickerTag`s: guest sun, staff lilac, vacation ice with an island icon, standing absence white with a calendar-X icon.
  - Remove is a `StickerIconButton` (44).
  - Light rows have padding and no card of their own. Dark keeps its `AppCard` per row.
- `widgets/guest_sheet.dart`
  - Light uses a separate `_board`:
    - a form error shows as `SettingsDaan` at the top;
    - headings use `boardTitleStyle`;
    - options are `EventChoiceSticker`s with avatar and plus icon;
    - a `StickerDivider` separates existing and new guests;
    - `SettingsFieldLabel`s;
    - field errors use `SettingsHint.boardErrorStyle`;
    - a position error shows as `SettingsHint(error: true)`;
    - the button is `SettingsSaveButton` (52).
  - Dark is unchanged.
- `widgets/attendance_status_sheet.dart`
  - Light hint is `SettingsDaan`.
  - Options are `EventChoiceSticker`s (selected = `eventStickerTint`).
  - In light the sheet is `scrollable`, so it fits on SE at 2×.

**Training teams**
- `lib/features/training_teams/presentation/widgets/training_teams_ui.dart`
  - `SideStyle.sticker`, with the palette ice, peach, grass, lilac, roze (`chosenAbsent`), sun. Amber is inlined, so there are no `StatusColors` references.
  - `dotOn`/`textOn`/`softOn` are light-aware.
  - New helpers: `trainingSide`/`trainingGap` (18/14), `trainingSmallHeading` (cond 12), `TrainingSticker` (`EventChoiceSticker` + `Semantics`, min 44) and `TrainingSheetHint` (Daan in light).
  - `TrainingCard` is flat with an uppercase `boardTitleStyle` title.
  - `SoftButton` and `StepButton` are stickers in light.
- `widgets/training_teams_cards.dart`
  - Draw prompt in light: Daan (`training-draw-daan`) plus buttons, no card.
  - Teams are flat cards in their own sticker colour.
  - Players are white stickers with shadow 2 (sun when picked).
  - A team header is plain cond text, and becomes a sticker only when someone is picked.
  - The board grid has 10 gaps and no sunken grey.
  - Clear is a `SoftButton`.
  - Result card:
    - the "saved" tag is `EventStickerTag` in `chosenPresent`;
    - the score dot is `EventStickerDot`;
    - the score is in Archivo Black via `_Figure` (FittedBox).
  - Scoring card: include chips are stickers, exclude is a `StickerIconButton`, points are in cond.
- `widgets/training_teams_sheets.dart`
  - Setup in light (`_boardSetup`):
    - `SettingsFieldLabel`s;
    - count buttons are stickers (sun when selected);
    - one `StickerDivider`;
    - basis tiles are stickers, and the selected one gets a `_GrassCheck`;
    - the button is `SettingsSaveButton`.
  - Strength sheet: Daan at the top, `StickerDivider`s between players, number buttons are stickers (sun when selected).
- `training_teams_view.dart`: uses `trainingSide`/`trainingGap`.

**Tests**
- New: `test/features/attendance/attendance_board_test.dart`. It covers:
  - margins and flat versus shadow;
  - responses card flat in sort colours;
  - the own row;
  - badges and remove;
  - a colour sweep (no Tailwind, no `dangerText`, no `t.line`/`lineSoft`);
  - the cancelled Daan, the empty Daan, and empty plus locked as a single Daan;
  - the guest sheet and its errors, and the status sheet;
  - HIG at 390×844;
  - SE 320×568 at 2× and 3.12×, for the screen and the guest and status sheets;
  - dark: the old form, and the sheets.
- New: `test/features/training_teams/training_teams_board_test.dart`. It covers:
  - margins and flat cards with cond titles;
  - team colours, player chips and the header becoming a sticker;
  - won, step, value and saved on the result card;
  - all actions as stickers, and exclude 44;
  - a colour sweep;
  - the draw prompt with Daan;
  - the setup sheet (labels, divider, counts, grass check, 52) and the strength sheet (Daan, dividers, sun, 44);
  - HIG on the screen, both sheets and the undrawn state;
  - SE at 2× and 3.12× for the screen, both sheets and the undrawn state;
  - dark: the old form, the prompt card with the shuffle glyph, and the old sheets.

### Key decisions
- Attendance is one flat list card rather than a card per row. Your own row is found through `meProvider` user id == `row.userId`, and it carries no "Jij" label.
- The responses card gets `lifted: dark`, so dark keeps the old `SectionCard`.
- Daan appears once per screen or sheet:
  - attendance: locked/cancelled or empty (locked wins);
  - teams: only the undrawn prompt;
  - sheets: the status hint, the strength hint and the guest form error.
  - The setup sheet has no Daan.
- A team header becomes a tappable sticker only when a player is picked. Otherwise it would look like a player chip.
- `TrainingSticker` has no alignment, so chips stay as narrow as their name in a `Wrap`.

### Adjusted in-scope tests
- `test/features/training_teams/training_teams_next_test.dart`: the draw prompt now expects Daan and no 40px shuffle glyph.
- `test/features/training_teams/training_teams_screen_test.dart`: the count-4 check uses `GestureDetector` instead of `InkWell`.
- The diffs in `attendance_next_test.dart`, `attendance_screen_test.dart` and the attendance data models are from 10 December, an earlier slice. I did not touch them.

### Grep proof
On `lib/features/attendance/presentation` and `lib/features/training_teams/presentation`, every remaining hit for `StatusColors.`, `red600`, `dangerText`, `t.line`, `t.lineSoft` and `letterSpacing` is either dark-only or a cond label:
- `dangerTextDark` sits in the dark locked card.
- `StatusColors.red600` and the cond letterSpacing heading sit in the dark guest sheet (after `if (!dark) return _board`).
- `emerald400` (saved), `emerald600` (basis check) and `t.line` (bench dot) are dark only.
- `trainingSmallHeading` uses cond letterSpacing 0.08em, the same convention as the cond labels in `settings_ui`.

### Notes and leftovers
- **Open DoD gap, out of scope.** At SE 320 with 2× text, the "Aanwezig" legend line plus the guest chip in `EventResponsesCard` overflows by 1.8 px at margin 18.
  - The event detail screen passes the same card the same arguments at the same margin.
  - Fix: let `_Legend` break, in `lib/features/event/presentation/widgets/event_responses_card.dart`.
  - Then remove `skip: true` from the test 'SE (320×568), 2× tekst, met een aanwezige gast' in `attendance_board_test.dart`.
  - The other SE tests use a fixture without a present guest.
- `attendance_status_sheet.dart` is dead code: `showAttendanceStatusSheet` has had no callers since slice 1. It is a removal candidate.
- When active, the light team header is 36 tall, below 44. The HIG audit passes.
- In light, the `AppSelectField` error for position shows as a `SettingsHint` under the field.
- Names truncate heavily in the scoring rows on SE at 2×. This was already the case in dark.

### Placeholder choices
- Team colours: ice / peach / grass / lilac / roze / sun, mapped from the web hues blue / orange / emerald / violet / rose / amber.
- Sun is used for the picked player, the selected team count and the selected strength.
- Basis: the selected tile gets a grass circle with a check, and every tile has a shadow.
- The "vastgelegd" tag is in `chosenPresent`.
- Guest badges are sun, staff lilac, vacation ice and standing absence white.
- In the status sheet, the selected option uses `eventStickerTint`.
- The own row shows the name, with no "Jij" label.

### Runtime-unverified
- I did not run the simulator. The visuals were checked only on test screenshots (HIG_SHOTS promax/SE at 1×/ax5) and in widget tests.

Wave 6 ✓ (3 slices): Team, spelerpagina en afwezigheid (26) · Spelersbeheer en teamlink (27) · Aanwezigheid en trainingsteams (28) — poort groen: analyze 0, 2497 geslaagd / 35 overgeslagen / 0 gefaald, format 0.

## Slice 29: Verslag en rad als stickers (11 december 2026, golf 7 w7s1 via `/implement`)
- Shipped:
  - **Verslag** (`lib/features/report/presentation/**`): marges via `reportSide`/`reportGap` (18/14 licht, 16/12 donker);
    geen `t.sunken` meer op de Scaffold. Scorekaart plat met inkrand, de score als enige scheve tegel (−2°, Archivo
    Black, `FittedBox`; gras/wit/roze naar uitslag); setstanden als eigen `_SetTag` (inkrand, Archivo Black 13; de
    `EventStickerTag` haalde 3,3:1). Vlaggerskaart plat met `StickerDivider`s. Statistiekenblad schaduw 4 (rijen
    tikbaar), kop + Importeren staan **boven** de kaart (`report-stats-head`). Zonder opstelling een crème paneel.
    Daan hooguit één keer (`report-stats-hint` / `-empty` / `report-timeline-note`). Sheets (score, spelerstats,
    scout-import, vlagger): `SettingsFieldLabel`, `SettingsSaveButton` 52, formulierfout via Daan
    (`ReportFormError` licht = `SettingsDaan(inSheet: true)`), veldfout `boardErrorStyle`, keuzes als
    `ReportChoiceSticker` (onze ploeg zon, onbekende scoutregel perzik). Nieuwe helpers in `report_ui.dart`:
    `reportSide`, `reportGap`, `reportFieldErrorStyle`, `reportPanel`, `reportStacked`, `ReportChoiceSticker`.
  - **Rad** (`lib/features/wheel/presentation/wheel_screen.dart`): lichte `_WinnerCard._board`: zon, inkrand, geen
    schaduw, −2° (`wheel-winner-tilt`), label/badge als `EventStickerTag` (nieuwe keys `wheel-winner-label`,
    `wheel-winner-badge`), naam Archivo Black 30, koppelen in clubkleur, "Foutje?" wit. De rest van het lichte rad
    (marges, platte kaarten, spin 52, Daan bij te weinig deelnemers, stickerpalet in de painter) stond er al.
  - Tests: nieuw `test/features/report/report_board_test.dart` (29) en `test/features/wheel/wheel_board_test.dart`
    (15). `report_screen_test.dart`: `'Kills'` → `'KILLS'` (`SettingsFieldLabel` zet hoofdletters).
- Key decisions:
  - De kop van het statistiekenblad staat boven de kaart, zodat het midden van `report-stats-card` op een spelersrij
    valt (de a11y-case tikt daar; anders ging de sheet niet open). De boardtest pint dat vast.
  - Winnaarskaart rad zonder schaduw (regel 2: niet tikbaar).
  - Contrast na een draai niet via `textContrastGuideline` (meetfout door de kanteling, reden staat in de test).
- Grep-bewijs (`StatusColors.`, `red600`, `t.line`, `letterSpacing`; 15 treffers in beide mappen): alleen donker
  (`report_ui` `red600`, `scout_import_sheet` `amber400`, wheel `red600`/`lineSoft`/`line`/`WheelCardTitle`),
  cond-labels (`ReportLabel`, vlaggerlabel rad, `wheel_ui`) of de eigen canvastekst van `wheel_painter.dart`
  (`TextPainter`, letterSpacing 0.15).
- Notes / leftovers:
  - `test/a11y/hig_audit_test.dart` heeft geen case voor het verslagscherm zelf (alleen de sheets via
    `hig_sheets_a_test`). Kandidaat voor de afrondende golf.
  - Bij de start stond het meeste `lib/`-werk al in de working tree (afgebroken eerdere run van golf 7, ± 12:40);
    nagelopen en aangevuld. Ook savings/agreements/feedback/messages zijn toen al aangeraakt.
  - Het lege `StickerCheckTile`-vakje (`t.line`) blijft het bekende core-restpunt; de rad-veger slaat het over.
  - Donkere tak van het statistiekenblad gebruikt nu `StickerDivider`, die in donker precies de oude `Divider` tekent.
- Placeholder choices: scoretegel/setstanden gras/wit/roze; gekozen scoutploeg zon, onbekende regel perzik; panelen
  crème met inkrand; winnaarslabel wit, staf lila, gast wit; winnaarskaart zonder schaduw (één regel terug als de
  winnaar meer moet knallen).
- Verify (zelf gedraaid na de join): analyze schoon; format 0 gewijzigd; report + wheel + sport_parity + router +
  presenter_moments 149 groen; `hig_sheets_a_test` `_events_412_report` 16 groen; `hig_audit_test` `_wheel` 4 groen.
  Volledige suite niet gedraaid.
- Runtime-unverified: niet in de simulator; alleen widgettests en test-screenshots.

## Slice 30: Spaarpot en Wrapped als stickers (11 december 2026, golf 7 w7s2 via `/implement`)
- Shipped:
  - **Spaarpot** (`lib/features/savings/presentation/**`): marges via `savingsSide`/`savingsGap` (18/14 licht,
    wrappers om `settingsSide`/`settingsGap`). Nieuwe helpers in `savings_ui.dart`: `SavingsBoardBar` (kop 60 met
    `StickerIconButton` terug, titel Archivo Black 22), `SavingsFormError` (licht Daan), `SavingsStaffBadge`
    (`SettingsTag`), `SavingsPill`, `savingsCaptionStyle`, `SavingsProgressBar`.
    - Overzicht: pot = tikbare witte sticker (schaduw 4), bedrag Archivo Black in `FittedBox`.
    - Potdetail: kop met bewerk/archiveer als `StickerIconButton`; activiteitkaart tikbaar; afgelast roze plat met
      `finesOwedInk`; spaarpas (`_BoardBankCard`) wit plat met inkrand, bedrag in `FittedBox`, percentage als enige
      scheve tegel (gras, −2°, `savings-ring-tile`); afrekenkaart plat met perzik bon-tegel, samenvatting in
      `finesOwedInk`/`finesGainInk`; herinnerknop 52.
    - Raster (`_SavingsGridState._board`): plat, inkrand, `StickerDivider`s, rijhoogte groeit met de tekst (≥44),
      huidige maand als zon-pilletje, vakjes (`_StickerCell`) betaald gras / open wit / voorbij-en-open roze,
      tikbaar schaduw 2, tikvlak ≥44. Roze = `ym < currentYm` op tekst (YYYY-MM), ook als de huidige maand buiten
      de periodes valt. Eenmalige lijst plat met stippellijn.
    - Formulier: Daan bovenin (`savings-form-scope-info`, of de 422-melding `savings-form-message`), kaarten plat,
      `SettingsFieldLabel`, schakelaars als `SettingsToggleRow`, maandkiezer crème met inkrand, `SettingsSaveButton`.
      Nieuwe key `savingsFormCustomInfo` ("Tik hieronder aan wie er meedoet.").
    - Afreken-sheet: tekort roze paneel met `finesOwedInk`, overschot `chosenPresent` met `finesGainInk`
      (`savings-settle-diff-panel`), `SettingsSaveButton`.
  - **Wrapped**: agendakaart licht = sticker (zon seizoen / ijs winterstop, inkrand 1,5, schaduw 4, emoji wit niet
    scheef); geopend een witte `AppCard` met schaduw. Scherm: sluitknop `StickerIconButton` in een `Tooltip` (houdt
    `find.byTooltip('Sluiten')`), laadscherm op `StripedBackground`.
  - Tests: nieuw `test/features/savings/savings_board_test.dart` (12) en `test/features/wrapped/wrapped_board_test.dart`
    (4). `savings_screen_test.dart`: `'staf'` → `'STAF'`.
- Key decisions:
  - Spaarpas en raster informeren (plat), vakjes en kopknoppen zijn tikbaar (schaduw). Eén scheef ding: het percentage.
  - Geen zon-gele "eigen rij" in het raster: een deelnemer heeft geen me-vlag. Toevoegen vraagt een API-veld.
  - De boardtest telt als "scheef" alleen 2–3°-draaiingen; de 45° van de onzichtbare FAB-overgang van de Scaffold telt
    niet mee.
- Grep-bewijs (`StatusColors.`, `red600`, `t.line`, `t.lineSoft`, `letterSpacing`; 20 treffers in beide mappen):
  alleen donker (`savings_ui` 151/347, `savings_pot_screen` 366/698/915/1385 na de lichte vroege return,
  `savings_grid` 72/610/784/875, `savings_form_screen` 362/623/679 en `_InfoBox` 982/987) of cond-labels
  (`savings_ui` 311/324, `_RingTile` 1198). Wrapped: geen treffers.
- Notes / leftovers:
  - Het formulier toont nog de beige rand van een ongekozen `StickerChoicePill` (core-restpunt, al op de lijst); de
    boardtest laat precies die uitzondering toe (`_expectCleanExceptPills`) en kan strenger zodra core het oplost.
  - Het meeste `lib/`-werk van de afgebroken run (± 12:40) was bruikbaar en is gehouden en aangevuld.
- Placeholder choices: huidige maand als zon-pilletje; percentage gras en −2°; afrekenbon perzik; Daan-tekst bij
  "aangepast"; afgelaste activiteit roze.
- Verify (zelf gedraaid): analyze schoon; format 0 gewijzigd; savings + wrapped + event_detail + match_recap + agenda +
  router 218 groen; `hig_audit_test` `_savings` 12 groen; `hig_sheets_b_test` `_savings` 8 groen. Volledige suite
  niet gedraaid.
- Runtime-unverified: niet in de simulator; alleen widgettests.

## Slice 31: Afspraken, Feedback en Berichten als stickers (11 december 2026, golf 7 w7s3 via `/implement`)
- Shipped:
  - **Het `lib/`-werk stond er al** (afgebroken run, ± 12:40). Nagelopen tegen `wave/3-afspraken-feedback-berichten.md`:
    klopte, analyze schoon, bestaande tests en a11y groen. Niets in `lib/` gewijzigd; deze slice voegt de boardtests toe.
  - **Afspraken** (`lib/features/agreements/presentation/**`): marges via `settingsSide`/`settingsGap` (18/14), geen
    `t.sunken` op de Scaffold. Intro = platte kaart met inkrand, wijzigen via `StickerIconButton`
    (`agreements-intro-edit`). Categorie = `SectionLabel` met tekening boven een kaart met `StickerDivider`s, schaduw 4
    alleen voor de trainer (rijen tikbaar), plat voor een lid. Zonder intro een witte `SecondaryButton`. Intro-sheet:
    Daan bovenin (`intro-form-daan`, nieuwe key `agreementsIntroDaan`), bij een fout zegt Daan de fout in plaats van de
    uitleg. Afspraak-sheet: `SettingsFieldLabel`, categorieën als `AgreementsChoiceChip` (`EventChoiceSticker`, gekozen
    zon en plat, ongekozen wit schaduw 2, ≥44), stippellijn, veldfout `boardErrorStyle`, formulierfout via Daan,
    `SettingsSaveButton` 52, Verwijderen `DangerButton`.
  - **Feedback**: Daan bovenaan (`feedback-intro-daan`, niet bij een laadfout: dan praat de lege staat), Melding maken
    `SettingsSaveButton` 52, "Mijn meldingen" = `SectionLabel` + platte kaart met stippellijnen. Melding: tekening van de
    soort (opgelost `GlyphName.done`), status `SettingsTag` (verstuurd wit, opgepakt ijs, opgelost `chosenPresent`, niet
    nu `chosenAbsent`), afbeelding geladen = sticker (inkrand, schaduw 3), niet beschikbaar = crème paneel; gesprek als
    platte ballonnen (jouw reactie zon, antwoord wit, label cond 11); reageren: fout klein boven het veld (Daan praat
    al), Versturen `PrimaryButton`, Annuleren `SecondaryButton`. Schrijf-sheet: etiketten als `EventChoiceSticker`
    (gekozen zon, blijft schaduw 3: nog eens tikken = uit), twee stippellijnen, uitleg als `SettingsHint` onder het
    veld, afbeelding-voorbeeld crème paneel met `StickerIconButton`, formulierfout via Daan.
  - **Berichten**: kop "Bericht aan het team" als `SectionLabel` (megafoon), Daan met de uitleg, Nieuw bericht 52.
    Automatische berichten: platte kaart, rijen zoals Profiel met `StickerSwitch`, eigen tekst = zon-`SettingsTag`.
    Geschiedenis: schaduw 4 alleen als er een bericht met link in staat; automatische pushes plat met wit labeltje.
    Schrijf-sheet: labels cond, stippellijnen, toeschouwers als `SettingsToggleRow(inset: true)`, Versturen 52,
    formulierfout via Daan; bevestiging = de core-bevestigsheet. Tekst-sheet: placeholders als witte stickers
    (schaduw 2, ≥44), Bewaren 52, terugdraaien `SecondaryButton`.
  - Tests (nieuw): `test/features/agreements/agreements_board_test.dart` (14), `test/features/feedback/feedback_board_test.dart`
    (16), `test/features/messages/messages_board_test.dart` (15): marges 18/14, plat tegenover schaduw, kleurenveger
    (ook met `walkScreen`), Daan hooguit één keer per scherm/sheet, elke sheet (ook de bevestiging), HIG 390×844, SE
    320×568 bij 2× en 3,12× voor scherm en sheets, donker = de oude vorm. De feedbacktest laadt een echte PNG via een
    override van `feedbackImageProvider(url)`.
- Key decisions:
  - Geen scheef ding op deze drie schermen (regel 5 zegt "hooguit één"); de test pint 0 vast.
  - Feedback-etiketten houden ook gekozen hun schaduw (het is een aan/uit-knop), afspraak-categorieën worden gekozen
    plat (één-uit-meer, zoals `SettingsOptionTile`).
  - De lege regel van "Mijn meldingen" blijft tekst: Daan praat al bovenaan, een tweede Daan mag niet.
  - `appSwitch` is ook in donker een `StickerSwitch` (core, donkere vorm); de donkertest toetst daarom niet op het type.
- Grep-bewijs (`StatusColors.`, `red600`, `t.line`, `t.lineSoft`, `letterSpacing`; 20 treffers in de drie mappen),
  allemaal donker of cond:
  - agreements: `agreements_ui` 100 (`AgreementsFormError` donker), `agreement_form_sheet` 244/284/335 (donkere
    `build` na de lichte return), `agreements_screen` 256 (`OutlinedButton` in de donkere tak);
  - feedback: `feedback_ui` 86 (donker), `feedback_compose_sheet` 283/328/341 (donkere `build`), 398/572 (`_KindOption`/
    `_ImagePreview`, alleen donker gebruikt), `feedback_item_tile` 158/163/291/323/681 (donker), **565 = `DesignType.cond`**
    (label in de lichte ballon);
  - messages: `messages_ui` 127/151 (donker), `messages_screen` 629 (`activeTrackColor` in de donkere rij).
  - Daarnaast `t.sunken` alleen in donkere takken (`feedback_compose_sheet` 588, `feedback_item_tile` 289/666).
- Notes / leftovers:
  - De a11y-cases bestonden al en blijven groen; geen fixtures aangepast.
  - `SectionLabel`/`SettingsRow` komen uit core resp. `profile/.../settings_group.dart` (alleen gelezen).
- Placeholder choices: Daan-tekst intro-sheet ("Deze tekst zet ik bovenaan de afspraken. Laat je hem leeg, dan haal ik
  hem weg."); statuskleuren feedback (verstuurd wit, opgepakt ijs, opgelost gras, niet nu roze); jouw reactie zon;
  eigen tekst bij automatische berichten zon; geen scheef ding.
- Verify (zelf gedraaid): analyze op de zes paden schoon; `dart format --set-exit-if-changed` 0 gewijzigd;
  agreements + feedback + messages + `test/core/router` 136 groen (incl. de 45 nieuwe boardtests); `hig_audit_test`
  `_agreements` 4, `_feedback` 4, `_messages` 4 groen; `hig_sheets_a_test` `_agreements` 8 groen; `hig_sheets_b_test`
  `_messages` 8, `_feedback` 4 groen. `dart run tool/l10n.dart` niet nodig (geen nieuwe arb-keys in deze sessie).
  Volledige suite niet gedraaid.
- Runtime-unverified: niet zelf in de simulator bekeken; de lopende `flutter run` is wel hot-reloaded (USR1), zodat
  de gebruiker `/agreements`, `/feedback` en `/messages` kan nalopen.

## Slice 32: de live-restpunten als stickers (13 december 2026, golf 8a via `/implement`)
- Shipped (licht; `lib/features/live/presentation/widgets/**`):
  - **Nieuw `live_board.dart`**: de lichte bouwstenen die de drie bestanden delen: `LivePanel` (crème of `fill`, inkrand, plat),
    `LiveQuietSticker` (kleine handeling: wit, schaduw 2, ≥44, tekst loopt door bij grote tekst; `danger` = rode letters),
    `LiveChoiceChip` (gekozen zon en plat), `LivePickerSticker` (spelerveld, schaduw 3, ≥48), `LiveOptionGroup` (keuzelijst
    als kaart met schaduw 4 en stippellijnen, gekozen rij zon met vink), `liveStacked`.
  - **Penaltybord** (`live_shootout_board.dart`): raak gras / mis roze / nog te nemen wit met zachte inkt, bolletjes 24 met
    inkrand; aantal raak in een plat tegeltje (onze zon, nieuwe keys `live-shootout-score-us|opp`, Archivo Black); per kant een
    crème paneel met Raak (gras) en Mis (roze) even breed en 44 hoog (`LiveButton` zonder `tone`); nemer als
    `LivePickerSticker` + `LiveOptionGroup`; terug/wissen als `LiveQuietSticker`; winnaar gras, verlies roze. Bij grote tekst
    staan de bolletjes onder de naam.
  - **Klok** (`live_clock_controls.dart`): volgend deel in een `LivePanel` met cond-label boven veld + knop; correcties ("Klok
    gelijkzetten", te laat aan, per ongeluk gestart) als `LiveQuietSticker`; te lang doorgelopen rust perzik; afgelopen: losse
    stickers van 44 met wissen als `StickerIconButton`; bekerkeuze onder een stippellijn, knoppen 44.
  - **Sheets** gelijkzetten, speelduur en doorgelopen rust: Daan bovenin (`live-sheet-daan`) zegt de bestaande uitleg, cond-labels,
    `SettingsSaveButton` 52; doorgelopen rust als twee even zware panelen (`live-overrun-panel-break|next`).
  - **Gebeurtenis toevoegen** (`live_add_event_sheet.dart`): cond-labels, stippellijn, keuzes en spelers als stickers, Toevoegen
    52. Daan onder de tabbladen (`live-add-daan`) alleen bij tegengoal en moment; een 422 zegt hij in plaats van de uitleg
    (in donker en bij andere fouten de toast van altijd).
  - Tests: nieuw `test/features/live/live_board_rest_test.dart` (24). `live_screen_test`/`live_cup_test`: het label van het
    minuutveld staat nu in hoofdletters.
- Key decisions:
  - Bij de start stond er voor deze slice nog niets in de working tree (alleen het werk van slice 1 en 6).
  - Nieuw bestand `live_board.dart` naast de drie uit de scope: anders moesten ze elkaars widgets importeren of dubbel bouwen;
    `live_ui.dart` bleef onaangeraakt.
  - Geen Daan op het live-scherm zelf (de lege tijdlijn heeft hem al) en niets extra scheef; de test pint dat vast.
  - Gelijkzetten en speelduur zijn in licht `scrollable` (met Daan erbij passen ze anders niet op een SE met grote tekst);
    donker niet.
  - `LiveButton` met een `tone` negeert `background`/`foreground`; de dode `StatusColors`-argumenten zijn daarom tokens
    geworden. Geen zichtbaar verschil, ook niet in donker.
- Grep-bewijs (`StatusColors.|red600|t.line\b|t.lineSoft|letterSpacing`; 12 treffers in de vier bestanden):
  - `live_shootout_board`: **220 = `DesignType.cond`**; 395/419/432 (donkere `build`), 628/629/643 (`_dark` van de rij), 718
    (`_ShooterButton`, alleen donker gebruikt);
  - `live_clock_controls`: 452 (`_ended`, donker), 654 (`dark ? amber700 : peach`);
  - `live_add_event_sheet`: 610 (`_PickerButton` na de lichte return), 745 (donkere spelerslijst).
  - `live_board.dart`: geen.
- Notes / leftovers:
  - `LiveMinuteField` (`live_ui.dart`, buiten de scope) toont zijn cijfers nog in Figtree 600 in plaats van Archivo Black: pakket (c).
    `confirmLive` (zelfde bestand) is de kale bevestigsheet zonder Daan.
  - Core: in een scrollende sheet knipt de `SingleChildScrollView` de schaduw van volle-breedte stickers rechts af zodra de
    inhoud echt scrolt (te zien op SE). Geldt voor elke sheet: core-golf.
  - "Uit een strafschop" houdt `StickerCheckTile`, met het bekende core-restpunt (lichte rand leeg vakje).
  - Lange knoplabels (`AppButtonBase`, één regel) kappen af bij 3,12× tekst, zoals overal.
- Placeholder choices: Raak gras en Mis roze, ook als de tegenstander scoort (niet de clubkleur); verloren serie roze (was wit);
  aantal van ons zon; te laat doorgelopen rust perzik; beide antwoorden bij doorgelopen rust in de clubkleur; hint "Eigen
  doelpunt?" als witte sticker; geen Daan op de tabbladen Goal en Wissel.
- Verify (zelf gedraaid): analyze op `lib/features/live` en `test/features/live` schoon; `dart format --set-exit-if-changed` 0
  gewijzigd; `test/features/live` 111 groen (24 nieuw), met `sport_parity` en `core/router` erbij 147;
  `route_reachability_test` 54; `hig_sheets_a_test` `_live` 56; `hig_audit_test` `_live` 4. Volledige suite niet gedraaid.
- Runtime-unverified: niet zelf in de simulator bekeken; wel de test-screenshots (Pro Max en SE, 1× en AX5). De lopende
  `flutter run` is hot-reloaded (USR1). Live na te lopen: snel tikken op Raak/Mis, indrukken, toetsenbord in de kloksheets, de
  lopende klok en Android.

## Slice 33: Programma als stickers (13 december 2026, golf 8b via `/implement`)
- Shipped (licht; `lib/features/schedule/presentation/**`):
  - **Scherm** (`schedule_screen.dart`): 18 van de kant (donker 16); laadfout is de lege staat van altijd op die marge. De titel
    blijft in de topbar (`ShellBar`), zoals Afspraken.
  - **Formulier** (`schedule_event_form.dart`): Daan bovenin (`schedule-form-daan`, nieuwe keys `scheduleNewDaan`/`scheduleEditDaan`);
    een formulierfout zegt hij in plaats van de uitleg (`schedule-form-error`). Twee platte kaarten (wanneer en waar; ploegen of
    titel, met opmerking), delen met stippellijnen, "onze ploeg" als crème paneel, schakelaars elk in een platte kaart, "geldt
    voor" in een eigen kaart, Opslaan/Aanmaken 52. Start- en eindtijd onder elkaar bij grote tekst of als het te smal is.
  - **Velden** (`schedule_fields.dart`, publieke signaturen gelijk): label = `SettingsFieldLabel`, veldfout = `SettingsHint`
    (`boardErrorStyle`), kiesveld = witte sticker met schaduw 3 van minstens 50 (wisknop 44, waarde loopt door), segmenten = gekozen zon
    en plat, ongekozen wit schaduw 2 (even breed met de tekening boven het label als alles past, anders doorlopend),
    `ScheduleToggleCard` = `SettingsToggleRow` in een platte kaart met de tekening ervoor.
  - **Import-sheet** (`import_events_sheet.dart`): Daan bovenin zegt de bestaande uitleg van de eerste weg (ophalen, agendalink of
    "achter een inlog"), delen zonder kaders met koppen in Archivo Black 17 en stippellijnen; de voorgestelde weg is de clubknop van
    52, de andere wegen wit; aanvraag loopt = `SettingsNotice`; gekozen bestand en proefimport als crème paneel; Importeer 52.
  - Tests: nieuw `test/features/schedule/schedule_board_test.dart` (25). Aangepast aan de vorm: label "NAAM" in hoofdletters
    (`schedule_screen_test`), het vlak van het kiesveld (`schedule_picker_field_test`), de knop in `SettingsSaveButton`
    (`import_events_sheet_test`).
- Key decisions:
  - Fouten in de import-sheet staan klein bij hun eigen knop of veld, niet bij Daan: er zijn vier losse handelingen en Daan staat
    bij het bestand al uit beeld. "Agendalink mislukt" staat nu onder het veld in plaats van erboven.
  - Bij een formulierfout scrolt het formulier in licht terug naar boven, anders zie je Daan niet (Opslaan staat onderaan). Donker
    niet: daar blijft alles gelijk.
  - Niets scheef; de test pint dat vast voor formulier en sheet.
- Grep-bewijs (`StatusColors.|red600|t.line\b|t.lineSoft|letterSpacing|t.sunken`; 8 treffers), allemaal donker-only (na de lichte return
  of in een widget die alleen de donkere boom gebruikt):
  - `import_events_sheet` 781 (donkere `_fileSection`), 889 (`_Section`, alleen donker);
  - `schedule_event_form` 647/734 (donkere `build`);
  - `schedule_fields` 106, 228, 635 (na de lichte return), 520 (`_SegmentButton`, alleen donker).
- Notes / leftovers:
  - Het leeg vakje van "Eerst alleen tonen" houdt de beige rand (`StickerCheckTile`), en in de scrollende sheet valt de zijschaduw
    rechts weg: beide bekende core-restpunten.
  - De rode rand van een tekstveld met een fout komt uit het thema (`_errorRed` in `app_theme.dart`): zo overal, core.
  - Een 422 op een veld buiten beeld scrolt niet vanzelf naar dat veld (was al zo).
- Placeholder choices: beide Daan-teksten ("Kies wat het wordt en wanneer, dan zet ik het in de agenda." en "Pas aan wat er anders is,
  dan zet ik het goed in de agenda."); agenda-tekening bij "Wekelijks herhalen"; tekening boven het label bij de soort; koppen van 17 in
  de import-sheet; "Programma doorgeven" als witte knop in plaats van een onderstreepte link; twee clubknoppen in de import-sheet (de
  voorgestelde weg en Importeer).
- Verify (zelf gedraaid): analyze op schedule, event en agenda schoon; `dart format --set-exit-if-changed` 0 gewijzigd;
  `test/features/schedule` 82 groen (25 nieuw); agenda + event + `core/router` 206 groen; `hig_audit_test` `_schedule` 4 en
  `hig_sheets_a_test` `programma-import` 4 groen. `dart run tool/l10n.dart` gedraaid. Volledige suite niet gedraaid.
- Runtime-unverified: niet zelf in de simulator bekeken; wel test-screenshots (formulier nieuw/wedstrijd/wijzigen, sheet, AX5). De
  lopende `flutter run` heeft een hot-reload-signaal (USR1) gekregen. Live na te lopen: datum- en tijdkiezer, indrukken van de
  stickers, toetsenbord bij locatie en agendalink, terugscrollen bij een fout en de echte bestandskiezer.

## Slice 34: featureopruiming (13 december 2026, golf 8c via `/implement`)
- Shipped (licht; donker rendert dezelfde boom):
  - **Legenda van de opkomst** (`event_responses_card.dart`, `_Legend`): in licht een `Wrap`, dus bij grote tekst zakken de chipjes (staf,
    gast) onder het label; het label zelf breekt als het alleen al te breed is. Donker houdt de `Row`.
  - **Eén team-merk:** nieuw `event/presentation/widgets/light_team_mark.dart` met `LightTeamMark` (de event-versie) en
    `matchFieldInitials`; de twee privékopieën in `event_match_field.dart` en `live_scoreboard.dart` zijn weg. Keys gelijk.
  - **Tokens** `AssistjeDesign.gainInk` (`#0D5C34`) en `owedInk` (`#8F1010`), gebruikt in `fines_ui` (aliassen `finesGainInk`/
    `finesOwedInk` blijven), `event_sticker`, `event_rsvp_section`, `agenda_b4`, `duties_screen` en `wheel_screen`. Geen kleur veranderd.
  - **Profiel:** veldfouten in licht `dangerText` 600 13 (`SettingsFieldRow`, vakantie-sheet, "speel je mee"); donker `red600` zoals het was.
  - **`LiveMinuteField`:** cijfers in licht Archivo Black 17, donker Figtree 600. Publieke API gelijk.
  - Tests: `attendance_board_test` draait de SE-test (2× en 3,12×) nu mét aanwezige gast, `skip: true` is weg. Nieuw: legenda smal/donker,
    `LightTeamMark` op live, minuutveld licht/donker, profielfouten licht/donker.
- Key decisions:
  - Zichtbaar gevolg op live: ploegnamen groeien nog tot 1,6× mee (was onbegrensd), gelijk aan het wedstrijddetail. Bij gewone
    tekstgrootte is er niets anders.
  - `settings_group.dart` schrijft de foutstijl uit in plaats van `SettingsHint.boardErrorStyle`, om geen kringimport te maken.
  - Klein extra in hetzelfde bestand: het rugnummerveld van "speel je mee" krijgt in licht `errorStyle: boardErrorStyle`, anders stonden er
    twee soorten foutletters in één sheet.
- Notes / leftovers:
  - Smalle minuutvelden (64 bij "2e helft vanaf minuut", 88 elders) groeien niet mee met de tekst: bij 2× past "45" niet in 64 (36 binnen de
    randen, nodig 45). Dat was al zo (Figtree 43). Meegenomen in slice 35.
  - De agenda heeft een eigen, kleiner merk (`_TeamMark`, 46, bord Agenda); bewust niet samengevoegd.
  - `#0A4F57` (kijken) staat nog los in `event_sticker`, `event_rsvp_section` en `agenda_b4`; viel buiten de slice.
  - `attendance_status_sheet.dart` is niet aangeraakt: weggooien is aan de gebruiker.
- Verify (zelf gedraaid): `flutter analyze lib test/features` schoon; `dart format --set-exit-if-changed lib test integration_test` 0 gewijzigd;
  `test/features/{event,attendance,live,profile}` 342 groen en (na een laatste testopschoning) `{profile,agenda,fines,savings,duties,wheel}`
  415 groen; `hig_audit_test` `_events_412` 16 en `hig_sheets_a_test` `_live` 56 groen. Grep op de twee hexkleuren: alleen
  `assistje_design.dart` en `sticker_check_tile.dart`. Volledige suite niet gedraaid.
- Runtime-unverified: niet zelf in de simulator bekeken; wel test-screenshots (aanwezigheid en live op SE AX5, klok en verlenging op Pro Max).
  De lopende `flutter run` heeft een hot-reload-signaal (USR1) gekregen.

## Slice 35: core-restpunten en de laatste DoD-checks (13 december 2026, golf 8d via `/implement`)
- Shipped (licht; donker rendert dezelfde boom en kleuren):
  - **`app_sheet`:** titel in Archivo Black 20 (`AppSheet.stickerTitleSize`, regelhoogte 1,1). In een `scrollable` sheet loopt het scrollvlak
    door tot de sheetrand en neemt het de zijmarge zelf mee: de schaduw van een volle-breedte sticker blijft heel, de inhoud staat op
    dezelfde plek en het knippen onder de titel blijft.
  - **`StickerCheckTile`:** leeg vakje met inkrand; het vinkje is `AssistjeDesign.gainInk`.
  - **`StickerChoicePill`:** ongekozen met inkrand van 1,5. Gekozen en ongekozen zijn nu even breed, dus de pil verspringt niet meer.
  - **`AppAvatar`:** `FittedBox(scaleDown)` met 10 % zijmarge; bij gewone tekst krimpt er niets (getest van 24 tot 80).
  - **`LiveMinuteField`:** de breedte groeit met wat drie cijfers extra nodig hebben, begrensd op de ruimte. Bij 1× dezelfde maat.
  - Tests: nieuw `test/core/widgets/sticker_controls_test.dart`; uitgebreid `app_sheet_test`, `app_avatar_test`, `live_board_rest_test`
    (minuutveld 1×, 2×, 3,12×). De uitzondering voor de beige rand is weg uit de kleurenvegers van schedule, savings, wheel, live en pm.
- Key decisions:
  - Schaduw op de keuzepil niet omgedraaid: regel 2 zegt tikbaar = schaduw, maar `OVERVIEW.md` noemt de actieve optie "als sticker in de
    clubkleur". Niet eenduidig, dus alleen de rand (zoals de slice voorschreef); de vraag staat bij de gebruiker.
  - Extra in het minuutveld: de zijmarge binnen het veld is in licht 8 in plaats van 14. "105" (verlenging) paste ook bij gewone tekst niet
    in het veld van 64; de buitenmaat is gelijk.
- Notes / leftovers (geen van alle nodig voor de DoD):
  - "Annuleren" in de bevestigsheet (`app_dialog.dart`) heeft een `textStyle` zonder `fontFamily`. In de testscreenshots is het daardoor een
    zwart balkje; in de app valt het waarschijnlijk terug op de systeemletter in plaats van Figtree. Bestond al, ook in donker.
  - In donker past "45" bij 2× tekst nog steeds niet in het minuutveld van 64 (en "105" ook bij 1× niet): hoort bij de donkere taak.
  - `#0A4F57` (kijken) staat nog los in drie bestanden (34).
- Placeholder choices: sheettitel 20 (bord Afmelden 26).
- Verify (zelf gedraaid): `flutter analyze` schoon; `dart format --set-exit-if-changed lib test integration_test` 0 gewijzigd; volledige
  `flutter test` 2694 groen, 34 overgeslagen (nulmeting vooraf 2659 groen, dezelfde 34), inclusief `test/a11y` en
  `tab_bar_unchanged_test`. Grep op `8F1010|0D5C34` in `lib`: alleen `assistje_design.dart`.
- Runtime-unverified: de lopende `flutter run` is hot-reloaded en start zonder fout, maar in de simulator zijn geen sheets, pillen of live
  geopend. Wel bekeken als test-screenshots (SE en Pro Max, 1× en AX5).

## Slice 36: de drie gaten uit de eindreview (13 december 2026, via `/implement`)
- Shipped:
  - **Schermlezers kunnen weer tikken.** `container: true` plus dezelfde actie als de tik op `StickerIconButton` (met haptiek), `Podium` en
    de filterknop van `AppOptionPicker`, in beide thema's waar ze in beide tekenen. Uitgeschakeld = geen actie.
    Hetzelfde patroon hersteld in de lichte vormen die deze taak toevoegde: `SavingsCell`, het sterktecijfer en `StepButton` (trainingsteams),
    de app-icoonkeuze en het camerastickertje (Profiel), de rijen van de Ranking en de kandidaten van de stemming.
    `DutiesStickerButton` had de actie al en kreeg `container: true`.
  - **Rondingen in donker** terug naar de basis via `AssistjeDesign.cardCorner` 16, `buttonCorner` 12 en `fieldCorner` 20 (licht 18/14/18).
    `AppCard.radius` is nu `double?`; `null` = de ronding van het thema. Gebruikt in `AppCard`, `AppButtonBase`, de bevestigsheet,
    `SettingsGroup`, "Volg live", het kleurvoorbeeld, de emoji's op live en het veld van de opstelling (18). Kaarten met een veld of
    kleurvlak waren op de basis 20, niet 16: wedstrijdkaart (agenda en detail), winnaar van het rad, Daans ballon en melding,
    rugnummervraag, openstaande uitnodiging; de stemkandidaat is daar 4 onder.
  - **Schakelaar:** het bolletje staat verticaal in het midden (licht 4,5/4,5, donker 4/4); horizontaal ongewijzigd.
  - **OVERVIEW:** de bewuste verschillen in donker staan bij het DoD-punt, elk met slicenummer.
  - Tests: nieuw `semantics_tap_test.dart` (knop in een tikbare kaart, actie, haptiek, uitgeschakeld); rondingen in
    `striped_background_test`, schakelaar in `bouwstenen_test`; tikactie ook in de tests van Ranking, stemming, Profiel, app-icoon en
    sterktes. Aangepast: `app_card_test`, `agenda_b4_test`, `duties_screen_test`, `notification_preferences_screen_test`.
- Key decisions:
  - Randen in donker blijven 1,5: gelogd bij 2 en 4b (dunner op verzoek). Het deelplaatje van de uitslag is altijd licht en blijft 18.
- Notes / leftovers:
  - **Zelfde fout, maar al op de basis zo, dus niet aangeraakt** (een schermlezer leest de knop, maar kan hem niet activeren): de tabbalk
    (`glass_tab_bar.dart`), de RSVP-rondjes in de agenda (`agenda_b4.dart`), `StickerAddButton`, de emoji's op live
    (`live_timeline.dart`), Daans tip bij de bank, de voortgangskaart van de onboarding.
    Alleen in donker: de pijltjes van de dienstgroepen, spaarvakje, sterktecijfer, `StepButton`, app-icoonkeuze, camera op Profiel en stemkandidaat. Per plek één regel
    werk; de tabbalk is een non-goal, dus dit is aan de gebruiker.
- Vergelijking in donker met `edcd9b2` (kopieën in de scratchpad, 99 schermen en sheets uit `test/a11y`, elke ronding uit de rendertree):
  op kaarten en knoppen geen verschil meer.
- Verify (zelf gedraaid): `flutter analyze` schoon; `dart format --set-exit-if-changed lib test integration_test` 0 gewijzigd; volledige `flutter test`
  2706 groen, 34 overgeslagen (dezelfde 34 als in slice 35), inclusief `test/a11y` en `tab_bar_unchanged_test`.
- Runtime-unverified: de lopende `flutter run` is hot-reloaded zonder fout, maar VoiceOver/TalkBack op een toestel, het donkere thema en de
  schakelaar zijn niet live bekeken.

## Na de afronding: oudere knoppen voor schermlezers, en drie lettertypes (13 december 2026)
- Shipped:
  - De lijst "zelfde fout, maar al op de basis zo" uit slice 36 is hersteld (`onTap` en `container: true` op de `Semantics`): tabbalk, RSVP-rondjes,
    `StickerAddButton`, live-emoji's, Daans tip bij de bank, voortgangskaart van de onboarding, en in donker de dienstpijltjes, spaarvakje,
    sterktecijfer, `StepButton`, app-icoonkeuze, camera op Profiel en stemkandidaat. Niet op die lijst, ook hersteld: de route- en dienstregel
    op de wedstrijdkaart (`B4InfoItem`) en de profielrij op Meer. `StepButton` meldt zich nu ook als uitgeschakeld. Uiterlijk ongewijzigd.
  - "Annuleren" (bevestigsheet), "opnieuw sturen" (Profiel) en "kopiëren" (agendasheet) stonden in het systeemfont en zijn nu Figtree, in beide thema's.
- Bewaking: `test/a11y/hig_harness.dart` keurt op elk auditscherm een knop of link af die geen tikactie heeft en niet als uitgeschakeld of
  geselecteerd gemeld is. Regel voor nieuwe code: `excludeSemantics: true` om iets tikbaars = ook `onTap` op de `Semantics`.
- Runtime-unverified: niet met VoiceOver of TalkBack op een toestel geprobeerd.

## Na de afronding: gekozen is plat, en de dode sheet weg (13 december 2026, keuzes van de gebruiker)
- `StickerChoicePill`: gekozen plat in de clubkleur, ongekozen wit met schaduw 2 (was andersom). Alleen licht; donker ongewijzigd.
- `EventChoiceSticker` kreeg `chosen`: plat, maar nog wel te tikken. Gebruikt bij de RSVP-pillen, de stemming, de carpoolkeuze en de
  ploegkeuze in de scout-sheet. Vervangt het besluit van slice 23.
- Uitzondering blijft het feedback-etiket (31): dat houdt gekozen zijn schaduw, omdat je het met nog een tik uitzet.
- `attendance_status_sheet.dart` en zijn drie arb-keys verwijderd; de boardtest van aanwezigheid is daarop ingekort.

## Na afronding (13 december 2026)
- Tabbalk is in licht toch een sticker geworden (inkrand en harde schaduw); in deze taak was dat nog een niet-doel.
- Trainingskaart in de agenda is wit met een lila rondje.
- Clubnamen staan op één regel (`TeamNameLine`): eerst krimpen, dan afkappen met behoud van het teamnummer.
- Rijen onder Meer zijn gescheiden door stippellijnen.
