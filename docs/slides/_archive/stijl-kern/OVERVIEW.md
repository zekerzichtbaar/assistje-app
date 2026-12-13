> Completed (pending acceptance: 6 onderdelen, zie ACCEPTANCE.md) — 13 december 2026


# Stijl tot in de kern

## Goal
De stickertaal zit nu in knoppen, het wedstrijdveld en de RSVP-rondjes. Dit doorvoeren
betekent dat ook de grond, de kaarten, de lijsten, de sheets, de lege staten en de toasts
stickers worden, met Daan als stem van de app. Het ontwerp is het Claude Design-canvas
"Assistje: neo-brutalism tot in de kern" (artifact `QBPXVJDEt1oei53hFrKLAe`). De borden
staan als kopie in `docs/slides/stijl-kern/ontwerp/*.dc.html`. `Main.dc.html` is het
stickervel met de regels, de rest zijn schermen.

## Scope
Alleen het **lichte** thema, in drie fasen:
1. **Fundament**: lichte tokens (crème grond, inkt, lijnen), een gestreepte achtergrond
   als scaffold-grond, stickermaten (rand 1,5 — bord 2,5, dunner op verzoek —, harde schaduw 4/3/2 naar rechtsonder,
   ronding 18 kaart, 14 knop). Daarvóór de klassieke tak opruimen (zie Key decisions).
2. **Bouwstenen** in `lib/core/widgets`: paginatitel (Archivo Black 34; de gele markeerstreep is op verzoek weg), segmenten
   (witte plank met de actieve optie als sticker in de clubkleur), icoonknop 44 px met schaduw en badge,
   dagkop (zwart nummerblokje), stickerkaart/groep met gestippelde scheidingen, "Jij"-label
   (geel, scheef), invoerveld (crème `#fffdf4`, inktrand), schakelaar met inktrand,
   toast (zwart, groene schaduw, Daan), Daan met tekstballon (boven sheets, in lege staten,
   als afsluiter van lijsten), schuine "groot cijfer"-tegel (score, aftrap), podium.
3. **Schermen**, volgens de borden: Wedstrijd live, Afmelden-sheet, Ranking, Agenda,
   Stats, Poule, Opstelling, Boetepot, Diensten, Meldingen, Profiel, Inloggen. Daarna een
   ronde over de schermen zonder bord, met dezelfde regels.

## Non-goals
- **De tabbalk.** De huidige bottomnav blijft zoals hij is, ook al heeft het bord een andere.
- **Donkere modus.** De donkere tokens en widgets blijven zoals ze zijn. Elke wijziging is
  licht-only. Donker volgt later in een eigen taak.
- De webapp (vogels3). Vanaf nu is de app leidend voor deze stijl. De regel "web-diff is
  leidend" uit `nieuwe-stijl` geldt hier niet.
- Nieuwe functionaliteit of API-wijzigingen. Het gaat alleen om de vorm. Staat er op een
  bord iets wat de app niet kan, dan maken we het niet.

## Key decisions & constraints
- **Branch `stijl-kern`** (vanaf `main`).
- **De klassieke tak verdwijnt eerst.** `nieuwe-stijl` liet 83 bestanden met
  `isNextOf`/`AppDesign.classic` achter (de opruimslice uit
  `docs/slides/nieuwe-stijl/NEXT_SLIDE.md`). De app is altijd `next`, dus die slice is
  slice 1 van deze taak. Daarna is er één stijl om aan te passen.
- **De zes regels van het stickervel** gelden voor elk scherm:
  1. Een veld, geen grijs: crème grond `#f6f1e1` met maaibanen van 32 px (`#f2ecda`).
     Kaarten liggen erop. De banen staan vast aan het scherm en scrollen niet mee.
  2. Wat je aanraakt heeft een schaduw. Wat alleen informeert heeft een rand zonder schaduw.
  3. Kleur is een soort: veld `#61f6a9` = wedstrijd/aanwezig, lila `#dacff4` = training,
     perzik `#ffc787` = dienst/boete, zon `#ffff87` = jij/winnaar/jarig, ijs `#95feff`
     = kijken/winterstop, roze `#ffe1de` = afwezig (nooit rood). Teamkleur alleen voor
     de hoofdactie.
  4. Titels schreeuwen, tekst praat: Archivo Black voor koppen en cijfers, Archivo Narrow
     700 in hoofdletters voor labels, Figtree voor zinnen.
  5. Eén ding scheef per scherm (2 à 3 graden): de winnaar, de score, jouw label.
  6. Daan praat, het systeem niet. Lege staten, toasts en uitleg komen uit zijn ballon.
- **Daan mag overal verweven zijn** (besluit van de gebruiker, 10-12-2026): meldingen,
  afmelden, de bank bij de opstelling, onboarding, lege staten, toasts. Asset:
  `assets/presenter/daan.png`, widget `lib/core/widgets/presenter.dart`.
- Bestaande tokens en widgets aanpassen in plaats van ernaast nieuwe te bouwen
  (`assistje_tokens.dart`, `assistje_design.dart`, `app_card`, `section_card`,
  `app_buttons`, `app_toast`, `empty_state`, `app_sheet`, `sticker_*`, `date_tile`).
- Maten komen letterlijk uit de borden (CSS-px → logische pixels 1:1).
- Conventies van de repo: Nederlands in comments en commits, Engels in code, bestaande
  teststructuur in `test/`. Elke slice eindigt met `flutter analyze` schoon en
  `flutter test` groen. Goldens of widgettests passen we mee aan als de vorm verandert.
- Simulator: zie de memory "lokaal-simulator" (Flutter in `~/development/flutter`,
  `flutter run` met `env/prod.json`).

## Preconditions & external dependencies
Geen. Fonts en het Daan-asset staan al in de repo.

## Building blocks
- `lib/core/theme/*`: tokens, theme, design-extensie, scaffold-achtergrond.
- `lib/core/widgets/*`: zie fase 2. Nieuw waarschijnlijk: `striped_background.dart`,
  `tilted_tile.dart`, `podium.dart`, `daan_bubble.dart`, `day_header.dart`.
- `lib/core/shell/*`: alleen de grond achter de schermen, niet de tabbalk.
- Features: `live`, `event`, `absences`/`attendance` (afmelden), `hall_of_fame`/`stats`
  (ranking), `agenda`, `poule`, `lineup`, `fines`, `duties`, `notifications`, `profile`/
  `settings`, `auth`, `onboarding`, plus de rest voor de laatste ronde.
- Testhelpers (`TestBackend(design:)`) zonder de `design`-parameter.

## Definition of Done
- [x] Geen `isNextOf`, `AppDesign.classic` of `design:`-testparameter meer in `lib/` en `test/`. (slice 1)
- [x] De lichte grond (`sunken`) is crème en elk tabblad en elk gepusht scherm toont de vaste
      maaibanen. Een widgettest bewijst dat de achtergrond niet meescrolt. (slice 2; gewijzigd:
      `scaffoldBackgroundColor` is in licht doorzichtig, anders dekt hij de banen af)
- [x] Lichte tokens: `ink` = `#0c120d`, geen grijze `sunken`/`line` meer in licht
      (`grep` op de oude Tailwind-grijzen in `assistje_tokens.dart` levert alleen donker op).
- [x] Kaarten, groepen, knoppen en rondjes gebruiken rand 1,5 (was 2,5; dunner op verzoek, slice 4b) en de schaduwen 4/3/2 uit
      één bron in `assistje_design.dart`. (slice 2; eigen randen in tegels/chips volgen per bord)
- [x] Bouwstenen uit fase 2 bestaan in `lib/core/widgets` met elk een widgettest. (2a slice 3,
      2b slice 4)
- [x] Daan staat boven de afmeld-sheet, onder de meldingenlijst, bij de bank in de opstelling,
      in de lege staten (`empty_state.dart`) en in de toast. (lege staten en toast slice 4; afmeld-sheet
      en meldingenlijst slice 7; bank in de opstelling slice 8)
- [x] Ranking toont een podium voor de top 3 en markeert "Jij" in geel. Getest. (slice 5)
- [x] Wedstrijd live: scheef scorebord, zwarte klok met groene cijfers, tijdlijn als stickers,
      tegengoal roze. Getest. (slice 6)
- [x] Alle twaalf borden zijn nagelopen; `PROGRESS.md` heeft per bord een regel "gebouwd in …"
      of "n.v.t. omdat …". (alle 12, slices 5–16)
- [x] Donker thema ongewijzigd: de bestaande donkere tests zijn groen. (slice 36: rondingen 16/12/20 en het bolletje van de
      schakelaar terug; vergelijking met `edcd9b2` op 99 schermen en sheets geeft geen verschil in ronding). Bewuste uitzonderingen:
  - **Afmelden vraagt een bevestiging** (7, keuze gebruiker, beide thema's): een snelle reden kiest alleen, "Afmelden" verstuurt. De
    gekozen reden heeft in donker daarvoor een rand in de clubkleur.
  - **Stickerranden 1,5 in plaats van 2** (2 en 4b, dunner op verzoek): één maat voor beide thema's, in donker te zien op het podium
    van de Ranking, de winnaar van het rad en de kleurkiezer bij de teaminstellingen.
  - **Actieve pill in de clubkleur** (4b, keuze gebruiker, beide thema's).
  - **Tikvlakken van 44** (1): op Profiel, in de livetijdlijn en op de formatiekeuze.
  - **Ploegnamen in Poule** (10): gemeten in Figtree, dus minder vroeg ingekort.
  - **Copy van de borden**: "{naam} · afgesloten", "staf" en "telt niet mee" bij de boetes (12), de hints in zinsvorm bij de
    opstelling (8).
  - **QR-sheet scrolt** (27) en **`appSwitch` = `StickerSwitch`** (31).
  - **Volg live groeit mee bij grote tekst** (14); bij gewone tekst is er geen verschil.
  - **Schermlezer** (36): icoonknoppen zijn ook in donker te activeren. Je ziet er niets van.
  - Altijd licht, ook op een donker toestel: de deur-schermen (16, 17, 20, 21) en het deelplaatje van de uitslag.
- [x] Tabbalk ongewijzigd. (vastgepind in `tab_bar_unchanged_test.dart`)
- [x] `flutter analyze` schoon, `flutter test` groen. (slice 36: 2706 groen)
- [ ] Bekeken in de iOS-simulator naast het canvas: de schermen kloppen met de borden. `[user-gated]`

## Open questions
- Maaibanen op formulier- en instellingenschermen ook, of daar rustig crème? Het bord
  Profiel heeft ze wel. Standaard: overal, tenzij het in de simulator te druk oogt.
