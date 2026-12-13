# Acceptatie — stijl-kern

De code is af en gecontroleerd (13 december 2026): `flutter analyze` schoon, format schoon, volledige `flutter test` 2706 groen en 34
overgeslagen. Een onafhankelijke eindreview vond drie gaten; die zijn hersteld in slice 36. Wat hieronder staat kan alleen jij doen.

Starten: `export PATH=$HOME/development/flutter/bin:$PATH`, dan
`flutter run -d "iPhone 18 Pro" --dart-define-from-file=env/prod.json`. Dat is de **echte server**: wat je invult, ziet je team.

## 1. Licht: de schermen naast de borden `[user-gated]`
De borden staan in `ontwerp/*.dc.html` (open ze in de browser).
- [ ] Agenda, Wedstrijd (live), Ranglijst, Stats, Poule, Opstelling, Boetepot, Diensten, Meldingen, Afmelden, Profiel, Inloggen.
  - Goed: crème met vaste maaibanen, inktranden, harde schaduw onder alles waar je op kunt tikken.
- [ ] Schermen zonder bord: wedstrijddetail, team en spelerpagina, aanwezigheid, verslag, rad, Spaarpot, Wrapped, Afspraken, Feedback,
  Berichten, Programma met de import-sheet, instellingen, seizoenen, aanmelden en de intro's.
- [ ] Zijn de maaibanen op formulieren en instellingen niet te druk?

## 2. Donker `[user-gated]`
- [ ] Zet het thema op donker en loop Agenda, Ranking, Profiel en een formulier langs.
  - Goed: hetzelfde als vóór deze taak. De bewuste verschillen staan in `OVERVIEW.md` bij "Donker thema ongewijzigd".

## 3. Aanraken en bewegen (alleen in tests gedraaid) `[user-gated]`
- [ ] Live, bij een testwedstrijd: snel achter elkaar op Raak en Mis tikken, het toetsenbord in de kloksheets, de lopende klok.
- [ ] Programma: datum- en tijdkiezer, terugscrollen naar Daan bij een fout, een bestand kiezen in de import-sheet.
- [ ] Lange sheets: de schaduw rechts blijft heel tijdens het scrollen.
- [ ] Schakelaars: het bolletje staat in het midden.

## 4. VoiceOver `[user-gated]`
- [ ] Meldingenbel, een filter op Stats en een speler op het podium van Ranking: kiezen en dubbeltikken opent ze.
- [ ] De tabbalk, de aanwezigheidsrondjes in de agenda en de plusknop: ook te bedienen met dubbeltik.
- [ ] Bij de toeschouwers en beheerders is elke verwijderknop los te kiezen.

## 5. Android `[user-gated]`
- [ ] Nog niets van deze stijl is op Android bekeken. Loop minstens Agenda, Live en een sheet met toetsenbord na.

## 6. Keuzes voor jou
- [x] Keuzepillen: omgedraaid op 13 december. Gekozen is plat, de rest heeft schaduw 2.
- [x] Wedstrijddetail: de gekozen knop is plat (aanwezigheid, stemming, carpool), net als elders. Ook de ploegkeuze in de scout-sheet.
- [x] `attendance_status_sheet.dart` is weg, met zijn drie teksten.
- [x] Knoppen van vóór deze taak die een schermlezer las maar niet kon activeren: hersteld op 13 december, zie "Na de afronding" in
  `PROGRESS.md`.
- [x] "Annuleren" in de bevestigsheet staat nu in Figtree (ook "opnieuw sturen" op Profiel en "kopiëren" in de agendasheet).
- [ ] Smaakkeuzes zonder bord staan per slice in `PROGRESS.md` onder "Placeholder choices": kleuren, Daans teksten, sheettitel 20.
