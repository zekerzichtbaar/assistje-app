# afhaak-telling — voortgang

## Current state
- **Definition of Done gehaald** (alle niet-`[user-gated]` items). Niets gecommit of gepusht: assistje-app HEAD
  `a64759e`, vogels3 HEAD `f3c61fea` (= `server-improvements`), beide met alleen open wijzigingen.
- **Slice 1 (server)** op vogels3 branch `afhaak-telling` (vanaf `server-improvements` @ `f3c61fea`), niet gecommit.
  Pest/pint/tsc/build groen in een schone worktree. Opslag: `signup_steps` met kolommen `flow` (`signup`/`join`) en
  `platform` (`web`/`ios`/`android`); zelfde privacy-ontwerp en prune. Code: `StepFlow` → `SignupFlow`, `JoinFlow`.
- **Slice 2 (app)** op assistje-app `app-improvements`, niet gecommit. Alle app-checks groen.
- **Slice 3 (privacy)** concept in `docs/slides/afhaak-telling/privacy-concept.md`: teksten voor `Privacy.tsx`, DPIA,
  store-labels (Apple "Productinteractie, niet gekoppeld, analyse"; Play "App-interacties, verzameld, niet gedeeld,
  verplicht, analyse"), `PrivacyInfo.xcprivacy`-item, vragen U1–U5 en een checklist. Echte bestanden niet gewijzigd.
- **Open (`[user-gated]`):** concept nakijken/plakken, privacy live, store-labels + manifest, server en app live.

### Contract (bevroren) `POST /api/v1/flow-steps`
Publiek, altijd `204` (alleen throttle 120/min → `429`). Body: `flow` (`signup`|`join`), `step`, `visit`
(`^[A-Za-z0-9-]{16,64}$`), `platform` (`ios`|`android`), optioneel `sport`, optioneel `attribution` (alleen signup).
signup: `visit` · `sport` · `club` · `team` · `you` · `done` · `other_sport`. join: `visit` · `name` · `email` ·
`email_skipped` · `done`. Een stap vult de stappen ervoor aan; per visit telt elke stap één keer. Het **kanaal** (herkomst)
komt van de eerste rij van een bezoek. Docs: vogels3 `docs/api/v1/flow-steps.md`.

### App (assistje-app)
- `lib/core/telemetry/flow_steps.dart`: `FlowSteps` (`openSignup()`/`openJoin()` → `FunnelVisit`), enums
  `SignupFunnelStep`/`JoinFunnelStep`, `flowStepsProvider` (eigen kale Dio: geen token, geen 401-uitlog, geen retry,
  timeouts 10 s; neemt `apiHttpAdapterProvider` over zodat tests de `FakeHttpAdapter` gebruiken). `report()` is `void`:
  microtask + alles afgevangen; set per bezoek; visit-id 32 tekens `A-Za-z0-9` (`Random.secure`), alleen in de
  screen-state. Platform uit `defaultTargetPlatform` (web/desktop → niets melden).
- Aanmelden (`signup_screen.dart`): `visit` in `initState`; `sport` bij chip of sport uit de link; `club` bij club uit de
  lijst of ingetikte club klaar; `team`/`you` bij `_show(you/trainings)`; `done` na `POST /signup` 202; `other_sport` bij
  `onRequested` (zonder sport: vrije tekst). Alle meldingen wachten (via één future, max 2 s) op de winkellink-herkomst,
  zodat de eerste rij het juiste kanaal heeft — nooit de gebruiker.
- Meedoen (`join_screen.dart`): `visit` zodra een geldige link zonder lidmaatschap in beeld komt; `name` in `_afterWho`
  (ook de account-weg); `email`/`email_skipped` bij verzenden (na de adrescheck, vóór de API, niet bij account); `done`
  na geslaagde join, `JoinConfirmationSent` of `/account`. Sport = `link.team.sport`. Terug op het codescherm uit een
  eerder bezoek (`pendingJoin`) → niets melden (dat bezoek telde al tot `done`).

### Werkwijze
- Server-checks: worktree in scratchpad, zonder `.env`, env `APP_TIMEZONE=Europe/Amsterdam APP_DOMAIN=localhost
  VAPID_SUBJECT=mailto:ci@example.com`, verse `APP_KEY`, `webpush:vapid --show`; `npm run build` vóór Pest.
- App: `export PATH=$HOME/development/flutter/bin:$PATH`; l10n `--no-gen`, pub get (`git checkout pubspec.lock` als nodig),
  l10n gen, format, analyze, `flutter test --exclude-tags a11y`, `--tags a11y`.

## Slice: 1 — Server (vogels3)
**Shipped**
- Branch `afhaak-telling` vanaf `server-improvements`; nieuwe API-route `POST /api/v1/flow-steps` (altijd 204, rate limit,
  bot- en onzinfilter), meedoen-stappen op het web, console-blok meedoen + web/app naast elkaar, MCP-tool geeft ze door,
  opruimen via bestaande `model:prune SignupStep` (geldt voor alle rijen), API-docs + index.
- Tests: `tests/Feature/Api/V1/FlowStepsTest.php` (geldig, onbekend ×10, dubbel, bot, geen persoonsgegevens, kapotte opslag,
  throttle) en `tests/Feature/JoinFlowTest.php` (webstappen, afgewezen verzending, samenvatting, console-props, prune).

**Key decisions**
- `signup_steps` uitbreiden i.p.v. tweelingtabel (motivatie in de migratie): één privacy-ontwerp, één prune, één telling.
- Kolom heet `platform`, niet `channel`: `channel` betekent al "waar kwam hij vandaan" (Channel::classify).
- App meldt zelf `visit` en `done` (er is geen server-sessie); bestaande routes ongewijzigd (oude apps blijven werken).
- Web-meedoen: de adrestree telt vóór de validatie, zodat afwijzingen zichtbaar worden als afhaken vóór "Doet mee".
- Mislukt het wegschrijven, dan `report()` en door: geldt nu ook voor de bestaande web-aanmeldtelling.

**Bestanden vogels3** (alle nieuw t.o.v. `server-improvements`, geen eerdere open wijzigingen)
- Nieuw: `app/Services/StepFlow.php`, `app/Services/JoinFlow.php`, `app/Http/Controllers/Api/V1/FlowStepController.php`,
  `routes/api/v1/public/flow_steps.php`, `database/migrations/2026_12_28_100000_add_flow_and_platform_to_signup_steps_table.php`,
  `docs/api/v1/flow-steps.md`, `tests/Feature/Api/V1/FlowStepsTest.php`, `tests/Feature/JoinFlowTest.php`.
- Gewijzigd: `app/Services/SignupFlow.php`, `app/Http/Controllers/JoinController.php`, `app/Http/Controllers/Admin/FunnelController.php`,
  `app/Http/Controllers/Api/ConsoleActivationController.php`, `app/Models/SignupStep.php`, `app/Console/Commands/PrivacyPruneCommand.php`
  (docblock), `routes/web.php`, `routes/console.php` (commentaar), `resources/js/Pages/Admin/Funnel.tsx`,
  `resources/js/Pages/Join/Index.tsx`, `scripts/mcp/assistje-console.mjs`, `docs/api/v1.md`.

**Notes/leftovers**
- `done` van de app is niet door de server te controleren (alleen aantallen, throttle beperkt misbruik).
- `docs/privacy/dpia.md` en `Privacy.tsx` bewust niet aangeraakt (slice 3: concept).
- Placeholder choices: stap-labels "Link geopend", "Naam gekozen", "Adres ingevuld of overgeslagen", "Doet mee"; platformlabels
  "Web", "App (iOS)", "App (Android)"; titel "Meedoen via de teamlink", kop "Web en app", intro- en voetnootteksten in de console;
  throttle 120/min (app) en 60/min (web `/meedoen/stap`); bezoek-id-regel 16–64 tekens.
- Runtime-unverified: de console-pagina `/admin/activatie` (nieuw blok en tabel "Web en app") en de `name`-melding vanaf
  `Join/Index.tsx` in een echte browser; alleen via Pest/Inertia-props, tsc en build gecontroleerd.

## Slice: 2 — App (assistje-app)
**Shipped**
- Telservice `lib/core/telemetry/flow_steps.dart` (fire-and-forget, één keer per stap per bezoek, nieuwe willekeurige
  visit-id per keer dat het scherm opent, fouten/offline/hangen stil, via Riverpod te overschrijven).
- Ingehaakt in aanmelden (`visit`, `sport`, `club`, `team`, `you`, `done`, `other_sport`) en meedoen (`visit`, `name`,
  `email`/`email_skipped`, `done`), volgens het bevroren contract; server niet aangeraakt.
- Tests: `test/core/telemetry/flow_steps_test.dart` (body, dedupe, nieuwe visit, geen platform, fout direct/async,
  hangende melding, provider zonder token en met 429, platform), `test/features/signup/signup_funnel_test.dart`
  (volledige aanmelding met kapotte telling, terug/verder telt niet dubbel, sport uit link + herkomst, andere sport),
  `test/features/join/join_funnel_test.dart` (adres, overslaan met kapotte telling, 422 telt niet als done, eigen
  account, verlopen link en al lid zonder bezoek).
- Checks: l10n `--no-gen` 0, l10n gen 0, format 0, analyze 0, `flutter test --exclude-tags a11y` 0 (2873),
  `--tags a11y` 0 (1198). `pubspec.lock` onveranderd.

**Key decisions**
- Eigen kale `Dio` voor de telling i.p.v. `dioProvider`: geen bearer, geen uitloggen bij 401, geen retry, kortere
  timeouts. Neemt wel `apiHttpAdapterProvider` over, zodat widget-tests de echte route via `FakeHttpAdapter` zien
  (widget-tests checken de bodies op `POST /flow-steps` i.p.v. een nep-service; een onbekende route geeft 404 en wordt
  stil genegeerd, dus bestaande tests merken niets).
- Visit-id leeft in het `FunnelVisit`-object in de screen-state: weg bij het sluiten van het scherm, nergens bewaard.
- Aanmelden: elke melding wacht op dezelfde herkomst-future (`_attribution()`, max 2 s), omdat de server het kanaal van
  de eerste rij neemt; volgorde blijft behouden.
- Meedoen: `email`/`email_skipped` pas na de lokale adrescheck (een leeg/ongeldig adres is nog geen antwoord); de
  account-weg meldt geen adresstap (de server vult hem aan via `done`).
- `other_sport` zonder `sport`: de aanvraag is vrij ingetikte tekst.

**Bestanden assistje-app** (`*` = had al een open wijziging vóór deze slice)
- Nieuw: `lib/core/telemetry/flow_steps.dart`, `test/core/telemetry/flow_steps_test.dart`,
  `test/features/signup/signup_funnel_test.dart`, `test/features/join/join_funnel_test.dart`.
- Gewijzigd: `lib/features/signup/presentation/signup_screen.dart`*, `lib/features/join/presentation/join_screen.dart`*.

**Notes/leftovers**
- Oudere app-versies melden niets (alleen nieuwe route); de console toont app-cijfers pas na een release.
- Runtime-unverified: meldingen vanaf een echt toestel/simulator naar een echte server (alleen widget-tests met nep-HTTP);
  het Dart-standaard User-Agent (`Dart/x (dart:io)`) valt niet onder het botfilter van de server, maar is niet live getest.

## Slice: 3 — Privacyconcept en eindcontrole
**Shipped**
- `docs/slides/afhaak-telling/privacy-concept.md`: feitenblad van de telling; privacyverklaring (sectie 2 nieuwe bullet,
  4 "Verbeteren", 7 één zin, 8 bewaartermijn, plus `privacy_updated_at` en docblock); DPIA (bullet, grondslag,
  7 risicorijen, conclusie); store-labels per vraag voor App Store Connect en Play Console, met tekst voor
  `docs/store/app-store.md`, `docs/store/google-play.md` en een `PrivacyInfo.xcprivacy`-item; vragen U1–U5; checklist.
- Eindcontrole DoD: server-branch met wijzigingen, API-docs (`docs/api/v1/flow-steps.md` + index in `docs/api/v1.md`),
  route geladen via `routes/api.php` `public/`, app-meldingen en tests, bestandenlijsten hieronder en in slice 1/2,
  geen commits vandaag in beide repo's. Sinds slice 1/2 geen bestanden gewijzigd → volledige checks niet herdraaid;
  wel de drie telling-testbestanden van de app (18 tests, exit 0).

**Key decisions**
- Advies: in beide winkels **opgeven** (Apple's "optionele openbaarmaking" vereist o.a. dat het optioneel en in beeld
  is; Play's uitzondering is alleen tijdelijke verwerking; "geanonimiseerd" is in Play alleen een uitzondering op delen).
- Geen opnieuw-accepteren van de verklaring voorgesteld (geen nieuwe categorie of partij); als vraag voorgelegd.

**Bestanden**
- assistje-app nieuw: `docs/slides/afhaak-telling/privacy-concept.md`. vogels3: niets gewijzigd in deze slice.

**Notes/leftovers**
- Website-samenvatting `assistje.nl/privacy` (CMS) niet gelezen; staat als punt 4 op de checklist.
- Access-log op de server (nginx/Forge) onbekend; staat als vraag U5.
- Placeholder choices: alle voorgestelde teksten (privacyverklaring, DPIA-rijen, storedoc-regels, manifestcommentaar)
  zijn concept en wachten op nakijken.
