# Progress — onboarding-flow

## Current state
Slices done: 1 (trainer-intro), 2 (pushtoestemming uitstellen), 3 (voortgangskaart), 4 (speler-intro). Definition of Done gehaald op de twee user-gated toestelchecks na.

Invariants in force:
- Trainer-intro = route `AppRoutes.intro` (`/welkom`), via `introRedirect` alleen op precies `/agenda` als `OnboardingIntroStore.shouldShow` (trainer, `onboardingOpen`, geen demo, niet gezien). Gezien = `onboarding.intro_seen.<userId>.<teamId>`; de onboarding zelf wordt NIET afgerond.
- Speler-intro = route `AppRoutes.playerIntro` (`/welkom-speler`), via `playerIntroRedirect` (na `introRedirect`, ook alleen op `/agenda`). `PlayerIntroStore`: `JoinFlow._signIn` zet na elke geslaagde join (teamlink `JoinSignedIn`, bevestigmail, uitnodiging) `onboarding.player_intro_pending.<u>.<t>`; verlaten zet `..._seen.<u>.<t>` en wist pending. Alleen rol `player` op een niet-demo-team (`appliesTo`; ook `canVisit`). Al-lid/409 en een gewone login zetten niets.
- Beide intro's delen `IntroFrame` (`widgets/intro_frame.dart`: streepjes, `intro-later`, `intro-pages`, `intro-next`/`intro-push-enable`, PopScope = Later) en `nextIntroPage`. Schermkeys: `intro-screen` / `player-intro-screen`.
- Speler-intro: stap `player-intro-step-rsvp`, plus `player-intro-step-push` (IntroNotificationsStep) alleen als `PushPrompt.shouldOffer()`; anders één scherm zonder streepjes met "Naar de app". Hoofdknop laadt tot die check klaar is.
- Push: `PushController._activate` vraagt nooit; alleen bij `granted` meteen token aanmelden. De OS-vraag uitsluitend via `PushPrompt.ask()` → `PushController.requestPermission()`. `PushPrompt.shouldOffer`: push geconfigureerd, ingelogd, geen demo, `undecided`, per toestel nog niet gevraagd (`push.permission_asked`). Na de eerste geslaagde RSVP: `offerPushAfterRsvp` (sheet).
- Voortgangskaart (`OnboardingProgressCard`) bovenaan de agenda alleen voor trainer + `onboardingOpen` + geen demo; laden/fout/`allDone` = niets; tik → `/onboarding`.
- Tests: `pumpSignedIn` zet de trainer-intro op gezien (`introSeenPrefs`); `playerIntroSeenPrefs` bestaat voor tests die na een join op de agenda willen landen (join_screens_test). Push in widget-tests: override `pushMessagingProvider` (FakePushMessaging), `localNotifierProvider`, `deviceRepositoryProvider` + route `POST /devices`.
- E2E (`integration_test/support/app.dart`) zet push uit en tikt `intro-later` als een intro verschijnt.

Key files:
- `lib/features/onboarding/application/onboarding_intro.dart`, `player_intro.dart` — stores + redirects
- `lib/features/onboarding/presentation/onboarding_intro_screen.dart`, `player_intro_screen.dart`
- `lib/features/onboarding/presentation/widgets/intro_frame.dart`, `intro_highlight.dart`, `intro_invite_step.dart`, `intro_notifications.dart`, `onboarding_progress_card.dart`
- `lib/features/join/application/join_controller.dart` (`_markJoined`), `lib/core/router/app_router.dart`, `app_routes.dart`, `lib/core/shell/nav_items.dart` (`canVisit`)
- `lib/core/push/push_controller.dart`, `push_prompt.dart`; ARB `lib/l10n/arb/onboarding_nl.arb` (`intro*`, `playerIntro*`), `push_nl.arb` — daarna `dart run tool/l10n.dart`
- Tests: `test/features/onboarding/{onboarding_intro,push_prompt,onboarding_progress_card,player_intro}_test.dart`, `test/core/push/push_controller_test.dart`

## Slice: 1 — trainer-intro met werkende uitnodig-stap
Shipped:
- Schermvullende trainer-intro van 3 stappen (Nodig je team uit / Boetes en taken / Opstelling en live) met stappenindicator, altijd "Later", "Volgende" en op de laatste stap "Naar de app".
- Stap 1: "Deel in WhatsApp" (systeemdeelmenu met het bestaande teamlinkbericht + URL, iPad-anker op de knop), Kopieer, QR-code-sheet, uitleg "Zo werkt het", en afhandeling van geen/verlopen/ingetrokken link (aanmaken) en laadfouten (opnieuw).
- Eenmalig tonen per gebruiker+team via SharedPreferences + router-redirect; demo, spelers en teams zonder open onboarding krijgen hem niet.
- Widget-tests: landen in de intro, delen/kopiëren/QR met een fake `ShareService`, geen link (expired + onbekende staat) → aanmaken → delen, ingetrokken, aanmaken mislukt, laadfout + opnieuw, doorbladeren + afronden, Later op elke stap + herstart, demo/speler/klaar/al gezien, teamwissel naar een ander nieuw team.
Key decisions:
- Redirect op `/agenda` in plaats van alleen op de inlog-landing: dekt ook de magic-link-activatie (die na inloggen expliciet naar home navigeert) en teamwissels.
- Gezien pas bij verlaten (niet bij openen): wie de app halverwege afsluit krijgt hem nog een keer.
- Android-terug in de intro telt als "Later" (`PopScope`).
Notes/leftovers:
- Stap 3 eindigt nu met "Naar de app"; de meldingen-uitleg + OS-vraag komt in de volgende slice.
- Bestaande tests met een trainer met open onboarding (login_flow, join_screens, onboarding_screen) zetten de intro op gezien.
- `flutter test` gaf "AUDIT-OPEN-MISLUKT … event-trainer-delete" als log-regel uit de a11y-audit; dat is geen failure en stond er al.
Placeholder choices:
- Alle `intro*`-teksten (o.a. "Eén link in de groepsapp en je team is binnen…", "Geen haast: de teamlink staat ook onder Meer, bij Teamlink.").
- Icons: usersThree (uitnodigen), coins/piggyBank/car/listChecks (boetes & taken), strategy/soccerBall/broadcast/trophy (opstelling & live), whatsappLogo op de deelknop. Badge in teamkleur op 12% alpha; stappenstreepjes `t.primary`/`t.line`.
- Route-pad `/welkom`.
- Geen link → expliciete knop "Maak de teamlink" (niet automatisch aanmaken).
Runtime-unverified: niet op een simulator/toestel gedraaid (vereist een vers geactiveerd team op een backend). Wel visueel gecontroleerd via offscreen-renders in iPhone-formaat met de echte fonts, licht en donker (stap 1 actief + zonder link, stap 2, stap 3).

## Slice: 2 — pushtoestemming uitstellen + meldingen-stap
Shipped:
- `PushMessaging.permissionStatus()` (Firebase: `getNotificationSettings`) en `PushPermissionStatus`; `PushController` registreert na inloggen alleen nog bij bestaande toestemming en vraagt nooit zelf. Nieuwe publieke `requestPermission()` / `permissionStatus()`.
- `PushPrompt`: wanneer uitleg + OS-vraag mag (zie Current state), eenmalig per toestel.
- Trainer-intro: extra afsluitende stap "Mis niets van je team" met uitleg; "Meldingen aanzetten" stelt pas dan de OS-vraag, meldt bij ja direct het token aan en toont de uitkomst; daarna "Naar de app".
- Na de eerste geslaagde aan-/afmelding (agenda en event-detail): sheet "Meldingen aanzetten?" met uitleg, pas op de knop de OS-vraag; "Niet nu" of wegvegen telt ook als gevraagd.
- Tests: push_controller_test aangepast + nieuw (geen vraag bij login, al toestemming → registreren zonder vraag, requestPermission ja/nee/uitgelogd/dubbel, PushPrompt-regels); `push_prompt_test.dart` (7 widget-tests: intro-stap ja/nee/Later/al toestemming, RSVP-sheet ja/Niet nu/al besloten+demo).
Key decisions:
- Een aparte 4e stap in plaats van de uitleg op stap 3 te proppen (NEXT_SLIDE liet beide toe); hij verschijnt alleen als er echt iets te vragen valt, dus wie al besliste of push niet heeft, ziet 3 stappen.
- Bij "geweigerd" wordt geen token aangemeld (zoals voorheen; aanmelden zonder toestemming heeft geen zin). De slice-tekst "gegeven of geweigerd het token registreren" is zo gelezen.
- "Al gevraagd" per toestel (`push.permission_asked`), niet per gebruiker: de OS-toestemming is ook per toestel.
- Android 13+ meldt "uit" ook vóór de eerste vraag; dat telt als `undecided` (opnieuw vragen kan daar geen kwaad), dus bestaande Android-gebruikers die eerder weigerden kunnen de uitleg één keer zien.
Notes/leftovers:
- Wie na de intro toestemming in de OS-instellingen aanzet, wordt pas bij de volgende app-start aangemeld (activatie draait bij elke start). Geen resume-hook toegevoegd.
- De speler-intro moet `IntroNotificationsStep` + `PushPrompt.ask()` hergebruiken (zelfde knoppatroon als in `onboarding_intro_screen.dart`).
Placeholder choices:
- Teksten `introPushTitle/Body/Events/Messages/ForYou/Enable/Granted/Denied` en `pushPromptTitle/Body/Enable/NotNow` ("Mis niets van je team", "Meldingen aanzetten?", "Niet nu", …).
- Icons: bellRinging (badge + knop), calendarPlus, chatsCircle, userFocus (punten), checkCircle/bellSlash (uitkomst).
- Het latere moment = de eerste geslaagde RSVP (OVERVIEW-default), op agenda én event-detail.
Runtime-unverified: de echte iOS/Android-systeemvraag en tokenaanmelding op een toestel (user-gated); de nieuwe meldingen-stap en de RSVP-sheet niet live of offscreen gerenderd, alleen via widget-tests.

## Slice: 3 — voortgangskaart op de agenda
Shipped:
- `OnboardingProgressCard`: "Nog N stappen" + "Volgende: <actie>" + voortgangsbalkje + chevron, in een `AppCard` met het icoon van de huidige stap. Tik opent "Aan de slag".
- In de agenda bovenaan (boven de tabpills); pull-to-refresh ververst de checklist mee (fout → stil, kaart weg).
- ARB: `onboardingCardTitle` (plural), `onboardingCardNext`, `onboardingCardNextTeam/Schedule/ScheduleRequest/Attendance`.
- `test/features/onboarding/onboarding_progress_card_test.dart` (11 widget-tests): kaart + tekst + positie, volgende actie (team / programma laten invoeren / opkomst), tik → `/onboarding`, afronden via "Overslaan" → terug op de agenda zonder kaart, alles gedaan → geen kaart, verversen werkt de kaart bij, laadfout → geen kaart en agenda staat, speler/demo/niet open → geen kaart en geen onboarding-call.
Key decisions:
- Kaart ook weg bij `allDone` terwijl `onboardingOpen` nog aan staat (OVERVIEW: blijft "tot Naar de app of alle stappen klaar"); "Naar de app" doet de trainer dan in "Aan de slag" (menu-item blijft).
- Boven de tabpills i.p.v. in de Aankomend-lijst: zichtbaar op elk tabblad en onafhankelijk van het laden van de agenda.
- Bestaande tests hoefden niet aangepast: een niet gezette onboarding-route geeft 404 in de nep-API → geen kaart.
Notes/leftovers:
- De kaart ververst niet vanzelf na een teamlink-deling buiten "Aan de slag" (pas bij pull-to-refresh, het openen van "Aan de slag" of een herstart). Geen polling toegevoegd.
Placeholder choices:
- Teksten "Nog N stappen", "Volgende: nodig je team uit via de teamlink" / "zet de wedstrijden in de agenda" / "laat ons het programma invoeren" / "kijk wie er komen bij de eerste wedstrijd".
- Icons gelijk aan de checklistrijen (usersThree, calendarPlus, flagCheckered) in een teamkleur-tegel op 12% alpha; caretRight; balkje `t.primary` op `t.raised`.
Runtime-unverified: kaart niet live of offscreen gerenderd (geen backend met een vers team hier), alleen via widget-tests met het testfont.

## Slice: 4 — speler-intro na joinen
Shipped:
- `PlayerIntroScreen` (`/welkom-speler`): "Zo meld je je aan of af" (welkom bij het team + Aanwezig/Afwezig, keuze aanpassen, Vakanties) en, als er iets te vragen valt, de meldingen-stap met pas op "Meldingen aanzetten" de OS-vraag. Altijd "Later"; Android-terug = Later.
- `PlayerIntroStore` + `playerIntroRedirect`; `JoinFlow` markeert "moet nog" na elke geslaagde join (teamlink, bevestigmail, uitnodiging), alleen voor spelers van een niet-demo-team; `canVisit` houdt anderen buiten de route.
- `IntroFrame`/`IntroStepDots`/`nextIntroPage` uit de trainer-intro gehaald en door beide intro's gedeeld (trainer-intro gedraagt zich hetzelfde, zelfde keys).
- `test/features/onboarding/player_intro_test.dart` (13 widget-tests): teamlink → 2 schermen → meldingen ja → agenda + niet opnieuw na herstart; meldingen nee; geen push → één scherm; al toestemming → geen push-stap; Later op stap 1/2 + herstart; Android-terug; bevestigmail; uitnodiging; geen intro bij gewone login, toeschouwer, trainer (ook niet via directe link), demo. Join-tests zetten de speler-intro op gezien.
Key decisions:
- Zonder iets te vragen (`shouldOffer` onwaar) valt de meldingen-stap weg: één scherm, geen streepjes ("stap 1 van 1"), knop meteen "Naar de app".
- Alleen rol `player`: toeschouwers melden zich niet aan/af en krijgen geen intro; een trainer heeft zijn eigen intro.
- "Moet nog" als aparte vlag naast "gezien": een gewone login zet nooit iets, en wie de app halverwege afsluit, krijgt de intro bij de volgende start nog (pending blijft tot verlaten).
- Gedeeld kader i.p.v. kopie: de trainer-intro-tests (onveranderd) bewijzen dat hij hetzelfde werkt.
Notes/leftovers:
- Mutatiecheck gedaan: `appliesTo` altijd waar laat de toeschouwer-, trainer- en demotest falen.
- Een join waarna `/me` het team niet bevat (zou niet moeten), markeert niets.
Placeholder choices:
- Teksten `playerIntroRsvpTitle/Body/Tap/Change/Vacation` ("Zo meld je je aan of af", "Welkom bij {team}! …", "Op vakantie? Zet het in je profiel bij Vakantiemodus, …").
- Icons: calendarCheck (badge), handTap, arrowsClockwise, airplaneTilt.
- Route-pad `/welkom-speler`.
Runtime-unverified: speler-intro niet live of offscreen gerenderd (vereist een backend met een teamlink), alleen via widget-tests met het testfont. De echte iOS-pushvraag blijft user-gated.

