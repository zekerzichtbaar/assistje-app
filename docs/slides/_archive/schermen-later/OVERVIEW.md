> **Completed** (pending acceptance: 3 items, see ACCEPTANCE.md) — 28-12-2026


# schermen-later — de overige schermvoorstellen uit deel 2 van de vormgevings-PDF

## Goal
Op 27-12-2026 is het eindpakket van een collega verwerkt (archief: `docs/slides/_archive/eindpakket/`). Van deel 2 van
`/Users/patrickvansetten/Downloads/assistje-eindpakket/5-vormgeving/vormgeving-assistje.pdf` zijn toen alleen de schermen 1, 3, 4, 5
en 8 gebouwd. De gebruiker wil nu **ook de rest**: schermen **2, 6, 7, 9, 10, 11, 12 en 13**. Eindstand: alle acht gebouwd in de werkboom
van `app-improvements`, elk met voor/na-beeld en groene tests, niet gecommit.

Antwoord de gebruiker in het Nederlands.

## Scope (in de volgorde van de slices)
Bron: PDF deel 2 (`pdftotext -layout`; "2. Live", "6. Instellingen", tabel "7 tot en met 13"). Details per scherm in
`5-vormgeving/details/` (`wedstrijddag.md`, `agenda-wedstrijd.md`, `navigatie-onboarding.md`, `geld-taken-stijl.md`,
`lijsten-kaarten.md`, `vensters-tekst.md`, `knoppen-iconen.md`). Vindplaatsen (27-12, regelnummers kunnen verschoven zijn) staan in
`_archive/eindpakket/PROGRESS.md` regel ~239 ("Schermen").
- **6 Instellingen: een gewone lijst.** Vijf rijen met één regel uitleg en een pijltje (`StickerChevron`): Team (naam, logo,
  clubkleur, vaste opstelling), Deadlines, Functies, Diensten, Seizoenen. De kleurkiezer opent pas als je op de kleur tikt.
  Vindplaatsen: `settings_view.dart:199`, `team_tab.dart:303`.
- **11 Profiel:** vakantie en blessure bovenaan in Profiel, en genoemd in Meer (`more_screen.dart:65`). E-mailadres verdwijnt uit Meer.
- **12 Boetepot:** periode afsluiten op één plek, achter het tandwiel (`fines_screen.dart:541`), niet meer boven "Boete uitdelen".
- **13 Radje:** begint met wie er aanwezig is (`wheel_controller.dart:14`); met een eigen groepje begin je met "Wis".
- **7 Wedstrijd plannen:** tegenstander, datum en tijd eerst; een bestand inlezen achter één tik; "Dry-run" verdwijnt als woord.
- **9 Uitslag:** meteen invullen, zonder tussenscherm (`event_actions.dart:110`). Het oude scherm blijft voor oude links en volleybal.
- **2 Live: alleen wat je nu nodig hebt.** Goal, Tegen, Wissel en Overige direct op het scherm. Delen, meldingen, klok gelijkzetten en
  beëindigen achter ⋯; in het laatste deel staat Beëindigen wel in beeld; kijkers houden Delen en Meldingen. Vindplaatsen:
  `live_view.dart:532`, `live_clock_controls.dart:570`, `live_scoreboard.dart:448`, `live_add_event_sheet.dart:543`.
- **10 Toevoegen, wijzigen en verwijderen overal op dezelfde manier**; bij Diensten een vakje in plaats van drie knoppen per beurt.
  Raakt veel schermen. **Botst met `_AssignmentSticker` (de dienstkaart "Jouw beurten" uit `main`, eigen werk van de gebruiker)**: zie
  Key decisions.

## Non-goals
- Niets committen, pushen of deployen; geen release. Geen nieuwe pakketten.
- Geen andere PDF-punten opnieuw openen; wat in het eindpakket gebouwd is, blijft zoals het is.
- `env/prod.json`: de simulator mag ermee draaien om te kijken, maar tik niets aan dat echte data wijzigt.

## Key decisions & constraints
- **Bewuste vormgeving van de gebruiker:** het wedstrijdveld per sport, logo's en bordje op de middellijn (`agenda_b4.dart`,
  `event_match_hero.dart`, B4MatchField) en de effen achtergrond zonder strepen blijven onaangeroerd. **Bij Live (2):** de vorm van het
  scorebord (`live_scoreboard.dart`: logo's, stand, klok, schaduw) blijft; alleen de knoppen en het menu verhuizen. Moet het scorebord
  zelf anders, stop dan met `needs_input`.
- **Daan nergens weghalen** (wel verplaatsen of kleiner, als het voorstel dat vraagt).
- **Scherm 10 bij Diensten:** de dienstkaart "Jouw beurten" (`_AssignmentSticker`) is recent werk van de gebruiker. Bouw eerst het
  algemene deel (één manier van toevoegen/wijzigen/verwijderen). Voor het vakje op de dienstkaart: maak een voor-beeld en een schets
  of na-beeld, en eindig met `needs_input` en opties (bv. (a) vakje zoals de PDF, (b) huidige knoppen houden, (c) tussenvorm) voordat
  je `_AssignmentSticker` verandert.
- Bouwstenen uit het eindpakket gebruiken (zie de `## Current state` van `_archive/eindpakket/PROGRESS.md`): `StickerChevron` als enig
  rijpijltje, `DangerButton`/rode prullenbak voor weghalen, `showAppSheet` + `OptionCard`/`OptionRow` om te kiezen, `SectionCard` voor
  kopjes boven de kaart, `dateLabel`/`dateTimeLabel`, `YouTag`, `AppAvatar` zonder `background`.
- **Commits per punt mogelijk houden:** de werkboom heeft al ~196 open wijzigingen uit het eindpakket. Noteer per scherm de bestanden,
  en markeer met `*` welke al een open wijziging hadden (dan `git add -p`).
- Per scherm een voor- en na-beeld via het HIG-harnas (werkwijze zoals in de slices 5–9 van het eindpakket: eerst voor-beelden van de
  huidige werkboom met een tijdelijke `test/a11y/scratch_*_test.dart`, die daarna weer weg). Beelden in
  `docs/slides/schermen-later/beelden/<scherm>/`, losse beelden in `.../los/`. Controleer smal (360) en grote tekst (ax5).
- **Appchecks (CI-volgorde):** `export PATH=$HOME/development/flutter/bin:$PATH`; `dart tool/l10n.dart --no-gen`, `flutter pub get`,
  `dart run tool/l10n.dart`, `dart format --output=none --set-exit-if-changed lib test tool integration_test`, `flutter analyze`,
  `flutter test --exclude-tags a11y` (~3 min), `flutter test --tags a11y` (~2 min). `flutter pub get` kan `pubspec.lock` wijzigen:
  dan `git checkout pubspec.lock`. Onder zsh: `${pipestatus[1]}`, niet `${PIPESTATUS}`.
- Nieuwe teksten in de arb-bestanden (`lib/l10n/arb/*_nl.arb`), daarna `dart run tool/l10n.dart`. Neutrale, korte Nederlandse teksten.

## Preconditions & external dependencies
- Besluit van de gebruiker over het vakje op de dienstkaart (scherm 10).
- Flutter in `~/development/flutter`; simulator iPhone 18 Pro (`C42CDF2A-F7B6-4E3C-A373-2997C72D1F4C`) optioneel om te kijken.

## Building blocks
`lib/features/settings/`, `lib/core/shell/more_screen.dart`, `lib/features/profile/`, `lib/features/fines/`, `lib/features/wheel/`,
`lib/features/event/` (plannen, uitslag, `event_actions.dart`), `lib/features/live/`, `lib/features/duties/`, `lib/core/widgets/`.

## Definition of Done
- [x] Scherm 6 Instellingen gebouwd, met voor/na-beeld en tests
- [x] Schermen 11, 12 en 13 gebouwd, elk met voor/na-beeld en tests
- [x] Schermen 7 en 9 gebouwd, elk met voor/na-beeld en tests
- [x] Scherm 2 Live gebouwd zonder de vorm van het scorebord te veranderen, met voor/na-beeld en tests
- [x] Scherm 10 gebouwd (algemeen deel), en het vakje op de dienstkaart volgens het besluit van de gebruiker `[user-gated]`
- [x] Matchday-veld, logo's/bordje en effen achtergrond ongemoeid; Daan nergens weggehaald
- [x] Per scherm een bestandenlijst in PROGRESS.md (met `*` voor bestanden met eerdere open wijzigingen)
- [x] l10n, format, analyze, `flutter test --exclude-tags a11y` en `--tags a11y` groen op de hele werkboom
- [x] Niets gecommit of gepusht
- [ ] Bekijken in de simulator en toesteltest `[user-gated]`

## Open questions
- Scherm 10, dienstkaart: vakje of huidige knoppen (wordt in de slice voorgelegd).
