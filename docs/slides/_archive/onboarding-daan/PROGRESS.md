# Progress — onboarding-daan

## Current state
Takken (niets gecommit/gepusht): app `onboarding-daan` vanaf `toeschouwers`; vogels3 `onboarding-daan`
vanaf `origin/prod-deploy`, upstream bewust los (kale `git push` raakt `prod-deploy` nooit).

Invarianten:
- Code in de mail alleen via de API, op hetzelfde token als de link: welkomstmail
  (`SignUpTeam::handle(..., withCode: true)`) en join-bevestiging
  (`JoinViaTeamLink::handle(..., withCode: true)`). Web/PWA: geen code. Inwisselen met
  grens per adres+IP: `consumeCodeLimited` (`auth/exchange` + `POST /join/{token}/code`).
- Uitgelogd aangemeld → `PendingSignup` (72 u) → `/aanmelden/code` → `/onboarding`.
- Meedoen met bestaand adres (202) → `PendingJoin` (72 u) → stap `sent` van `JoinScreen`
  = `LoginCodeCard` → `POST /join/{token}/code` → agenda met tip. Herstart herstelt de stap.
- Code-invoer overal = `LoginCodeCard` (oneTimeCode, plakken, auto-submit, fout → leeg +
  focus, resend 30 s, "Open je mail", optioneel `submitLabel`).
- Native velden (aanmelden, "Andere sport" én meedoen): FocusNodes, entry-focus,
  Volgende/Gereed, tik naast = dicht, Android-terug + `EdgeSwipeBack` = vorige stap met
  invoer; 422 → stap + focus; netwerkfout → invoer blijft, Daan-notitie, knop "Opnieuw".
  "Andere sport"-invoer leeft in `SignupOtherSportDraft` (eigendom van `SignupScreen`).
- Aanmelden = 3 stappen (`team`, `you`, `trainings`), geen programma- of bronvraag.
- Trainer: geen intro; `/welkom` → `/onboarding`. Landen eenmalig per gebruiker+team.
  "Aan de slag": stap 1 Deel/Kopieer/QR, stap 2 koppelen/laten invoeren; meldingen na
  delen (`offerPush`, alleen `shouldOffer`).
- "Hoe ken je Assistje?": onderaan "Aan de slag" (`OnboardingSourceQuestion`), eenmalig per
  gebruiker+team; niet bij demo, niet-trainer of Play-referrer met `utm_source`. Keuze →
  `POST /teams/{t}/onboarding/attribution` (altijd 200 `{saved}`, alleen als leeg);
  netwerkfout → stil opnieuw bij volgend bezoek; andere fout → weg, geen melding.
- Speler: "Tik je naam aan" + "Mijn naam staat er niet bij" + "Ik kijk alleen mee"; geen
  intro (`/welkom-speler` → agenda); `AgendaRsvpTip` eenmalig; meldingen na eerste reactie.
- Tips boetes/opstelling: `ScreenTipStore` ("moet nog" alleen bij eerste landing van een
  trainer op "Aan de slag", niet demo; opstelling ook `canEdit`); widget `DaanTip` (ook agenda).

Bestanden: app `onboarding/{application/{onboarding_landing,onboarding_source,screen_tips},data,
presentation/widgets/{onboarding_invite,onboarding_schedule,onboarding_source}}`,
`join/…`, `signup/…`, `core/router/*`; vogels3 `Api/V1/{Onboarding,Join}Controller`,
`Actions/{Onboarding/RecordAttribution,Join/*}`, `MagicLoginService`, `docs/api/v1/*`.
HIG: `test/a11y/hig_onboarding_test.dart` dekt alle nieuwe/gewijzigde schermen (`signedIn:`, `prefs:`).
Dagknoppen: `_DayGrid` (onder 7×44 pt twee rijen; geen LayoutBuilder: bord meet `IntrinsicHeight`).
Status: automatische DoD gehaald; open alleen `[user-gated]` (eindtest iPhone, Android met
Gmail, vogels3 live na akkoord).
Bekend, buiten deze taak: vogels3 `--parallel` 16 rode tests (al vóór deze taak).

## Slice: 1 — code invullen na aanmelden, ook na een app-wissel
Shipped:
- vogels3: code in de welkomstmail (html + tekst) bij API-aanmelding, code bij
  `already`; refactor `issueMailedEntry`/`attachCode`/`EmailClaim::entry`; doc bijgewerkt;
  5 nieuwe Pest-tests (code logt in en bewijst adres, oude code dood na resend,
  bestaand account, already, web zonder code).
- App: codescherm `/aanmelden/code` direct na verzenden (uitgelogd), gedeelde
  `LoginCodeCard`, `PendingSignup`-opslag + redirectregel, landen op het nieuwe
  team, "Open je mail" (iOS + Android-kanaal), resend-wachttijd.
- Tests: nieuw `signup_code_test.dart` (herstart, app-wissel, verlopen, foute code,
  maillink, resend-wachttijd, open mail, terug), redirect-unit-tests, bestaande
  signup/login-tests bijgewerkt naar het nieuwe gedrag.
Key decisions:
- Codescherm is een eigen route (niet alleen state in `SignupScreen`), zodat een
  herstart erop terug kan komen. Terug = aanmelding laten vallen → login.
- "Ander e-mailadres" staat niet op het aanmeld-codescherm (alleen bij inloggen).
- Resend-wachttijd geldt nu ook op het gewone inlogcodescherm (gedeeld onderdeel).
- Open question Android "Open je mail" beslist: eigen MethodChannel, geen package.
Notes/leftovers:
- Codescherm nog niet in de HIG-audit (SE/Pro Max, AX5) — hoort bij een latere slice.
- Landing is `home`; zodra `/welkom` weg is moet dit `/onboarding` worden.
- `signupSentCodeLogin` l10n-key verwijderd (knop bestaat niet meer).
Placeholder choices:
- Copy: `signupCodeDaan`, `signupCodeDaanAlready`, `loginCodeResendIn`
  ("Nieuwe code over {seconds} s"), `loginCodeOpenMail` ("Open je mail"),
  `loginCodeOpenMailFailed`; mailregel "Zit je in de app? Typ daar deze code in:".
- Resend-wachttijd 30 s; TTL lopende aanmelding 72 u.
Runtime-unverified: codescherm, focus/toetsenbord, `oneTimeCode`-autofill uit
Mail, "Open je mail" op iOS en Android (MainActivity-kanaal), terugkomen na
echte app-wissel/proces-kill — alleen widgettests, geen simulator of toestel.
De vogels3-mail is niet live (niet gepusht); de app-flow werkt pas echt na
die deploy.

## Slice: 2 — aanmelden in 3 stappen met native velden
Shipped:
- `SignupStep { team, you, trainings }`, `signupSteps` constant; `signupStepOf` mapt
  sport/club_*/logo/designation/duplicate op stap 1; programma en bronvraag weg.
- Stap 1 op één kaart: sportchips (SignupSticker, "Andere sport" → aanvraag), club
  zoeken → gekozen vlak ("Je club", tik = andere club), teamveld; "staat er al" en
  `errors.duplicate` blijven op stap 1. Nieuwe club = subscherm met naam + logo.
- Native velden: focus op het eerste veld (na overgang/stapwissel), Volgende/Gereed,
  `keyboardType`/`autofillHints`/`textInputAction`/`textCapitalization`/autocorrect/
  suggestions per veld, tik naast = toetsenbord dicht, Android-terug + iOS-randveeg =
  vorige stap met invoer bewaard. 422 → stap + focus; netwerkfout → "Opnieuw".
- Tests: controller-unit (3 stappen, mapping), screen-widgettests (flow, focus/
  toetsenbord, sport uit link + tik-naast, subscherm, 422 team/e-mail met focus,
  netwerkfout, Android-terug, iOS-veeg, terug-knop/subscherm), board-test bijgewerkt
  (stap 1 op de deur, chips, gekozen club, HIG op stap 1).
Key decisions:
- Altijd 3 stappen; `?sport=` verbergt alleen de chips (Done-when "2 zonder chips"
  gelezen als: stap 1 heeft dan 2 onderdelen, club + team).
- Club/team-vragen staan pas in beeld na de sportkeuze (één vraag tegelijk).
- iOS-swipe: geen route eronder, dus eigen randveeg i.p.v. de Cupertino-gesture.
- `SignupDraft.scheduleFeedUrl` en de repository ongemoeid: het veld gaat als `null`
  mee (zelfde als "niet ingevuld"); `SignupSource` en de bron-/programma-l10n-keys
  blijven voor "Aan de slag".
Notes/leftovers:
- `SignupOtherSport` (aanvraag andere sport) heeft nog geen native-veldengedrag
  (focus/Volgende); valt buiten deze slice-scope.
- Trainingsstap: geen entry-focus (dagknoppen zijn geen veld); veldnaam-veld kreeg
  `words` + `done`.
- Codescherm en stap 1 nog niet in de HIG-sheets (SE/Pro Max, AX5) — latere slice.
- API-contracttest niet opnieuw gedraaid: request-vorm ongewijzigd.
Placeholder choices:
- Copy: `signupTeamTitle` "Voor welk team ben jij trainer?"; `signupDaanTeamStart(Link)`;
  `signupDaanClubPicked(Hint)` "Top, {club}! Nu nog je {word}. {hint}";
  `signupDaanYouTeam` "Leuk, {team}! Met je e-mailadres kom je straks binnen, een
  wachtwoord heb je niet nodig."; `signupSportLabel` "Je sport"; `signupSportOther`
  "Andere sport"; `signupClubChange` "Andere club"; `signupClubNew` "Nieuwe club";
  `signupClubEdit` "Aanpassen"; `signupDesignationFallback` "team".
- Footnote "Hiervan maken we het webadres…" bleef als uitleg onder de kop van stap 1;
  "Dit pas je later zelf aan" weg uit stap 2.
- Randveeg: 16 pt breed, >60 pt of >400 px/s.
Runtime-unverified: echte toetsenborden (Volgende/Gereed, autofill naam/e-mail,
toetsenbord dicht bij tik naast), focus-timing na de route-overgang, iOS-randveeg en
Android-terug op toestel, layout van stap 1 op SE/AX5 buiten de bestaande
widgettest — alleen widgettests, geen simulator of toestel.

## Slice: 3 — landen op "Aan de slag", zonder intro-carrousel
Shipped:
- `/welkom` weg: `OnboardingIntroScreen`, `IntroInviteStep` en `introRedirect` verwijderd;
  route `/welkom` → redirect `/onboarding`, deeplink `/welkom` → `/onboarding`.
- `OnboardingLandingStore` + `onboardingLandingRedirect` (nieuwe trainer landt één keer
  op `/onboarding`, daarna agenda); codescherm landt op `/onboarding` van het nieuwe
  team, maillink via home + redirect op dezelfde plek.
- Stap 1 in "Aan de slag": Deel in WhatsApp, Kopieer, QR (+ link maken, ingetrokken,
  laadfout met opnieuw) met Daan-tekst; daarna vraagt Daan om meldingen (`offerPush`).
- Stap 2: "Programma koppelen" (import-sheet) en "Laat ons het invoeren"; checklist
  ververst daarna (aangevraagd).
- Tests: nieuw `onboarding_landing_test` (landen, herstart, demo/klaar/speler, per team,
  `/welkom` route + deeplink + geen foutscherm), `onboarding_steps_test` (delen/kopie/QR,
  geen link, fout, meldingen alleen bij `shouldOffer`, "Niet nu", stap 2 koppelen/
  aanvragen/fout/geen aanbod), board-test (HIG stap 1+2, SE en Pro Max 1×/AX5);
  `onboarding_intro_test` weg; `intro_board_test` en `push_prompt_test` naar alleen de
  speler; `signup_code_test` controleert nu `/onboarding` voor code én maillink.
Key decisions:
- Landen is eenmalig per gebruiker+team (zoals de oude intro), niet "altijd zolang open":
  anders zou de trainer de agenda niet meer zien tot hij afrondt. Oude intro-sleutel
  hergebruikt, zodat wie de intro al zag niet opnieuw wordt omgeleid.
- Daan-tekst per stap staat in de bestaande ene Daan-bubbel bovenaan (geen tweede Daan).
- Meldingenvraag na delen/kopiëren, niet na QR (QR tonen is nog geen delen).
- QR/Kopieer onder elkaar bij tekst > 1,5× of < 260 pt breed.
- Attribution: de API heeft alleen `attribution` op `POST /signup`; er is géén endpoint
  om de bron ná het aanmelden te sturen. "Hoe ken je Assistje?" op Aan de slag heeft dus
  een nieuw vogels3-endpoint nodig (bijv. `POST /teams/{team}/onboarding/attribution`,
  `SignupAttribution::KEYS`) — beslissen in die slice.
Notes/leftovers:
- `push_prompt.dart` doc noemt nog "de intro (meldingen-stap)" als moment (core, niet
  aangeraakt); bijwerken als de speler-intro weg is.
- Ongebruikte l10n-keys `introInvite*`, `introDaanInvite/Push` verwijderd; `introFines*`,
  `introLineup*`, `introDaanFines/Lineup` bewust bewaard voor de Daan-tips.
- Formele HIG-sheets (`test/a11y/hig_sheets_*`) hebben de nieuwe schermen nog niet; wel
  HIG/overflow in `onboarding_board_test`.
Placeholder choices:
- Copy: `onboardingDaanTeam` "Hoi, ik ben Daan. Eerst je team erin: deel de teamlink in
  de groepsapp, dan melden je spelers zich zelf aan."; `onboardingDaanSchedule` "Nu de
  wedstrijden. Koppel jullie programma, of laat ons het voor je invoeren.";
  `onboardingPushDaan` "Gedeeld! Zal ik je een seintje geven zodra er iemand meedoet?";
  `onboardingScheduleLink` "Programma koppelen"; `onboardingScheduleRequest` "Laat ons het
  invoeren"; `onboardingInviteLoadError` "De teamlink kwam niet binnen.".
- Iconen: WhatsApp-logo (delen), copy, qrCode, linkSimple (koppelen/maken).
Runtime-unverified: landen na echte login (code/maillink), echt deelmenu/WhatsApp,
klembord, QR-sheet, systeemvraag voor meldingen na delen, import-sheet vanuit stap 2 —
alleen widgettests, geen simulator of toestel.


## Slice: 4 — speler: naam en rol op één scherm, geen speler-intro
Shipped:
- `JoinScreen`: `role` + `pick` samen ("Tik je naam aan", "Mijn naam staat er niet bij",
  "Ik kijk alleen mee"; lege selectie: "Ik speel mee" + meekijken). Daan-tekst op elke stap
  via `SignupHeading(daan:)`; native velden (`SignupField`, FocusNodes, entry-focus,
  name/words/next, email/done, AutofillGroup), tik naast = dicht, Android-terug + iOS-veeg
  = vorige stap; 422 naam → naamstap + focus, 422/ongeldig adres → focus e-mail,
  netwerkfout → invoer blijft. API-bodies ongewijzigd.
- `EdgeSwipeBack` uit `signup_screen.dart` gehaald naar `auth/presentation/widgets/
  edge_swipe_back.dart` (gedeeld door aanmelden en meedoen; puur verplaatst).
- Speler-intro weg: `PlayerIntroScreen`, `PlayerIntroStore`, `playerIntroRedirect`,
  `intro_frame.dart`, `IntroNotificationsStep`, ongebruikte `introPush*`/`introLater|Next|
  Finish|StepOf`/`playerIntroRsvp*`-keys. `/welkom-speler` = route-redirect naar home,
  deeplink → `OpenRoute(home)`; navGuard-regel weg. `push_prompt.dart`-doc bijgewerkt.
- `RsvpTipStore` (zelfde sleutels als de oude intro) + `AgendaRsvpTip` (DaanBubble +
  "Begrepen") boven de eerste activiteit zonder reactie; weg na tik op tip/knop of na een
  reactie in agenda of op het eventscherm (`markRsvpTipSeen`).
- Tests: nieuw `agenda_rsvp_tip_test` (tip + positie, sluiten + herstart, volgende event,
  reactie → weg + meldingenvraag alleen bij undecided, geen tip voor bestaande speler/
  trainer/toeschouwer/demo/niets open, HIG, 320/440 × 1/3.12 met echte fonts, uitnodiging en
  bevestiglink → agenda met tip, `/welkom-speler` route + deeplink); nieuw
  `join_fields_test` (7); `join_screens_test`/`join_board_test` aangepast;
  `intro_board_test` → `push_sheet_board_test` (alleen de meldingen-sheet);
  `player_intro_test` weg; `intro_stores_test` en `onboarding_landing_test` bijgewerkt.
Key decisions:
- Tip alleen voor wie net lid werd (join zet "moet nog"), net als de oude intro; een
  bestaande speler krijgt hem nooit. Wacht tot er een activiteit is om op te reageren.
- Een reactie op het eventscherm telt ook (anders schoof de tip door naar het volgende
  event) — één regel in `event_detail_screen.dart`, buiten de letterlijke scope.
- Tip-l10n in `agenda_nl.arb` (hoort bij de agenda), niet in onboarding.
- Meedoen houdt de sluitknop linksboven + link "Terug" op latere stappen (geen
  terugknop bovenin zoals `SignupBoard`). "Ik kijk alleen mee" is een link.
Notes/leftovers:
- `intro_highlight.dart`/`intro_board.dart` zijn nu ongebruikt in lib; bewaard voor de
  Daan-tips bij boetes/opstelling (anders weghalen in die slice).
- Stap `sent` ("Je hebt al een account") ongewijzigd → volgende slice (code).
- Meedoen en de tip staan nog niet in de formele HIG-sheets (`test/a11y/hig_sheets_*`).
Placeholder choices:
- Copy meedoen: `joinDaanWelcome` "Hoi, ik ben Daan. Welkom bij {team}!"; `joinPickTitle`
  "Tik je naam aan"; `joinRoleSpectator` "Ik kijk alleen mee"; `joinClaimShirt` "Dan neem
  ik je plek in het team over, met rugnummer {number}."; `joinClaimNoShirt` "Dan zet ik je
  op deze plek in het team."; `joinNameDaanPlayer` "Leuk dat je meedoet! Gebruik de naam
  die je team kent."; `joinNameDaanSpectator` "Leuk dat je meekijkt! Je ziet de agenda en
  de uitslagen, en je hoeft niets door te geven."; `joinEmailDaan` "Top, {name}! Met je
  e-mailadres kom je ook op een ander toestel binnen. Een wachtwoord heb je niet nodig."
  (+ `…NoName`); `joinEmailSkipNote` "Overslaan mag, maar zonder adres werkt alleen dit
  toestel."
- Copy tip: `agendaRsvpTipTitle` "Welkom bij {team}!"; `agendaRsvpTipBody` "Ben je erbij?
  Tik op het vinkje. Kun je niet? Tik op het kruisje. Zo weet je trainer op tijd wie er
  komt."; `agendaRsvpTipDismiss` "Begrepen". Daan 72 pt, rechts, knop links eronder.
Runtime-unverified: meedoen op toestel (toetsenborden, autofill naam/e-mail, focus na
overgang, iOS-randveeg, Android-terug), de agenda-tip in licht/donker op een echt scherm
— alleen widgettests, geen simulator of toestel.

## Slice: 5 — speler met bestaand account komt met een code in het team
Shipped:
- vogels3: `JoinConfirmMail` (html + tekst) krijgt bij een join via de API een
  6-cijferige code op hetzelfde token (`MagicLoginService::issueJoinEntry`, vervangt
  `issueJoinToken`); nieuw `POST /api/v1/join/{token}/code` (email, code, role,
  player_id, name, device_name → tokenvorm van `auth/exchange`) via
  `ConfirmJoin::handleCode` (zelfde koppeling als de link, gedeeld `complete()`);
  `consumeCodeLimited` uit `AuthController::exchange` getrokken (zelfde sleutel
  `magic-code:`); route `api.v1.join.code` (throttle 30/1) in `RouteSplitTest`;
  `docs/api/v1/join.md` + index `docs/api/v1.md` bijgewerkt. Pest: code zet je met
  claim in het team, toeschouwer-rol, oude code dood na nieuwe poging (oude link leeft),
  fout/verlopen/ongeldig 422, demo 403; web-join zonder code (TeamJoinLinkTest).
- App: `PendingJoin`(-Notifier) + redirectregel; `JoinRepository.joinWithCode`;
  `JoinFlow.join` bewaart de keuze bij 202, `joinWithCode`, `resendCode` (zelfde
  `POST /join` nog eens), `cancelPending`, `confirm` wist ook. Stap `sent` =
  `LoginCodeCard` met Daan-tekst en adres; "Inloggen met een code" + `_codeLogin` weg.
  `LoginCodeCard.submitLabel` (knop "Doe mee").
- Tests: nieuw `join_code_test` (11: 202 → code → agenda met tip + body, herstart
  uit- en ingelogd, app-wissel + Open je mail, verlopen opslag, foute code, 429,
  resend-wachttijd + body, maillink wist, Ander e-mailadres → adresstap met invoer,
  sluiten), `pending_join_test` (4), repository (3), redirect (2);
  `join_screens_test`/`join_board_test` naar het codescherm.
Key decisions:
- Eigen endpoint i.p.v. `auth/exchange` uitbreiden: de keuze staat niet in de code
  maar komt uit de app; web en `auth/exchange` blijven ongemoeid. `consumeCode` pakt
  het nieuwste token met code, dus een nieuwe join (of `/auth/request`) maakt de vorige
  code dood; links blijven leven (`invalidateOthers: false`, zoals voorheen).
- Geen aparte route voor het codescherm: `JoinScreen` herstelt de stap uit
  `PendingJoin`, zodat terug de adresstap mét invoer is. Redirect ingelogd alleen bij
  opstarten, zodat een ingelogde speler niet steeds terug wordt getrokken.
- Opnieuw sturen = `POST /join/{token}` met dezelfde keuze (telt mee in de 10/uur).
Notes/leftovers:
- Codescherm meedoen nog niet in de HIG-sheets (`test/a11y/hig_sheets_*`).
- `JoinConfirmMail`-copy: "De knop en de code zijn … geldig" / "Zonder deze knop of
  code"; web-variant ongewijzigd.
Placeholder choices:
- Copy: `joinCodeTitle` "Wat is de code uit je mail?"; `joinCodeDaan` "Met dit adres
  heb je al een account, dus je hoeft niets aan te maken. Ik heb je een code van zes
  cijfers gemaild. Vul hem hieronder in, dan sta je in {team}."; `joinCodeFootnote`
  "Niets ontvangen? Kijk in je spam."; knop "Doe mee" (`joinSubmit`); mailregel "Zit
  je in de app? Typ daar deze code in:".
Runtime-unverified: codescherm meedoen op toestel (oneTimeCode-autofill uit Mail,
"Open je mail", terugkomen na echte proces-kill, toetsenbord/focus) — alleen
widgettests. De vogels3-wijziging is niet live; de app-flow werkt pas echt na die deploy.

## Slice: 6 — "Hoe ken je Assistje?" op Aan de slag
Shipped:
- vogels3: `POST /api/v1/teams/{team}/onboarding/attribution` (route
  `api.v1.teams.onboarding.attribution`, trainer-middleware, demo geweigerd via de
  allowlist) → `OnboardingController::attribution` + `Actions/Onboarding/RecordAttribution`
  (`SignupAttribution::fromInput`, atomair alleen als `teams.attribution` null is).
  Docs: `onboarding.md` (nieuw kopje), index `v1.md`, `signup.md` (herkomst-alinea wijst
  naar het nieuwe endpoint), docblock `SignupAttribution`. `RouteSplitTest` + 6 Pest-tests
  (trainer slaat op, tweede keer niets, sanering/afkappen, leeg/geen object, speler/ander
  team 403, demo 403). Losse fix: voorbeeldantwoord bij `POST /join/{token}/code` in
  `join.md` (`ApiDocsCoverageTest` was rood sinds slice 5).
- App: `OnboardingRepository.recordAttribution`; `OnboardingSource` (application) met
  `shouldAsk`/`answer`/`skip`/`sendPending`; `OnboardingSourceQuestion` (DaanBubble +
  5 `StickerChoicePill`s + `GhostButton` "Sla deze vraag over") onderaan "Aan de slag",
  boven de afrondknop; keuze → Daan bedankt (tot je het scherm verlaat). l10n
  `onboardingSource*` in `onboarding_nl.arb`; ongebruikte `signupSource*` uit
  `signup_nl.arb` gehaald.
- Tests: nieuw `onboarding_source_test` (17: vraag + plek + tikvlak, keuze → body + weg na
  terugkomen, elke bron, overslaan, herstart, 500 zonder foutmelding, netwerkfout → bewaard
  en stil opnieuw, herstart met bewaarde keuze, referrer al bekend, referrer-velden mee,
  demo, semantiek); repository (+3); `onboarding_board_test` zet de vraag uit (bord zonder
  eenmalige vraag).
Key decisions:
- Altijd `200 {saved: bool}` i.p.v. 409: de app kan veilig opnieuw proberen.
- Vraag niet als de Play Install Referrer al een `utm_source` had (ging al mee bij
  aanmelden; server houdt de eerste). Wat de referrer verder meegaf (bv. `gclid`) reist mee.
- Onderaan het scherm, niet bovenaan: de checklist blijft de hoofdzaak; de trainer komt er
  langs op weg naar "Overslaan, naar de app". Eén tik = antwoord, geen aparte verstuurknop.
- Beslissing per team één keer per schermbezoek (zodat het bedankje blijft staan).
Notes/leftovers:
- Vraag nog niet in de HIG-sheets (`test/a11y/hig_sheets_*`); hoort bij de HIG-slice.
Placeholder choices:
- Copy: `onboardingSourceQuestion` "Mag ik nog één ding vragen? Hoe ken je Assistje?";
  `onboardingSourceSkip` "Sla deze vraag over"; `onboardingSourceThanks` "Dank je! Zo weten
  we hoe trainers ons vinden."; keuzes als voorheen (Instagram, TikTok, Via Daan Boom, Via
  een ander team, Anders). Daan 72 pt; pillen in `StickerChoicePill`-stijl (wit, schaduw 2).
Runtime-unverified: het blok op een echt scherm (licht/donker, AX5, SE) en de animatie
bij kiezen/overslaan — alleen widgettests. vogels3-endpoint niet live; tot de deploy krijgt
de app een 404 en laat hij de keuze stil vallen (geen melding).

## Slice: 7 — eenmalige Daan-tip bij boetes en opstelling
Shipped:
- `ScreenTipStore` + `ScreenTip {fines, lineup}` in
  `lib/features/onboarding/application/screen_tips.dart` (helpers `shouldShowScreenTip`,
  `markScreenTipSeen`). `OnboardingScreen._markLanded` zet beide tips op "moet nog" als de
  trainer daar voor het eerst landt (los try-blok, zodat landen altijd lukt).
- Boetepot: tip bovenaan de inhoud (`fines-tip`, boven de pot). Opstelling: tip tussen de
  kopregel en de formatiekiezer (`lineup-tip`), alleen als `lineup.canEdit`.
- Gedeelde `DaanTip` (`lib/core/widgets/daan_tip.dart`, geëxporteerd in `widgets.dart`);
  `AgendaRsvpTip` gebruikt hem nu (zelfde keys, agenda-tests groen).
- Opgeruimd: `intro_highlight.dart`, `intro_board.dart`, alle 12 `intro*`-keys in
  `onboarding_nl.arb`. Nieuw: `screenTipDismiss`, `finesTipTitle|Body`, `lineupTipTitle|Body`.
- Tests: `test/features/onboarding/screen_tips_test.dart` (17 + 1 a11y): store-unit, landen
  (eerste keer wel, eerder geland niet), boetes en opstelling (eerste bezoek, "Begrepen",
  tik op Daan, herstart, doelgroep, demo), opstelling op 320×568 bij 3.12×, de tips los op
  320/440 bij 1× en 3.12× met echte fonts, HIG-guidelines.
Key decisions:
- Doelgroep: alleen een trainer die voor het eerst op "Aan de slag" landt (= wie net een team
  aanmaakte). Wie al geland was of de oude `/welkom`-intro zag (zelfde sleutel), krijgt ze
  niet: die kende de uitleg al. Spelers, toeschouwers en demo-teams nooit. Per gebruiker+team.
- Boetes: niet beperkt tot de penningmeester (tekst is neutraal). Opstelling: alleen wie mag
  bewerken (de tekst gaat over neerzetten).
- De tip blijft staan tot "Begrepen" of een tik; wegnavigeren zet hem niet op gezien.
- HIG-check van de tip op de losse widget: de Boetepot zelf heeft een bestaande
  contrastmelding op de kop "POT" (sticker, vals positief), buiten deze slice.
Notes-leftovers:
- HIG-sheets voor de tips nog niet (laatste slice).
Placeholder choices: copy `finesTipTitle` "Wie heeft er nog een boete open?", `finesTipBody`
"Dat zie je hier. Geen lijstjes meer in de groepsapp: ik houd de boetepot voortaan voor je
bij.", `lineupTipTitle` "Hier zet je je opstelling neer.", `lineupTipBody` "Sleep spelers op
het veld en deel de opstelling met je team. Tijdens de wedstrijd houd je live de stand bij.",
`screenTipDismiss` "Begrepen"; Daan 72 pt zoals de agenda-tip.
Runtime-unverified: de tips op een echt scherm (licht/donker, SE, AX5) en de haptiek.

## Slice: 8 — "Andere sport" native, HIG-audit, opruimen
Shipped:
- `SignupOtherSport`: FocusNodes, entry-focus op het eerste lege veld (via
  `focusWhenSettled`, geen `autofocus`), Volgende sport → club → naam → e-mail, Gereed
  verstuurt (of springt naar het eerste lege veld), `keyboardType`/`textCapitalization`/
  `autofillHints`/`autocorrect`/`enableSuggestions` per veld, `AutofillGroup`, live
  e-mailcheck, 422 → foute veld krijgt focus en typen haalt de fout weg, netwerkfout →
  invoer blijft + knop "Opnieuw". Invoer in `SignupOtherSportDraft`; `SignupScreen` houdt
  hem vast (3 regels), dus terug en weer "Andere sport" laat alles staan.
- Tests in `signup_screen_test.dart` (+3, en de 422-test checkt nu focus): veldattributen,
  Volgende-keten, Gereed met half adres/compleet, tik naast = dicht, Android-terug +
  heropenen met invoer en focus op het eerste lege veld, netwerkfout → opnieuw.
- HIG: nieuw `test/a11y/hig_onboarding_test.dart` met aanmelden (chips, club+team, andere
  sport), `/aanmelden/code`, meedoen ("Tik je naam aan", code-stap), "Aan de slag" met
  bronvraag, agenda-tip (speler), boetepot-tip, opstelling-tip. Harnas: `signedIn`, `prefs`.
  Alle 60 groen; schermafbeeldingen nagekeken (juiste staat in beeld).
- `test/_proto/` verwijderd.
Key decisions:
- Eigen HIG-bestand i.p.v. de sheets-bestanden: het zijn schermen, en zo blijft de
  onboarding-audit bij elkaar.
- Codeschermen pas na 31 s auditen: dan is "Stuur opnieuw" tikbaar (dat tikvlak telt) en
  verandert de afteltekst niet tussen licht- en donkermeting (gaf vals "andere indeling").
- Bronvraag: onderaan in beeld gescrold; wat dan onder de vervaagde balk bovenin ligt,
  staat met reden in `contrastFalsePositives` (in beeld gemeten door de gewone audit).
- Geen layoutfixes nodig: geen overflow of tikvlakfout op de nieuwe schermen.
Notes-leftovers: geen. Alleen nog de `[user-gated]` eindtests en de vogels3-deploy.
Runtime-unverified: "Andere sport" op een echt toestel (toetsenbordtype, Volgende/Gereed,
autofill naam/e-mail, focus na het openen) — alleen widgettests.

## Slice: 9 — gewijzigde schermen in de HIG-audit
Shipped:
- `hig_onboarding_test.dart`: vier nieuwe gevallen. `/login/code?email=…` (uitgelogd, na 31 s
  zoals het aanmeld-codescherm), aanmelden `+jij` (vanuit ingevulde stap 1), `+trainingen`
  (stap 2 ingevuld, beide vinkjes), meedoen `+email` (na "Tik je naam aan" en "Ben jij …?").
  Toetsenbord dicht vóór de meting (`_keyboardDown`). 84/84 groen (SE + Pro Max, 1× + AX5,
  licht + donker); schermafbeeldingen nagekeken.
- Echte bevinding gefixt: de zeven dagknoppen bij de trainingen waren op de SE 42,3 pt breed
  (296 pt / 7). Nieuw `_DayGrid` in `signup_training_step.dart`: past 7×44 niet, dan
  ma–do op rij 1 en vr–zo gecentreerd eronder (elk vak een kwart). Eigen RenderBox met
  intrinsieke maten, omdat `DoorBoardScaffold` de kaart in `IntrinsicHeight` meet (een
  `LayoutBuilder` gaf daar een assert).
Key decisions:
- Geen `contrastFalsePositives` nodig voor de nieuwe gevallen.
- Twee rijen alleen onder 308 pt inhoudsbreedte (SE/mini); vanaf een gewone iPhone blijft
  het één rij.
Notes-leftovers:
- In de eerste test van een run staat Daans gezichtje in de notitie soms nog leeg (asset nog
  niet gedecodeerd); in alle andere gevallen staat hij er. Alleen de schermafbeelding, geen
  invloed op de meting.
Runtime-unverified: de twee rijen dagknoppen op een echte iPhone SE.
