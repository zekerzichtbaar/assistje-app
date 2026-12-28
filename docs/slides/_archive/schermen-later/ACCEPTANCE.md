# Acceptatie — schermen-later

De code is klaar (8 schermen, niet gecommit; 2855 + 1198 tests groen; frisse review zonder bevindingen; app start in de simulator).
Wat hieronder staat, kan alleen jij doen. Details per scherm, bestandenlijsten en placeholder-keuzes staan in `PROGRESS.md`.

- [x] Dienstkaart: op 28-12 alsnog (a) vakje zoals de PDF (26 vakje, tikvlak 44; potlood en prullenbak weg; tik op kaart = Beurt bewerken). Het beeld `beelden/10/10-dienstkaart.png` toont nog (c).
- [ ] Bekijken in de simulator en toesteltest, met de Runtime-unverified-punten als checklist:
  - [ ] 6: lijst Instellingen, onderdeel openen en terug met onbewaarde wijziging; clubkleur openklappen.
  - [ ] 11: Meer-regel "Profiel, vakantie en blessure" met echte features; Profiel met Afwezig bovenaan.
  - [ ] 12: tandwiel → "Periode afsluiten en nieuwe beginnen", naamvenster met toetsenbord.
  - [ ] 13: radje is bij openen al gevuld met wie aanwezig is, en blijft gevuld na een draai; "Wis" bij eigen groepje.
  - [ ] 7: "Ik heb een bestand" openklappen in het echte venster; volgorde tegenstander/datum/tijd eerst.
  - [ ] 9: tik op "Uitslag" op een echte verbinding (geen laadindicator tijdens het ophalen).
  - [ ] 2: Goal → spelerslijst en Wissel → Eruit → Erin (sheets op elkaar); belknop als enige actie vóór de aftrap; delen
     vanuit ⋯ op de iPad; `integration_test/cup_shootout_test.dart` (toestel + backend).
  - [ ] 10: groen plusje in de balk naast bel/terugknop; Boetesoorten → Boetesoort bewerken → bevestiging (vensters op
     elkaar); dienstkaart indrukken terwijl je afvinkt; bevestiging boven "Beurt bewerken".
- [ ] Placeholder-keuzes uit de slices 1–6 nalopen (teksten, maten, iconen), en beslissen over committen per scherm
   (`git add -p` voor `*`-bestanden) en of `docs/slides/schermen-later/` in de repo mag.

## Om te weten
- Radje: Daan zie je nu pas na "Wissen", omdat het rad gevuld begint (nog aanwezig, minder vaak in beeld).
- Uitslag: geen laadindicator bij de eerste tik; op een trage verbinding voelt dat even stil.
- Meer kan "vakantie" noemen terwijl Profiel het niet toont (Meer kijkt alleen naar teaminstellingen).
- Voorgestelde periodenaam is het kwartaal; in december wordt dat "Q1 <volgend jaar>".
- Wedstrijd plannen: de website gebruikt nog de oude volgorde.

## Nagekomen op 28-12 (na de review)
- Dienstkaart: vakje (a) in plaats van de afvinkknop (`duties_screen.dart`, `test/features/duties/duties_screen_test.dart`).
- Opstelling: het aantal op de bank in een pilletje (`lineup_bench.dart`, key `lineup-bench-count`; `lineup_screen_test.dart`).
- Kleurkiezer: de rand van het kleurvlak ligt nu boven het verloop (`color_picker.dart`, `foregroundDecoration`).
- Clubkleur: hexveld en Voorbeeld-knop even hoog, ook met grote tekst (`team_tab.dart`, `IntrinsicHeight`).
- Checks daarna: format, analyze, `flutter test --exclude-tags a11y` en `--tags a11y` (1198) groen.
- Spelerskaart (Stats): titels ("On fire · IJzersterk") op een eigen regel onder de kop; naam en positie lijnen nu uit met de foto, geen losse punt meer achter de positie (`stats_player_card.dart`).
- Wedstrijdpagina: één speldje op de plaatsregel; met Route erachter draagt Route het speldje (`event_info_card.dart`). `agenda_b4.dart` niet aangeraakt.
- Checks daarna opnieuw groen (format, analyze, alle tests, 1198 a11y).
