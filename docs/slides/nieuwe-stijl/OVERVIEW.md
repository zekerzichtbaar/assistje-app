# Nieuwe stijl in de Flutter-app

> **Besluit 4 december 2026:** de app krijgt **altijd** de nieuwe stijl. Alleen de webapp
> houdt de keuze klassiek/nieuw per team (`teams.design`). Waar hieronder staat dat de app
> `design` volgt, geldt dat niet meer: `appDesignProvider` geeft altijd `next`. De klassieke
> takken in de widgets blijven alleen tot een scherm is omgebouwd; tests staan via
> `TestBackend(design:)` standaard op klassiek en worden per slice overgezet, waarna de
> klassieke tak weg kan. Jouw seizoen ziet er in web en app hetzelfde uit
> (stadionprogramma, voor elk team).

## Goal
De webapp (vogels3) heeft een nieuwe vormgeving gekregen: de "stickertaal" (inkranden,
harde schaduw, Archivo-letters), de agenda in één rij-patroon (ontwerp B4), het profiel
als gegroepeerde instellingen en een tikbare wedstrijdtijdlijn. Die staat per team aan
via `teams.design` (`classic` | `next`). De Flutter-app moet die stijl **exact namaken,
inclusief de werking**, achter dezelfde schakelaar — zodat een elftal in web én app
tegelijk overgaat, en de app de stijl heeft als iedereen naar iOS gaat.

## Scope
- `design` uit `TeamResource` (`/api/v1/me`, `docs/api/v1/me.md` in vogels3) op het
  `Team`-model; de actieve vormgeving volgt het **actieve team** en wisselt mee bij een
  teamwissel.
- Alles wat vogels3-commit **`6c4c70f0`** ("Nieuwe stijl: …") in `resources/js` en
  `tailwind.config.js` verandert, nagebouwd voor `design == next`. Lees die diff als
  specificatie: `cd ~/Sites/vogels3 && git show 6c4c70f0 -- resources/js tailwind.config.js`.
  Hoofdbrokken:
  - **Fundament**: tokens (inkt `#0c120d`, harde schaduw `0 2px 0`, ronding knoppen 12,
    stickerkaart 20 + rand 2), Archivo Black (`font-wide`) en Archivo Narrow 600/700
    (`font-cond`) — `tailwind.config.js`, `lib/buttonStyles.ts`.
  - **Basiswidgets**: knoppen primary/secondary/danger/ghost (`Button.tsx`,
    `PrimaryButton.tsx`), schakelaar (`Toggle.tsx`), segmenten (`TabPills.tsx`), ronde
    plusknop (`AddButton.tsx`), instellingengroep/-rij (`SettingsGroup.tsx`), confirm
    (`Confirm.tsx`), icoonset (`Glyph.tsx`, `NavGlyph.tsx`, `TitleIcon.tsx`,
    `lib/dutyIcons.tsx`).
  - **Shell**: tabbalk zonder schaduw en met de nieuwe navigatie-iconen (`BottomNav.tsx`,
    `AuthenticatedLayout.tsx`), banners (`AppStepBanner`, `MissingEmailBanner`).
  - **Agenda B4**: dagkop, één rij met tijd/type + "N aanwezig" + statusregel + drie
    RSVP-rondjes, wedstrijd als groen gestreept veld met inkrand, verjaardag/dienst op
    hetzelfde ritme, RSVP-effect (`Pages/Player/Agenda.tsx`,
    `Components/Agenda/AgendaParts.tsx`, `Components/Agenda/RsvpFx.tsx`).
  - **Wedstrijddetail + live**: hero-veld, tijdlijn zonder prullenbak/smiley waarbij de
    **hele regel** een sheet opent (gebeurtenis als kop, emoji in stickerstijl als
    gekozen, alleen voor de trainer "Verwijderen"), klokknoppen, strafschoppen
    (`Pages/Player/EventDetail.tsx`, `LiveReactions.tsx`, `MatchClockControls.tsx`,
    `ShootoutBoard.tsx`, `AddLiveEventSheet.tsx`, `ScoreEditSheet.tsx`).
  - **Profiel als instellingen**: groepen met label boven de kaart (Afwezig, Meldingen,
    Weergave, Speler, Mijn teams, Account), velden met smal hoofdletterlabel, datum als
    tekst zonder kalendericoon, camera-stickerknop op de avatar, vakantie als rij die een
    sheet opent, pushschakelaar in de meldingengroep (`Pages/Profile/Edit.tsx`,
    `PushToggle.tsx`).
  - **Overige schermen**: elke knop met een label in de nieuwe knopstijl (de lijst
    bestanden in `6c4c70f0`: boetes, diensten, spelers, opstelling, teams indelen,
    teamlink, spaarpot, onboarding, welkom, meldingen, …), plus "Voorzet" → "Assistje"
    als label bij een doelpunt.
  - De "presentator" (Daan, `Components/Presenter.tsx`, `public/img/presenter/`).
- Kleine API-aanvullingen in vogels3 waar de app iets nodig heeft dat nu alleen in de
  Inertia-props zit (bijv. de presentator), volgens de API-regels in vogels3/CLAUDE.md
  (Action gedeeld, `docs/api/v1/<gebied>.md`, `RouteSplitTest`, `ApiDocsCoverageTest`).

## Non-goals
- De klassieke vormgeving veranderen. `design == classic` moet er **pixel-identiek**
  uitzien als nu; elke wijziging zit achter de schakelaar.
- Iets ontwerpen wat de webapp niet heeft. Bij twijfel is de web-diff leidend, niet
  smaak. Afwijken mag alleen waar het platform het afdwingt (bijv. een native datumkiezer),
  en dan staat dat in PROGRESS.md.
- De superadmin-console (bestaat niet in de app).
- Een eigen schakelaar in de app. De keuze komt alleen uit de console (`teams.design`).

## Key decisions & constraints
- **Eén bron**: `Team.design` (freezed, `@Default('classic')`, onbekende waarde =
  classic). Een provider leidt de actieve vormgeving af van het actieve team; widgets
  lezen hem via een `ThemeExtension` (naast `AssistjeTokens`), zodat een teamwissel de
  hele boom omzet zonder herstart.
- **Anders dan op het web geen bevroren kopie**: in Flutter vertakken de gedeelde
  widgets (`lib/core/widgets`, `lib/core/theme`) op de vormgeving, en schermen met een
  andere *opbouw* (agenda-rij, tijdlijn, profiel) krijgen een eigen `next`-widget naast de
  bestaande, gekozen op schermniveau. Geen `if (next)` verspreid door honderd regels.
- Tokens en maten komen letterlijk uit de web-bron (Tailwind-klassen → logische pixels
  1:1). Kleuren: inkt `#0c120d`, gekozen-tinten aanwezig `#d3f8e2` / afwezig `#ffe1de` /
  kijken `#d9f6fb`, wedstrijdveld `#61f6a9`. Geen vol rood voor afwezig/danger.
- Stickerstijl (rand + harde schaduw) alleen waar het web hem zet: knoppen met label,
  plusknop, gekozen antwoord/emoji, wedstrijdveld, actieve segmenttab. Icoon-only knoppen
  (terug, sluiten, bel/menu) blijven rond en kaal.
- Fonts: Archivo Black en Archivo Narrow (600, 700) als OFL-assets naast Figtree.
- Conventies van deze repo blijven gelden (Nederlands in comments/commits, Engels in
  code, freezed + build_runner, bestaande teststructuur in `test/`).
- Branch: `nieuwe-stijl` (vanaf `wrapped-webview`).

## Preconditions & external dependencies
- vogels3 PR #1 gemerged en gedeployed, zodat `/api/v1/me` `design` levert. Tot die tijd
  lokaal tegen de vogels3-dev-server, of met een debug-override.
- Een team op `next` gezet in de console om op een toestel te testen.
- Archivo-fonts (OFL, Google Fonts) — te downloaden tijdens het bouwen, geen account nodig.
- Voor de laatste stap: TestFlight-build (Apple-account bestaat al).

## Building blocks
- `lib/core/session/models/team.dart` (+ codegen) en de sessie/actief-team-providers.
- `lib/core/theme/*` (tokens, theme, nieuwe design-extensie), `pubspec.yaml` (fonts).
- `lib/core/widgets/*` (knoppen, sheet, pill, dialog, kaarten) en een nieuwe
  instellingengroep.
- `lib/core/shell/*` (glazen tabbalk, navigatie-iconen).
- `lib/features/agenda/presentation/*`, `lib/features/event/presentation/*`,
  `lib/features/live/presentation/*`, `lib/features/profile/*` + `settings/*`.
- Overige feature-schermen met knoppen.
- vogels3: eventuele API-aanvullingen.

## Definition of Done
- [ ] `Team.design` wordt uit `/me` gelezen; een widgettest bewijst dat een teamwissel
      van `classic` naar `next` de vormgeving zonder herstart omzet.
- [ ] Archivo Black en Archivo Narrow staan in `pubspec.yaml` en worden gebruikt waar het
      web `font-wide` / `font-cond` gebruikt.
- [ ] Knoppen (primary/secondary/danger/ghost, sm/md), schakelaar, segmenten, plusknop en
      instellingengroep hebben een `next`-variant met widgettests voor beide vormgevingen.
- [ ] Agenda in `next` volgt B4 (dagkop, één rij, drie RSVP-rondjes met de gekozen-tinten,
      wedstrijdveld) met dezelfde RSVP-werking als `AgendaParts.tsx`; widgettests dekken
      training, wedstrijd, verjaardag en dienst.
- [ ] Wedstrijdtijdlijn in `next`: geen losse icoontjes, hele regel opent de sheet met
      emoji (gekozen = sticker) en voor de trainer "Verwijderen"; duimpjes onder de regel
      tellen direct. Getest.
- [ ] Profiel in `next` volgt `Pages/Profile/Edit.tsx` (groepen, velden, datum, camera,
      vakantie-sheet, meldingen met pushschakelaar, weergave als segmenten). Getest.
- [ ] Tabbalk zonder schaduw en met de nieuwe iconen in `next`.
- [ ] Elk scherm uit de bestandenlijst van `6c4c70f0` is nagelopen; PROGRESS.md heeft per
      web-bestand een regel "nagebouwd in …" of "n.v.t. omdat …".
- [ ] "Assistje" in plaats van "Voorzet" bij een doelpunt in `next`.
- [ ] `design == classic` ongewijzigd: bestaande tests groen, geen visuele wijziging.
- [ ] `flutter analyze` schoon en `flutter test` groen.
- [ ] Naast elkaar bekeken op een iPhone: app en webapp van hetzelfde team op `next`
      zien er hetzelfde uit en werken hetzelfde. `[user-gated]`
- [ ] TestFlight-build met de nieuwe stijl. `[user-gated]`

## Open questions
- Presentator (Daan): welke data de app nodig heeft en of die al in `/api/v1` zit —
  uitzoeken in de slice die hem bouwt.
- Icoonset: de `Glyph`-iconen als SVG-assets (`flutter_svg`) of als `CustomPainter` —
  besluiten in de fundament-slice.
