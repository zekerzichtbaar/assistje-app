> **Completed (pending acceptance: 4 items, see ACCEPTANCE.md)**

# Onboarding met Daan: korter, soepel en native

## Goal
Een nieuwe trainer heeft nu zo'n 13 schermen nodig voordat er iets gebeurt, en
moet halverwege de app uit om een maillink te openen. Daar haken mensen af. We
brengen de trainer in 5 schermen van "Team aanmelden" naar "Aan de slag", met
Daan als gids en een code die je in de app invult. De speler komt sneller van
teamlink naar agenda. Alles moet soepel en zonder fouten werken, ook als je
tussendoor naar je mail gaat. Het moet voor iedereen begrijpelijk zijn, en
invulvelden moeten werken zoals je van een native iOS-/Android-app gewend bent.

Mockups (echte app-onderdelen gerenderd): `.mockups/onboarding-daan.html`
(lokaal, niet in git; script in `test/_proto/onboarding_proto_test.dart`).

## Scope
**Trainer**
- Aanmelden in 3 stappen: (1) sport-chips, club zoeken en teamnaam op één
  kaart; (2) naam, e-mail en de twee vinkjes; (3) trainingen (blijft zoals nu).
  De programmastap gaat uit de aanmelding.
- Na het aanmelden komt meteen het scherm "Code invullen" in de app, met het
  e-mailadres erbij. De link in de mail blijft werken als reserve, bijvoorbeeld
  op de laptop.
- Geen intro-carrousel meer (`/welkom`). Een nieuwe trainer landt na het inloggen
  direct op "Aan de slag". Stap 1 heeft de knoppen Deel in WhatsApp, Kopieer en
  QR. Stap 2 (wedstrijden) biedt het programma koppelen of laten invoeren aan.
- Daan vraagt om meldingen nadat de trainer de teamlink heeft gedeeld.
- Daan vraagt één keer "Hoe ken je Assistje?" op "Aan de slag" (keuzes zoals
  nu in de aanmelding) en stuurt het antwoord mee als bron.
- De uitleg uit de oude intro (boetes/taken, opstelling/live) wordt een Daan-tip
  die eenmalig verschijnt als je dat scherm voor het eerst opent.

**Speler**
- Rol en naam op één scherm: "Tik je naam aan", met eronder "Mijn naam staat er
  niet bij" en "Ik kijk alleen mee".
- "Ben jij …?" en de e-mailstap blijven, maar met Daan-tekst.
- Een speler met een bestaand account ("check je mail") komt ook met een code
  in het team, niet alleen ingelogd.
- Geen apart speler-intro-scherm meer. In de plaats komt een eenmalige Daan-tip
  in de agenda bij de eerste activiteit waarop je nog niet reageerde. Daan vraagt
  om meldingen na je eerste aanmelding.

- Ook het formulier "Andere sport" krijgt het native veldgedrag (focus,
  Volgende/Gereed, toetsenbord, autofill), zodat elke invulstap gelijk werkt.

**Kwaliteitseisen (gelden voor elk scherm in deze taak)**
- Even naar je mail en terug: de app onthoudt waar je was. Dat geldt ook als
  het systeem de app intussen heeft afgesloten (dan komt het codescherm terug
  met hetzelfde adres). Opent iemand toch de link uit de mail, dan loopt dat
  gewoon door naar dezelfde plek.
- Code invullen: autofill van de code uit Mail op iOS (`oneTimeCode`), plakken
  van "042 917" of "Code: 042917" werkt, na het 6e cijfer gaat hij vanzelf
  verder. Een knop "Open je mail" opent de mail-app. Opnieuw sturen kan met een
  zichtbare wachttijd.
- Focus en toetsenbord: het eerste veld van een stap krijgt focus. Volgende en
  Gereed op het toetsenbord gaan naar het volgende veld of de knop. Elk veld
  heeft het juiste toetsenbord (e-mail, cijfers, naam met hoofdletter) en de
  juiste autofill (naam, e-mail, code). Het actieve veld en de knop blijven
  boven het toetsenbord. Tik je ernaast, dan gaat het toetsenbord dicht. Bij een
  stapwissel springt de focus niet raar. Terug (Android-terug, swipe op iOS) is
  de vorige stap, en wat je invulde blijft staan.
- Fouten: geen rode schermen of technische meldingen. Daan zegt in gewone taal
  wat er is. Bij een serverfout ga je naar de stap met het foute veld, en dat
  veld krijgt focus. Valt de verbinding weg, dan blijft je invoer staan en kun
  je opnieuw proberen. Een foute of verlopen code: het veld wordt leeggemaakt,
  krijgt focus, en je kunt de code opnieuw laten sturen.
- Begrijpelijk: één vraag per stap, korte zinnen, geen vaktermen. VoiceOver/
  TalkBack lezen alles logisch voor. Op de grootste tekstgrootte (AX5) en op
  een iPhone SE past alles zonder overflow.

## Non-goals
- De web-aanmelding (PWA, `/aanmelden` in vogels3) blijft zoals hij is. Alleen
  de mail van een aanmelding vanuit de app verandert.
- Geen echte chat-UI voor Daan. We gebruiken de bestaande deur- en bordstijl
  met een Daan-notitie per stap.
- Geen wachtwoorden en geen login met Apple of Google.
- Geen nieuwe features buiten de onboarding.

## Key decisions & constraints
- App: werk op een nieuwe tak `onboarding-daan` vanaf `toeschouwers` (daar zit
  de laatste stand; `toeschouwers` is nog niet naar `main`).
- vogels3: een eigen tak vanaf `prod-deploy`. Kijk eerst of
  `toeschouwers-betalen` al in `prod-deploy` zit. Zet niets live zonder akkoord
  van de gebruiker. Een push naar `prod-deploy` deployt automatisch en draait
  `migrate --force`.
- De code komt uit de bestaande `MagicLoginService` (`withCode`), net als bij
  `POST /auth/request`. Inloggen gaat via `POST /auth/exchange` met e-mail en
  code. Dat bewijst ook het e-mailadres (`EmailClaim`). Geen nieuw auth-mechanisme.
- Daan en de kop (besluit gebruiker, 15-12-2026): alles wat Daan persoonlijk
  zegt ("Hoi", "Leuk, Valleivogels 3!", "Top, Joep!") staat in zijn wolkje,
  samen met de rest van zijn zin. De kop is alleen de vraag van de stap ("Hoe
  kom je er straks weer in?"). Staat de vraag al in het wolkje, dan geen kop.
- Bouw verder op de bestaande onderdelen: `DoorBoardScaffold`/`DoorBoardCard`,
  `SignupHeading` (met `daan:`), `SignupField`, `JoinBoardPanel`,
  `OnboardingStepRow`, `DaanBubble`, `showAppSheet(above:)`, `LoginCodeFormatter`.
- Code in het Engels; commentaar, docs en teksten in het Nederlands
  (`lib/l10n/app_nl.arb`, genereren met `dart run tool/l10n.dart`).
- `/welkom` en `PlayerIntroStore`/`OnboardingIntroStore` mogen weg of worden
  hergebruikt, maar oude routes en deeplinks mogen niet op een fout uitkomen.
  `/welkom` stuurt dan door naar `/onboarding`.
- Pushmeldingen vragen we via de bestaande `PushPrompt` (`shouldOffer`), en
  alleen als dit toestel er nog niets over besloten heeft.
- De repo is publiek: geen echte namen of e-mailadressen in tests, fixtures of
  docs.

## Preconditions & external dependencies
- Akkoord van de gebruiker om de vogels3-wijziging (code in de welkomstmail en
  een code voor het meedoen met een bestaand account) live te zetten. Dat moet
  vóór de app-release, anders ziet een trainer met de nieuwe app geen code.
- Een echte iPhone en Android-telefoon voor de eindtest. Mail-autofill en "Open
  je mail" zijn niet in de simulator te testen.
- Daarna een nieuwe app-versie (iOS + Android) via de bestaande release-route.

## Building blocks
- vogels3: `SignUpTeam` + `TeamWelcomeMail` (+ tekstversie) krijgen een code bij
  aanmelden via de API; `docs/api/v1/signup.md` wordt bijgewerkt; join-bevestiging
  krijgt een code-variant; Pest-tests.
- App, aanmelden: `signup_controller.dart` (stappen), `signup_screen.dart`,
  `signup_club_step.dart`, `signup_results.dart` (wordt het codescherm),
  `login_code_screen.dart` (gedeelde code-invoer), en de opslag van een lopende
  aanmelding (SharedPreferences) zodat je na het wisselen van app terugkomt.
- App, landing: router-regels (`introRedirect`, `playerIntroRedirect`),
  `onboarding_screen.dart`/`onboarding_step_row.dart` (deelknoppen in stap 1),
  het meldingenmoment na het delen, Daan-tips bij het eerste bezoek aan boetes
  en opstelling.
- App, speler: `join_screen.dart` (rol + naam samen, Daan-teksten, code bij
  bestaand account), Daan-tip in de agenda en het meldingenmoment na de eerste
  aanmelding.
- Tests: widgettests per flow, inclusief app-wissel en terugkomen, focus en
  toetsenbordacties, en foutpaden. De nieuwe schermen in de HIG-audit (SE + Pro
  Max, 1× en AX5). De API-contracttest.

## Definition of Done
- [x] Aanmelden als trainer heeft precies 3 stappen (sport/club/team, jij,
      trainingen); de programmastap staat niet meer in `signupSteps`.
- [x] Na verzenden toont de app het codescherm met het adres; een geldige code
      logt in en landt op `/onboarding` van het nieuwe team (widgettest).
- [x] Een lopende aanmelding overleeft het wegschakelen en terugkomen, en ook
      een herstart van de app: het codescherm komt terug met hetzelfde adres
      (widgettest met opgeslagen staat).
- [x] De link uit de mail werkt nog en komt op dezelfde plek uit (widgettest).
- [x] De code-invoer: `oneTimeCode`-autofill, plakken met spaties of tekst,
      vanzelf verder na 6 cijfers, een foute code maakt het veld leeg en geeft
      het focus, opnieuw sturen met wachttijd (widgettests).
- [x] Elke invulstap: eerste veld heeft focus, Volgende/Gereed verplaatst focus
      of verstuurt, juiste `keyboardType`/`autofillHints`/`textInputAction`
      (widgettests op de velden).
- [x] Een 422 brengt je naar de juiste stap en geeft het foute veld focus. Een
      netwerkfout laat de invoer staan. Er staat geen rode foutbalk of
      technische tekst in beeld (widgettests).
- [x] vogels3: de welkomstmail bij aanmelden via de API bevat een 6-cijferige
      code die met `POST /auth/exchange` werkt; het web blijft hetzelfde
      (Pest-tests); `docs/api/v1/signup.md` bijgewerkt.
- [x] Een speler met een bestaand account komt met een code in het team, niet
      alleen ingelogd (vogels3 + app, tests).
- [x] `/welkom` toont geen carrousel meer en stuurt door naar `/onboarding`.
      Een nieuwe trainer landt na het inloggen op `/onboarding`. Stap 1 heeft
      Deel in WhatsApp, Kopieer en QR (widgettests).
- [x] Na het delen van de teamlink (trainer) en na de eerste aanmelding (speler)
      vraagt Daan om meldingen, alleen als `PushPrompt.shouldOffer` (widgettests).
- [x] De speler kiest naam of "Ik kijk alleen mee" op één scherm. Er is geen
      apart speler-intro-scherm meer, wel een eenmalige Daan-tip in de agenda
      (widgettests).
- [x] "Hoe ken je Assistje?": Daan vraagt het één keer op "Aan de slag" en de
      app stuurt het naar het nieuwe vogels3-endpoint (Pest + widgettests,
      `docs/api/v1` bijgewerkt, API-contracttest groen).
- [x] Eenmalige Daan-tip bij het eerste bezoek aan boetes en opstelling (widgettests).
- [x] De nieuwe en gewijzigde schermen staan in de HIG-audit en slagen (SE en
      Pro Max, 1× en AX5, licht). (Slice 9 vulde de gewijzigde schermen aan na de
      review bij `/complete`.)
- [x] `dart analyze lib test` is schoon; `flutter test --exclude-tags a11y` en
      `--tags a11y` zijn groen; de API-contracttest is groen.
- [x] `test/_proto/` is verwijderd.
- [ ] Eindtest op een echte iPhone: aanmelden, naar Mail, code via autofill
      of plakken, terug, en landen op Aan de slag zonder haperingen.
      `[user-gated]`
- [ ] Hetzelfde op een echte Android-telefoon, met Gmail. `[user-gated]`
- [ ] vogels3-wijziging live gezet na akkoord. `[user-gated]`

## Open questions
- Besloten 15-12-2026: "Hoe ken je Assistje?" gaat uit de aanmelding; Daan vraagt
  het één keer op "Aan de slag" (en stuurt het dan als `attribution` mee). Tot
  die vraag er is gaat er geen gekozen bron mee; Android houdt de Play Install
  Referrer.
- Besloten 15-12-2026: vogels3 krijgt een klein nieuw endpoint om de bron na
  het aanmelden op te slaan (zelfde velden/keuzes als `attribution` bij
  `POST /signup`, alleen de trainer van het team, één keer). Daan vraagt het op
  "Aan de slag". Gaat mee met de andere vogels3-wijziging (zelfde tak
  `onboarding-daan`, niet live zonder akkoord).
- Besloten 15-12-2026: een nieuwe club (naam + logo) blijft een subscherm
  binnen stap 1.
- "Open je mail" op Android: opgelost in slice 1 (eigen koppeling in
  `MainActivity`).
