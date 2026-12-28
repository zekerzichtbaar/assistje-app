> **Completed** (pending acceptance: 5 items, see ACCEPTANCE.md) — 28-12-2026

# afhaak-telling — tellen waar nieuwe gebruikers afhaken in de app

## Goal
`RAPPORT.md` van het eindpakket (`/Users/patrickvansetten/Downloads/assistje-eindpakket/4-lezen/RAPPORT.md`, "Crashrapportage en
meten" › "Zien waar nieuwe gebruikers afhaken", keuze **A: eigen telling uitbreiden**) adviseert te tellen hoe ver nieuwe
gebruikers komen bij **aanmelden** (nieuw team) en **meedoen** (via teamlink), ook in de **app**. Nu telt de server alleen
`/aanmelden` op het web (`signup_steps`, `App\Services\SignupFlow`, blok "Aanmeldflow" in de activatie-funnel van de beheerconsole).
De stappen van meedoen en alles in de app worden nergens geteld. De gebruiker wil dit nu bouwen.

Eindstand: app en server tellen per stap, alleen aantallen, op de eigen server; de beheerconsole toont het; een concepttekst voor
privacyverklaring, store-labels en DPIA ligt klaar voor de gebruiker. Niets gecommit of gepusht.

Antwoord de gebruiker in het Nederlands.

## Scope
- **Wat tellen (uit het rapport):**
  - Aanmelden in de app: geopend → club → naam en e-mail → gelukt (sluit aan op de bestaande ladder van `SignupFlow::LADDER`
    waar dat kan; sport per segment zoals op het web).
  - Meedoen (app én web): link geopend → naam gekozen → adres ingevuld of overgeslagen → gelukt.
  - Per stap ook het kanaal (`web`/`ios`/`android`) zodat je app en web naast elkaar ziet.
- **Server (vogels3, `/Users/patrickvansetten/Sites/vogels3`):** nieuwe lokale branch `afhaak-telling` vanaf `server-improvements`.
  Een API-route waarop de app een stap meldt (zonder inlog voor aanmelden/meedoen, met rate limit en bot/onzin-filter), opslag in
  `signup_steps` of een tweelingtabel met hetzelfde privacy-ontwerp (geen naam, adres, IP of user_id; `session_hash` = HMAC van
  een willekeurige bezoek-id; opruimen via `KEEP_DAYS` + `model:prune`), meedoen-stappen voor het web erbij, en het blok in de
  beheerconsole (`Admin/FunnelController`, `ActivationFunnel`, bijbehorende React-pagina) uitgebreid met app/web en meedoen.
  Tests (Pest), pint, `tsc`, build. API-documentatie in `docs/api/v1` bijwerken.
- **App (assistje-app, `app-improvements`):** een kleine telservice die per bezoek een willekeurige id maakt (niet bewaard na het
  bezoek, niet gekoppeld aan account of toestel), de stappen fire-and-forget meldt (fout of offline = stil overslaan, nooit de flow
  blokkeren of vertragen) en elke stap per bezoek één keer meldt. Inhaken in de aanmeld- en meedoenflow. Tests.
- **Privacy (concept, niet live zetten):** concepttekst voor `resources/js/Pages/Legal/Privacy.tsx`, `docs/privacy/dpia.md` en de
  privacylabels in App Store Connect / Play Console ("geen analytics" klopt dan niet meer). Schrijf het concept in
  `docs/slides/afhaak-telling/privacy-concept.md`; wijzig de echte privacyverklaring en DPIA **niet**: de gebruiker laat het eerst
  nakijken.

## Non-goals
- Geen extern bedrijf (geen Firebase Analytics, PostHog, Sentry). Geen tracking per persoon, geen toestel-id, geen reclame-id.
- Niets committen, pushen of deployen; geen release. Geen productiedatabase.
- Geen toestemmingsvraag of cookiebanner bouwen (het rapport stelt dat die bij alleen aantallen niet nodig is; dat laat de gebruiker
  nakijken).

## Key decisions & constraints
- **Privacy-ontwerp van `signup_steps` is de norm:** lees eerst de migratie `2026_10_20_100000_create_signup_steps_table.php`,
  `SignupFlow`, `SignupAttribution`, `Channel` en `PrivacyPruneCommand`, en volg dat. Onder de 16 mag niets per persoon: alleen
  aantallen per stap.
- **Oude app-versies** blijven werken: alleen een nieuwe, losse route; geen bestaande route veranderen.
- **De flow mag nooit stuk** door de telling: in de app geen await op de melding in het pad van de gebruiker; op de server een
  melding die mislukt geeft nooit een fout aan de gebruiker.
- Server: checks in een schone `git worktree` in de scratchpad (zie `docs/slides/_archive/eindpakket/PROGRESS.md`, "Werkwijze-
  invarianten": `APP_TIMEZONE=Europe/Amsterdam APP_DOMAIN=localhost VAPID_SUBJECT=mailto:ci@example.com`, verse `APP_KEY`,
  `php artisan webpush:vapid --show`), `php artisan test --compact` **serieel**, `vendor/bin/pint --test`, `npx tsc --noEmit`,
  `npm run build`. `.env` niet lezen.
- App: CI-volgorde zoals in `docs/slides/_archive/schermen-later/OVERVIEW.md` (l10n, pub get, format, analyze,
  `flutter test --exclude-tags a11y`, `--tags a11y`). `flutter pub get` kan `pubspec.lock` wijzigen: dan `git checkout pubspec.lock`.
- Bestandenlijst per repo in PROGRESS.md; in de app `*` bij bestanden die al een open wijziging hadden (werkboom heeft er veel).

## Preconditions & external dependencies
- Besluit van de gebruiker over de privacytekst (na nakijken) en het bijwerken van de store-labels.
- Lokaal: PHP/Composer/Node voor vogels3, Flutter in `~/development/flutter`.

## Building blocks
vogels3: `app/Models/SignupStep.php`, `app/Services/SignupFlow.php`, `app/Services/ActivationFunnel.php`,
`app/Http/Controllers/Admin/FunnelController.php`, `app/Http/Controllers/SignupController.php`, `app/Support/Channel.php`,
`routes/api.php`, `routes/console.php`, `resources/js/Pages/Admin/…` (funnel), `docs/api/v1`, `docs/privacy/dpia.md`.
assistje-app: `lib/core/api/`, de aanmeldflow (`lib/features/signup/` of vergelijkbaar), de meedoenflow (`lib/features/join/`).

## Definition of Done
- [x] vogels3 branch `afhaak-telling` (vanaf `server-improvements`): route voor app-stappen, opslag zonder persoonsgegevens met
      opruimen, meedoen-stappen op het web, beheerconsole toont aanmelden en meedoen per kanaal; Pest, pint, `tsc`, build groen
- [x] API-documentatie in `docs/api/v1` beschrijft de nieuwe route
- [x] App meldt de stappen van aanmelden en meedoen, fire-and-forget, één keer per stap per bezoek; tests groen
- [x] App-checks groen: l10n, format, analyze, `flutter test --exclude-tags a11y`, `--tags a11y`
- [x] Concept in `docs/slides/afhaak-telling/privacy-concept.md` voor privacyverklaring, DPIA en store-labels
- [x] Bestandenlijst per repo in PROGRESS.md; niets gecommit of gepusht
- [ ] Privacytekst nagekeken en live, store-labels bijgewerkt, server en app live `[user-gated]`

## Open questions
- Losse tabel voor meedoen, of `signup_steps` uitbreiden met een `flow`-kolom? (de slice kiest en motiveert; geen gebruikersvraag)
