# Progress — nieuwe-stijl

## Slice 1 — Fundament + agenda B4 (4 december 2026)

**Gebouwd**
- `Team.design` (`@Default('classic')`, onbekend = klassiek). Codegen (`team.freezed.dart`,
  `team.g.dart`) met de hand bijgewerkt: `build_runner` kon op deze Mac niet draaien (zie
  *Verificatie*). Draai `dart run build_runner build --delete-conflicting-outputs` bij de
  eerstvolgende gelegenheid; er hoort dan geen diff uit te komen.
- `lib/core/theme/assistje_design.dart`: `AppDesign` (classic/next), `AssistjeDesign`
  (`ThemeExtension`: inkt `#0c120d`, harde schaduw, ronding 12/20, veldgroen, gekozen-tinten,
  danger zonder vol rood) en `DesignType.wide/cond` (Archivo Black / Archivo Narrow variabel
  via `FontVariation`).
- `appDesignProvider` (session_providers) volgt het actieve team; debug-override
  `--dart-define=FORCE_DESIGN=next`. `AppTheme.light/dark(..., design:)`; in donker krijgt
  `next` het groen-zwarte palet van board B4 (vogels3 `a0d57907`), klassiek blijft gelijk.
- Fonts: `assets/fonts/ArchivoBlack-Regular.ttf`, `ArchivoNarrow-Variable.ttf`, `OFL-Archivo.txt`.
- Basiswidgets met `next`-tak:
  - knoppen (`AppButtonBase` → sticker: ronding 12, inkrand 2, harde schaduw, 2 px zakken bij
    indrukken, 15 px bold; donker: primary zonder rand, rest dunne lichte rand) — geldt
    automatisch voor `PrimaryButton`, `SecondaryButton` en alle `AppButtonBase`-aanroepen;
  - segmenten (`AppTabPills`: witte baan met dunne rand, gekozen tab in inkt, smalle
    hoofdletters 13/0.08em, geen schaduw);
  - schakelaar: `appSwitch(context, …)` vervangt alle `Switch.adaptive` — klassiek geeft hij
    letterlijk `Switch.adaptive(key: …)` terug, `next` de `StickerSwitch` (`Toggle.tsx`);
  - plusknop: `StickerAddButton` (`AddButton.tsx`), gebruikt in `AgendaAddEventButton`.
- Agenda B4 (`lib/features/agenda/presentation/widgets/agenda_b4.dart`): dagkop, `B4EventRow`
  (rij voor training/activiteit, stickerkaart met `B4MatchField` voor de wedstrijd: maaibanen,
  zestienmeters, scorebordje, aftrap/eindstand/live-klok, verzamelen + route, "Volg live"),
  `B4RsvpDots` (drie rondjes met de drie toestanden en de pop-animatie), `B4StatusLine`,
  `B4RespondedLine`. Zelfde RSVP-werking als klassiek (controller: optimistisch, tik op eigen
  keuze = terug naar open, reden-sheet).
- Tests: `test/core/theme/design_switch_test.dart` (model, thema, teamwissel classic↔next),
  `test/features/agenda/agenda_b4_test.dart` (klassiek ongewijzigd, B4-rijen, RSVP telt mee).

**Besluiten**
- Iconen: Phosphor (zat al in de app) in plaats van de getekende `Glyph`-set. De Glyph-set
  (`Glyph.tsx`, 889 regels SVG) komt in een eigen slice als `CustomPainter`/SVG zodra het
  scherm hem nodig heeft (bijv. kaartspeld bij Route, stopwatch bij Verzamelen).
- `is_home` en `opponent_logo` uit de agenda-API (vogels3 `965f373e`) zitten nog niet in
  `AgendaEvent`: eigen kant op ploegnaam, tegenstander met initialen. Volgt met de
  wedstrijddetail-slice (dan ook freezed-codegen).
- Diensten en jarigen in `next`: nog de klassieke kaarten onder de nieuwe dagkop.

**Verificatie**
- Op deze Mac staat geen Flutter; de engine-download (storage.googleapis.com) werd door de
  sandbox geweigerd. Wel gedraaid: `dart format` (Dart 3.11.5) op alle gewijzigde bestanden en
  een syntaxcontrole met `dart analyze` zonder pakketten (geen syntaxfouten).
- CI (handmatig, run 47287619971) **groen**: format, analyze, test (incl. de nieuwe tests),
  a11y, android-build, api-contract. Onderweg hersteld: 4 lintmeldingen en een agendatest die
  van de tijdzone van de runner afhing. `ios-build` slaat CI over bij een handmatige run.
- Nog niet lokaal gedraaid: `build_runner` (de met de hand bijgewerkte `team.*.dart`).

**Nog te doen (volgende slices)**
1. Diensten/jarigen in B4-ritme, Glyph-iconen, `is_home`/`opponent_logo`.
2. Wedstrijddetail + live (hero-veld, tijdlijn met tikbare regel en sheet, klokknoppen,
   strafschoppen, "Assistje" i.p.v. "Voorzet").
3. Profiel als instellingen (`SettingsGroup`), pushschakelaar, vakantie-sheet.
4. Shell: tabbalk zonder schaduw met de nieuwe navigatie-iconen, banners.
5. Overige schermen uit `6c4c70f0` nalopen; presentator (Daan).
6. Jouw seizoen: `wrapped-webview` zit al in deze branch; de stijl komt uit vogels3 `/wrapped`
   (branch `wrapped-stadionprogramma` in vogels3, stadionprogramma-ontwerp).

## Besluit — app altijd nieuw (4 december 2026)
- `appDesignProvider` geeft altijd `AppDesign.next`; `Team.design` wordt gelezen maar niet
  gevolgd. De debug-override `FORCE_DESIGN` is weg.
- Tests: `TestBackend(design:)` en `pumpSignedIn(design:)` staan standaard op klassiek, zodat de
  ~1500 bestaande tests de nog niet omgebouwde schermen blijven bewaken. Nieuwe tests geven
  `design: AppDesign.next` mee. **Elke volgende slice**: scherm ombouwen, de tests van dat scherm
  naar `next` zetten, en de klassieke tak in de widget verwijderen. Is alles over, dan gaan
  de `design`-parameters en `AppDesign.classic` weg.

## Slice 2 — alle schermen in de nieuwe stijl (4 december 2026)
Gebouwd in vijf parallelle worktrees (`ns/detail-live`, `ns/profiel`, `ns/shell`, `ns/agenda`,
`ns/overig`), elk met de diff vogels3 `resources/js-classic` → `resources/js` als specificatie,
daarna samengevoegd in `nieuwe-stijl`. Klassieke takken staan er nog (zie het besluit hierboven).

- **Glyph**: alle 65 getekende iconen, gegenereerd uit `Components/Glyph.tsx`
  (`lib/core/widgets/glyph_data.dart`, `tool/glyphs/README.md`), via `flutter_svg` 2.3.4.
- **Shell en gedeelde widgets**: tabbalk effen met Glyph-iconen (actief kleur, stil grijs) en een
  sprongetje; bel met badge; `DangerButton`, `GhostButton`, `AppButtonSize.sm`; bevestigen als
  sheet; `EmptyState(glyph:)`; de presentator (`presenter.dart`, Daan op demoteams, anders de
  mascotte), aangesloten op je eigen "Ik ben er" in de agenda.
- **Agenda/trainer/stats**: diensten en jarigen in het B4-ritme, RSVP-effecten (`rsvp_fx.dart`),
  `is_home`/`opponent_logo`/`carpool` op `AgendaEvent`, infostrook met route, diensticonen
  (`dutyGlyphFor`, één tabel), aanwezigheid, teams indelen, Hall of Fame (podium), stats,
  eventformulier.
- **Wedstrijddetail en live**: hero-veld (`event_match_field.dart`), tijdlijn met tikbare regel en
  sheet (Verwijderen alleen voor wie bijhoudt), "Assistje" i.p.v. "Voorzet", klok- en
  strafschopknoppen (`LiveButton`), scorebord als stickerkaart. `opponent_logo` op `EventDetail`,
  `competition`/`opponentLogo` op `LiveEvent`.
- **Profiel en instellingen**: gegroepeerd (`SettingsGroup`), vakantie-sheet, pushschakelaar in
  Meldingen, weergave als segmenten; teaminstellingen en diensttypes met Glyph-kiezer.
- **Overige schermen**: boetes, berichten, spelers, rad, spaarpot, feedback, teamlink, team,
  diensten, seizoenen: stickerknoppen, danger-knoppen en Glyph-iconen.

**Verificatie**: CI run 47295602391 groen (format, analyze, test, a11y, android-build na een
herhaling om een 429 van Maven Central). Onderweg: een dubbele `dutyGlyphFor`, lints, en drie
tests (sportbewaker, tablabel in hoofdletters, tikken onder de zwevende kop).

**Bekende gaten**
- Het live-eindpunt (vogels3 `LiveStateResource`) stuurt geen `opponent_logo`/`competition`;
  op het live-scherm daardoor initialen en geen bekerlabel. Toevoegen in vogels3.
- `PersonalStats` (spelersstats-sectie) nog zonder Glyphs; twee `TitleIcon`s (players en stats)
  samenvoegen; kleine knoppen in teams indelen/rad naar `AppButtonSize.sm`.
- Afwijkingen per scherm staan in de agentrapporten: o.a. "Meer"-tab zonder eigen foto, geen
  bewegingsjes per icoon, snippers stoppen na ±12 s, pushschakelaar kan niet zelf uit.
- Niemand heeft de app op een toestel gezien: een rondje op iOS en Android is nodig.
- `build_runner` nog niet gedraaid op de met de hand bijgewerkte freezed/json-bestanden.

## Gaten gedicht (4 december 2026)
- Jouw seizoen: het stadionprogramma staat sinds vogels3 PR #6 op `prod-deploy`; de app toont
  die pagina. Nieuw (vogels3 branch `wrapped-in-de-app`, nog niet gepusht): kanaal `AssistjeClose`
  (de pagina toont haar eigen ×, meldt `ready`, sluit met `close`) en `--app-inset-top` voor de
  statusbalk op Android. De app houdt haar eigen knop tot de pagina `ready` meldt.
- Live-stand (vogels3, zelfde branch): `competition` en `opponent_logo` in `LiveStateResource`.
- Eén `TitleIcon` in core (Daan op de Bankzitter bij een demoteam); spelersstats met Glyphs;
  kleine knoppen via `AppButtonSize.sm`; tab Meer met je eigen foto of initialen.
- CI controleert nu de codegen (`build_runner` + `git diff --exit-code`); de met de hand
  bijgewerkte bestanden kloppen. CI run 47302713704 groen.

**Bewust niet**: bewegingsjes per icoon (alleen het gedeelde sprongetje), eindeloze snippers bij
een jarige (stoppen na ±12 s), de pushschakelaar uitzetten vanuit de app (kan het OS niet).

## Opgegaan in stijl-kern (10 december 2026)
De opruimslice (klassieke tak weg) is gebouwd als slice 1 van `docs/slides/_archive/stijl-kern`. Deze
taak loopt daar verder; dit dossier kan naar `_archive/`.
