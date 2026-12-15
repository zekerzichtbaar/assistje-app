# Acceptatie — onboarding-daan

De code is af: alle automatisch toetsbare DoD-punten zijn gehaald (analyze schoon,
`flutter test` 2369 + a11y 724 groen, ook na de fixes uit de code review, API-contract groen, Pest van de geraakte delen
groen). Wat hieronder staat kan alleen jij afronden. Volgorde: eerst 1, daarna 2 en 3,
pas dan de release.

Niets is gecommit. App: tak `onboarding-daan`. vogels3: tak `onboarding-daan`, met de
upstream bewust los, zodat een kale `git push` nooit `prod-deploy` raakt.

## 1. vogels3 live zetten (na jouw akkoord)
Zonder deze stap ziet een trainer met de nieuwe app geen code in de mail. Een speler met
een bestaand account kan dan niet meedoen met een code, en de bronvraag geeft een 404
(die de app stil laat vallen).
- [ ] Review en commit in `~/Sites/vogels3` (28 bestanden plus
      `app/Actions/Onboarding/RecordAttribution.php`). Merge naar `prod-deploy` en push.
      Die push deployt automatisch en draait `migrate --force`. Er zitten geen migraties
      in deze wijziging, maar check dat wel even.
- [ ] Controle: `POST https://<api>/api/v1/teams/{team}/onboarding/attribution` als
      trainer geeft `200 {"saved": …}`. Een aanmelding via de app geeft een welkomstmail
      met de regel "Zit je in de app? Typ daar deze code in:" en 6 cijfers. Een aanmelding
      via het web geeft géén code.
- Let op (staat er al, niet door deze taak): `tests/Feature/Api/V1/ProfileTest` ›
  "demo-account" faalt lokaal. Het antwoord bevat dan de debug-trace, door de
  debug-instelling van de omgeving. Kijk even of dat in CI ook zo is voordat je merget.

## 2. Eindtest op een echte iPhone (build via `testflight.yml` of `flutter run` op toestel)
- [ ] **Aanmelden als trainer:** stap 1 (sport, club, team), stap 2 (naam, e-mail),
      stap 3 (trainingen). Controleer bij elke stap:
      - het eerste veld heeft focus;
      - Volgende en Gereed springen naar het volgende veld of de knop;
      - het toetsenbord past bij het veld (e-mail, naam met hoofdletter);
      - tik je ernaast, dan gaat het toetsenbord dicht.
- [ ] **Na verzenden:** het codescherm toont jouw adres. Tik "Open je mail": de Mail-app
      opent. Ga terug: het codescherm staat er nog, met hetzelfde adres. Veeg de app
      weg en open hem opnieuw: het codescherm komt terug.
- [ ] **Code invoeren:** via de autofill-suggestie boven het toetsenbord, of door
      "Code: 042917" te plakken. Na 6 cijfers ga je vanzelf verder en land je op "Aan de
      slag" van het nieuwe team, zonder haperingen. Een foute code maakt het veld leeg
      en geeft het focus. "Stuur opnieuw" toont een wachttijd.
- [ ] **"Aan de slag":**
      - Deel in WhatsApp, Kopieer en QR werken;
      - na het delen vraagt Daan om meldingen;
      - "Hoe ken je Assistje?" verschijnt één keer en is weg na een keuze of overslaan,
        ook na een herstart.
- [ ] **Eerste bezoek aan Boetepot en opstelling:** Daan geeft één tip. "Begrepen"
      sluit hem blijvend.
- [ ] **iPhone SE (of de simulator):** de dagknoppen bij de trainingen staan in twee
      rijen (ma–do, vr–zo gecentreerd) en zien er netjes uit. Op een gewone iPhone is
      het één rij.
- [ ] **Speler:** open een teamlink en kies "Tik je naam aan" of "Ik kijk alleen mee".
      Met een adres dat al een account heeft krijg je het codescherm, en na de code sta
      je in het team en zie je de agenda met Daans tip. Na je eerste aanmelding vraagt
      Daan om meldingen.
- [ ] **Licht/donker en de grootste tekstgrootte (AX5):** check minstens het codescherm,
      "Aan de slag" en de tips op overflow.
- [ ] **"Andere sport"** (stap 1, laatste chip): focus, Volgende/Gereed, toetsenbord en
      autofill werken.

## 3. Eindtest op een echte Android-telefoon met Gmail (build via `ci.yml`)
- [ ] Dezelfde trainerflow als bij 2. "Open je mail" opent Gmail (dat loopt via het
      eigen kanaal in `MainActivity`). Terug met de Android-terugknop gaat naar de vorige
      stap, en je invoer blijft staan.
- [ ] De code plakken uit Gmail werkt, en ook de code invoeren na het wegvegen van de
      app.
- [ ] Een install via een Play Store-link met `utm_source`: Daan vraagt "Hoe ken je
      Assistje?" dan niet.

## 4. Teksten nakijken (voorlopige keuzes van de bouwers)
- [ ] Codescherm: `signupCodeDaan`, `loginCodeResendIn` ("Nieuwe code over {seconds} s")
      en `loginCodeOpenMail` ("Open je mail"). Mailregel: "Zit je in de app? Typ daar deze
      code in:".
- [ ] Aanmelden: `signupTeamTitle` ("Voor welk team ben jij trainer?"),
      `signupDaanClubPicked` en `signupDaanYouTeam`.
- [ ] "Aan de slag": `onboardingDaanTeam` en `onboardingDaanSchedule`. Bronvraag:
      "Mag ik nog één ding vragen? Hoe ken je Assistje?", "Sla deze vraag over" en "Dank
      je! Zo weten we hoe trainers ons vinden."
- [ ] Meedoen: `joinDaanWelcome`, `joinPickTitle` ("Tik je naam aan"), `joinCodeTitle`
      ("Wat is de code uit je mail?") en `joinCodeDaan`.
- [ ] Tips:
      - boetes: "Wie heeft er nog een boete open?";
      - opstelling: "Hier zet je je opstelling neer.";
      - knop: "Begrepen".

De volledige lijst per slice staat onder "Placeholder choices" in `PROGRESS.md`. Alle
teksten staan in `lib/l10n/arb/*_nl.arb`. Genereer daarna met `dart run tool/l10n.dart`.

Daarna: een nieuwe app-versie (iOS en Android) via de bestaande release-route. Houd
rekening met de wachtrij rond 1.0.10.
