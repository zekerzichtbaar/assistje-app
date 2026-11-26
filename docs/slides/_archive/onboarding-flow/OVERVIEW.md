> Completed (pending acceptance: 4 items, see ACCEPTANCE.md)

# Onboarding-flow voor trainers en spelers

## Goal
Nieuwe teams haken af na het activeren: de trainer landt kaal op de agenda, de
"Aan de slag"-checklist zit verstopt in het menu en het uitnodigen van het team
(de teamlink) moet hij zelf vinden. We geven de trainer direct na het activeren
een korte, overslaanbare intro van 3 stappen die begint met het team uitnodigen
via WhatsApp en daarna de highlights laat zien. Spelers die via de teamlink
binnenkomen krijgen een eigen mini-intro. Zo komt het team snel binnen en
weet iedereen wat de app kan.

## Scope
- **Trainer-intro** (schermvullend, automatisch na de eerste login van een trainer
  van een team dat nog onboarding nodig heeft, `onboarding_open` / `needsOnboarding`):
  1. **Nodig je team uit**: hoofdknop "Deel in WhatsApp" (deelmenu met het bestaande
     `pmTlInviteMessage` + teamlink), daarnaast kopiëren en QR. Laat zien *hoe*
     ("plak hem in de groepsapp van je team"). Overslaanbaar.
  2. **Boetes & taken**: highlight-kaart (boetepot, taken/rijbeurten automatisch verdeeld).
  3. **Opstelling & live**: highlight-kaart, met als afsluiting een uitleg over
     meldingen en de OS-vraag voor pushtoestemming.
  - "Later"/overslaan staat altijd in beeld; elke stap heeft een duidelijke volgende-knop.
- **Voortgangskaart op de agenda/home** voor de trainer zolang de onboarding open is
  ("Nog N stappen", met de eerstvolgende actie, bijv. team uitnodigen of het
  programma laten invoeren). Hij leidt naar het bestaande "Aan de slag"-scherm.
- **Speler-intro** (na het joinen via een teamlink of uitnodiging, eenmalig): 2 schermen.
  Zo meld je je aan/af voor trainingen en wedstrijden, en daarna meldingen aanzetten
  (uitleg eerst, dan de OS-vraag).
- **Pushtoestemming uitstellen**: de OS-vraag komt niet meer koud direct na het
  inloggen, maar pas in de intro (of later bij een logisch moment voor wie de intro
  overslaat).

## Non-goals
- Geen backend-/PWA-wijzigingen in deze taak (eerst de app). Alleen bestaande
  endpoints: onboarding (`GET/complete`), teamlink, `schedule_request`, `/me`.
- De signup-wizard (training toevoegen + team aanmaken) blijft zoals hij is.
- Uitnodigen is niet verplicht: geen blokkade.
- Geen nieuwe features achter de highlights; de kaarten tonen bestaande functies.
- Geen A/B-tests of analytics-infrastructuur.

## Key decisions & constraints
- Bestaande bouwstenen hergebruiken: `ShareService` (deelmenu/kopiëren),
  `teamLinkControllerProvider` + `pmTlInviteMessage`/`pmTlInviteSubject`,
  het teamlink-QR-component, `OnboardingController`/`OnboardingScreen`
  (het menu-item blijft bestaan).
- "Intro gezien" lokaal bijhouden per gebruiker+team met `SharedPreferences`
  (`sharedPreferencesProvider`, patroon zoals `core/store/review_prompt.dart`).
  De trainer-intro afronden/overslaan zet de onboarding niet op voltooid: de
  checklist en de voortgangskaart blijven tot de trainer "Naar de app" doet of
  alle stappen klaar zijn.
- Demo-teams (`team.isDemo`) krijgen geen intro en geen deelknop.
- Pushtoestemming: de `requestPermission`-aanroep in `core/push/push_controller.dart`
  wordt pas gedaan na een uitleg in de app. Al gegeven of geweigerde toestemming
  respecteren; het registreren van het token blijft werken voor wie al toestemming gaf.
- Teksten in het Nederlands via ARB (`lib/l10n/arb/onboarding_nl.arb`), in de bestaande
  toon (kort, "je/jullie"). Icons via Phosphor, kleuren via `AssistjeTokens`.
- Tests in de stijl van `test/features/onboarding/*` (widget-tests met fixtures),
  geen Playwright.

## Preconditions & external dependencies
- Geen. (Echte WhatsApp-deling en de iOS-pushvraag op een toestel controleert de
  gebruiker zelf, zie de user-gated items.)

## Building blocks
- Intro-shell: schermvullende pager met stappenindicator, "Later" en volgende-knop
- Uitnodig-stap (deelmenu/WhatsApp, kopiëren, QR, uitleg, teamlink ophalen of aanmaken)
- Highlight-kaarten (boetes & taken, opstelling & live)
- Meldingen-stap: uitleg vooraf + uitgestelde OS-vraag (push_controller aanpassen)
- "Gezien"-opslag + router-/startlogica die de intro eenmalig toont (trainer vs speler)
- Voortgangskaart op de agenda
- Speler-intro (2 schermen)
- l10n-teksten + widget-tests

## Definition of Done
- [x] Trainer ziet de intro direct na activeren
  GIVEN een trainer van een nieuw team (onboarding open, intro nog niet gezien), WHEN hij voor het eerst inlogt, THEN opent de intro op stap 1 "Nodig je team uit" in plaats van de kale agenda
- [x] Team uitnodigen via WhatsApp vanuit stap 1
  GIVEN stap 1, WHEN de trainer op "Deel in WhatsApp" tikt, THEN opent het deelmenu met het teamlinkbericht inclusief de werkende link; kopiëren en QR zijn ook bereikbaar
- [x] Elke stap is overslaanbaar
  GIVEN welke stap dan ook, WHEN de trainer op "Later" tikt, THEN komt hij op de agenda en verschijnt de intro niet opnieuw bij de volgende start
- [x] Highlights boetes & taken en opstelling & live
  GIVEN de intro, WHEN de trainer doorbladert, THEN ziet hij stap 2 (boetes & taken) en stap 3 (opstelling & live) met een korte uitleg en beeld
- [x] Pushvraag pas na uitleg
  GIVEN een nieuwe gebruiker zonder pushbeslissing, WHEN hij inlogt, THEN verschijnt de OS-vraag niet direct, maar pas nadat hij in de intro op "Meldingen aanzetten" tikt
- [x] Bestaande pushtoestemming blijft werken
  GIVEN een gebruiker die al toestemming gaf, WHEN hij de app start, THEN wordt zijn token zoals nu geregistreerd zonder extra vraag
- [x] Voortgangskaart op de agenda
  GIVEN een trainer met open onboarding na de intro, WHEN hij de agenda opent, THEN staat bovenaan een kaart "Nog N stappen" met de volgende actie; tikken opent "Aan de slag"; na afronden verdwijnt hij
- [x] Speler-intro na joinen
  GIVEN een speler die net via de teamlink lid werd, WHEN hij in de app komt, THEN ziet hij eenmalig 2 schermen (aan/afmelden, meldingen aanzetten) en daarna de agenda
- [x] Geen intro voor demo of bestaande teams
  GIVEN een demo-team of een team met `needsOnboarding = false`, WHEN de trainer inlogt, THEN verschijnt er geen intro of voortgangskaart
- [x] Tests en analyse groen
  GIVEN de codebase, WHEN `flutter analyze` en `flutter test` draaien, THEN zijn ze groen, met widget-tests voor intro, voortgangskaart en speler-intro
- [ ] Echt delen in WhatsApp op een toestel `[user-gated]`
  GIVEN een TestFlight-build, WHEN de trainer in stap 1 deelt naar een WhatsApp-groep, THEN komt het bericht met een werkende link aan en kan een speler zich ermee aanmelden
- [ ] iOS-pushvraag op het juiste moment `[user-gated]`
  GIVEN een verse installatie op een iPhone, WHEN je je aanmeldt en de intro doorloopt, THEN verschijnt de iOS-meldingenvraag pas bij de meldingen-stap

## Open questions
- Beeld voor de highlight-kaarten: illustraties/Phosphor-icons (default) of echte
  screenshots van de app? Default: icons en een gestileerde mini-preview; kan later.
- Wanneer krijgt iemand die de intro overslaat de pushvraag alsnog? Default: bij de
  eerste keer dat hij zich aan- of afmeldt voor een event.
